import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';

void main() {
  group('LogSanitizer & ApiLogRecord', () {
    test('cleans phantom fields (null, empty string, empty maps/lists)', () {
      final cleaned = LogSanitizer.cleanPhantomFields({
        'a': 'ok',
        'b': '',
        'c': '   ',
        'd': null,
        'e': {},
        'f': [],
        'g': {'nestedEmpty': '', 'valid': 42},
        'h': ['', 'item'],
      });

      expect(cleaned, {
        'a': 'ok',
        'g': {'valid': 42},
        'h': ['item'],
      });
    });

    test('preserves debugging tokens/search keys while masking cookies and real auth secrets',
        () {
      final sanitized = LogSanitizer.sanitizeHeaders({
        'devid': '1798178060554',
        'x-token': 'db7c6b2b599c9b3931de27862a2fc89b',
        'authorization': 'Token',
        'Authorization': 'Bearer supersecretjwtvalue123456',
        'Cookie': 'session_id=abcdef1234567890',
      });

      expect(sanitized?['devid'], '1798178060554');
      expect(sanitized?['x-token'], 'db7c6b2b599c9b3931de27862a2fc89b');
      expect(sanitized?['authorization'], 'Token');
      expect(sanitized?['Authorization'], 'Bearer supe...456');
      expect(sanitized?['Cookie'], 'sess...890');
    });

    test('serializes structured ApiLogRecord with metadata first and clean request/response',
        () {
      const record = ApiLogRecord(
        timestamp: '2026-12-25T13:54:20.000',
        category: ApiLogCategory.manwa,
        actionType: 'Explore',
        sourceName: 'Manwa · Explore',
        method: 'get',
        statusCode: 200,
        durationMs: 764,
        isError: false,
        request: ApiLogRequest(
          url: 'http://mseeowpm.pro/api/classes/index?page=9',
          method: 'get',
          headers: {'devid': '123', 'empty': ''},
          queryParameters: {'page': 9},
        ),
        response: ApiLogResponse(
          statusCode: 200,
          body: {'code': 1, 'data': {'list': []}},
        ),
      );

      final json = record.toJson();
      expect(json['category'], 'manwa');
      expect(json['actionType'], 'Explore');
      expect(json['sourceName'], 'Manwa · Explore');
      expect(json['method'], 'GET');
      expect(json['statusCode'], 200);
      expect(json['durationMs'], 764);
      expect(json['isError'], isFalse);
      expect(json['request'], {
        'url': 'http://mseeowpm.pro/api/classes/index?page=9',
        'method': 'GET',
        'headers': {'devid': '123'},
        'queryParameters': {'page': 9},
      });
      // Empty list inside response body cleaned cleanly
      expect(json['response'], {
        'statusCode': 200,
        'body': {'code': 1},
      });
    });
  });
}
