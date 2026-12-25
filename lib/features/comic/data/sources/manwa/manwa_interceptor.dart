import 'package:dio/dio.dart';
import 'package:mekuru/features/comic/data/sources/base_comic_provider.dart';
import 'manwa_crypto.dart';

class ManwaInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final tokens = ManwaCrypto.generateTokens();

    options.headers.addAll({
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 10; SM-A315G) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36 mwa-1.1.26+1',
      'Accept': 'application/json, text/plain, */*',
      'devid': tokens['devid']!,
      'x-token': tokens['x-token']!,
      'Origin': 'http://mseeowpm1.xyz',
      'Referer': 'http://mseeowpm1.xyz',
      'Accept-Language': 'zh-TW,zh;q=0.9,en-US;q=0.8,en;q=0.7',
      'Content-Type': 'application/json; charset=utf-8',
    });

    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final rawData = response.data;
    if (rawData == null) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: ServerException('Manwa 回應為空'),
          type: DioExceptionType.badResponse,
        ),
        true,
      );
      return;
    }

    Map<String, dynamic>? resolvedMap;

    if (rawData is Map<String, dynamic>) {
      resolvedMap = rawData;
    } else {
      final rawPayload = rawData is String ? rawData : rawData.toString();
      final xToken = response.requestOptions.headers['x-token'] as String?;
      final devid = response.requestOptions.headers['devid'] as String?;

      if (xToken != null && devid != null) {
        final decoded = ManwaCrypto.decryptJson(rawPayload, xToken, devid);
        if (decoded is Map<String, dynamic>) {
          resolvedMap = decoded;
        } else if (decoded is Map) {
          resolvedMap = Map<String, dynamic>.from(decoded);
        }
      }
    }

    if (resolvedMap == null) {
      // 明確拒絕並保留原始 response.data，讓下游 ApiLogInterceptor.onError 記錄完整錯誤與原始內容
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: ServerException('Manwa 回應解密或 JSON 解析失敗'),
          type: DioExceptionType.badResponse,
        ),
        true,
      );
      return;
    }

    response.data = resolvedMap;

    if (resolvedMap['code'] != 1) {
      final msg = resolvedMap['msg']?.toString() ?? 'Manwa 伺服器回傳錯誤';
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: ServerException(msg),
          type: DioExceptionType.badResponse,
        ),
        true,
      );
      return;
    }

    super.onResponse(response, handler);
  }
}
