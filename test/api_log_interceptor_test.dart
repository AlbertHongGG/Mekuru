import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/network/api_client.dart';
import 'package:mekuru/features/comic/data/sources/base_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/manwa/manwa_interceptor.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';
import 'package:mekuru/features/logger/domain/services/i_api_logger.dart';

class _RecordingApiLogger implements IApiLogger {
  final List<ApiLogRecord> records = [];

  @override
  Future<void> logInteraction(ApiLogRecord record) async {
    records.add(record);
  }
}

class _MockAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) responder;

  _MockAdapter(this.responder);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

String _encryptForManwa(Map<String, dynamic> payload, String seed) {
  const keySalt = ',noiusdfy73osadjap012njdsfn';
  final keyStr = md5.convert(utf8.encode('$seed$keySalt')).toString();
  final encrypter =
      Encrypter(AES(Key.fromUtf8(keyStr), mode: AESMode.ecb, padding: 'PKCS7'));
  final encrypted = encrypter.encrypt(jsonEncode(payload), iv: IV.fromLength(16));
  return '"${encrypted.base64}"';
}

void main() {
  group('ManwaInterceptor + ApiLogInterceptor Pipeline', () {
    test('records decrypted JSON response body and final signed headers when Manwa succeeds',
        () async {
      final recorder = _RecordingApiLogger();
      final testLoggerProvider = Provider<IApiLogger>((_) => recorder);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      late Dio dio;
      final provider = Provider<Dio>((ref) {
        final client = ApiClient('', ref, testLoggerProvider);
        return client.createProviderDio(
          'http://mseeowpm.pro',
          providerId: 'manwa',
          interceptorBuilder: (_) => [ManwaInterceptor()],
        );
      });

      dio = container.read(provider);
      dio.httpClientAdapter = _MockAdapter((options) {
        final xToken = options.headers['x-token'] as String;
        final encryptedPayload = _encryptForManwa(
          {
            'code': 1,
            'msg': 'ok',
            'data': {
              'list': [
                {'id': 101, 'name': '進擊的巨人'},
              ],
            },
          },
          xToken,
        );
        return ResponseBody.fromString(
          encryptedPayload,
          200,
          headers: {
            Headers.contentTypeHeader: ['text/plain; charset=utf-8'],
          },
        );
      });

      final response = await dio.get(
        '/api/classes/index',
        queryParameters: {'page': 9},
        options: Options(extra: {'actionType': 'Explore'}),
      );

      expect(response.data, isA<Map<String, dynamic>>());
      expect(response.data['data']['list'][0]['name'], '進擊的巨人');

      // Verify ApiLogInterceptor ran AFTER ManwaInterceptor and logged DECRYPTED JSON
      expect(recorder.records.length, 1);
      final record = recorder.records.single;
      expect(record.category, ApiLogCategory.manwa);
      expect(record.sourceName, 'Manwa · Explore');
      expect(record.isError, isFalse);
      expect(record.statusCode, 200);
      expect(record.request.headers?['devid'], isNotNull);
      expect(record.request.headers?['x-token'], isNotNull);
      expect(record.response.body, isA<Map<String, dynamic>>());
      expect(record.response.body['data']['list'][0]['name'], '進擊的巨人');
    });

    test('rejects undecryptable Manwa response and logs RED error with raw payload',
        () async {
      final recorder = _RecordingApiLogger();
      final testLoggerProvider = Provider<IApiLogger>((_) => recorder);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final provider = Provider<Dio>((ref) {
        final client = ApiClient('', ref, testLoggerProvider);
        return client.createProviderDio(
          'http://mseeowpm.pro',
          providerId: 'manwa',
          interceptorBuilder: (_) => [ManwaInterceptor()],
        );
      });

      final dio = container.read(provider);
      dio.httpClientAdapter = _MockAdapter((_) {
        return ResponseBody.fromString(
          '<html>502 Bad Gateway / Rate Limited</html>',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/html'],
          },
        );
      });

      await expectLater(
        () => dio.get(
          '/api/classes/index',
          queryParameters: {'page': 9},
          options: Options(extra: {'actionType': 'Explore'}),
        ),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<ServerException>(),
          ),
        ),
      );

      expect(recorder.records.length, 1);
      final record = recorder.records.single;
      expect(record.isError, isTrue);
      expect(record.statusCode, 200);
      expect(record.response.error, contains('Manwa 回應解密或 JSON 解析失敗'));
      expect(
        record.response.body,
        '<html>502 Bad Gateway / Rate Limited</html>',
      );
    });
  });
}
