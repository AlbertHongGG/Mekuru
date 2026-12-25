import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/logger/data/sources/api_log_file_storage.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mekuru_api_log_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ApiLogFileStorage & ApiLogEntry', () {
    test('writes JSON log, parses metadata from 2KB header preview, and lazily resolves full payload',
        () async {
      final storage = ApiLogFileStorage(baseDir: tempDir, maxFiles: 10);
      final largeBody = {
        'code': 1,
        'items': List.generate(100, (i) => {'id': i, 'name': '漫畫_$i' * 5}),
      };

      final record = ApiLogRecord(
        timestamp: '2026-12-25T13:54:20.000',
        category: ApiLogCategory.manwa,
        actionType: 'Explore',
        sourceName: 'Manwa · Explore',
        method: 'GET',
        statusCode: 200,
        durationMs: 764,
        isError: false,
        request: const ApiLogRequest(
          url: 'http://mseeowpm.pro/api/classes/index?page=9',
          method: 'GET',
        ),
        response: ApiLogResponse(
          statusCode: 200,
          body: largeBody,
        ),
      );

      final fileName = storage.generateFileName(
        category: 'manwa',
        actionType: 'Explore',
        now: DateTime(2026, 12, 25, 13, 54, 20),
      );
      final file = await storage.writeLog(fileName, record.toJson());
      expect(file, isNotNull);

      final preview = await storage.readHeaderPreview(file!, maxBytes: 2048);
      final entry = ApiLogEntry.fromFileWithHeader(file, preview);

      expect(entry.category, ApiLogCategory.manwa);
      expect(entry.actionType, 'Explore');
      expect(entry.sourceName, 'Manwa · Explore');
      expect(entry.statusCode, 200);
      expect(entry.durationMs, 764);
      expect(entry.isError, isFalse);

      final resolved = await entry.resolvePayload();
      expect((resolved['response']['body']['items'] as List).length, 100);
    });

    test('enforces maxFiles retention policy keeping newest logs', () async {
      final storage = ApiLogFileStorage(baseDir: tempDir, maxFiles: 3);

      for (int i = 1; i <= 5; i++) {
        final name = storage.generateFileName(
          category: 'guazi',
          actionType: 'Explore',
          now: DateTime(2026, 12, 25, 13, 0, i),
        );
        await storage.writeLog(name, {'seq': i});
      }

      final remaining = await storage.listLogFiles();
      expect(remaining.length, 3);
      // Sorted newest first: seconds 05, 04, 03 remain
      expect(remaining.first.path, contains('130005'));
      expect(remaining.last.path, contains('130003'));
    });
  });
}
