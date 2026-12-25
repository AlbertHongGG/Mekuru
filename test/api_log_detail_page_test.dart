import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';
import 'package:mekuru/features/logger/domain/models/api_log_record.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';
import 'package:mekuru/features/logger/presentation/pages/api_log_detail_page.dart';

class _NoopAppLogger implements IAppLogger {
  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {}
}

class _InMemoryApiLogEntry extends ApiLogEntry {
  final Map<String, dynamic> payload;

  _InMemoryApiLogEntry({
    required this.payload,
    required super.id,
    required super.timestamp,
    required super.category,
    required super.actionType,
    required super.sourceName,
    required super.method,
    required super.statusCode,
    required super.durationMs,
    required super.isError,
    required super.displayTime,
  }) : super(file: File('in_memory.json'));

  @override
  Future<Map<String, dynamic>> resolvePayload() async => payload;
}

void main() {
  testWidgets(
      'ApiLogDetailPage renders EquityTracker layout and copies FULL formatted JSON log',
      (tester) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    const record = ApiLogRecord(
      timestamp: '2026-12-25T13:54:20.000',
      category: ApiLogCategory.manwa,
      actionType: 'Explore',
      sourceName: 'Manwa · Explore',
      method: 'GET',
      statusCode: 200,
      durationMs: 764,
      isError: false,
      request: ApiLogRequest(
        url: 'http://mseeowpm.pro/api/classes/index?page=9',
        method: 'GET',
        headers: {'devid': '1798178060554'},
      ),
      response: ApiLogResponse(
        statusCode: 200,
        body: {
          'code': 1,
          'data': {'title': '進擊的巨人'},
        },
      ),
    );

    final entry = _InMemoryApiLogEntry(
      payload: record.toJson(),
      id: '20261225_135420_manwa_Explore_000001',
      timestamp: DateTime(2026, 12, 25, 13, 54, 20),
      category: ApiLogCategory.manwa,
      actionType: 'Explore',
      sourceName: 'Manwa · Explore',
      method: 'GET',
      statusCode: 200,
      durationMs: 764,
      isError: false,
      displayTime: '2026/12/25 13:54:20',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLoggerProvider.overrideWithValue(_NoopAppLogger()),
        ],
        child: MaterialApp(
          home: ApiLogDetailPage(entry: entry),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify EquityTracker-style Inspector header & REQUEST/RESPONSE sections
    expect(find.text('Manwa · Explore'), findsOneWidget);
    expect(find.text('200'), findsWidgets);
    expect(find.text('764 ms'), findsOneWidget);
    expect(find.text('REQUEST'), findsOneWidget);
    expect(find.text('RESPONSE'), findsOneWidget);
    expect(find.text('request'), findsOneWidget);
    expect(find.text('response'), findsOneWidget);

    // Tap Copy button and assert FULL formatted JSON (NOT just URL) is copied
    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pump();

    expect(copiedText, isNotNull);
    final decoded = jsonDecode(copiedText!) as Map<String, dynamic>;
    expect(decoded['sourceName'], 'Manwa · Explore');
    expect(decoded['durationMs'], 764);
    expect(
      decoded['request']['url'],
      'http://mseeowpm.pro/api/classes/index?page=9',
    );
    expect(decoded['response']['body']['data']['title'], '進擊的巨人');

    // Drain notification timer
    await tester.pump(const Duration(seconds: 5));
  });
}
