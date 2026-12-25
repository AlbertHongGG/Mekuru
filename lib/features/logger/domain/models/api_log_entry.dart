import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/deletable_log.dart';

/// 輕量級 API 日誌列表項目模型（對齊 EquityTracker 架構）。
///
/// 核心保證：
/// 1. 記憶體解耦：列表只保存從檔名與前 2KB 標頭提取的輕量屬性，不常駐龐大 JSON Body。
/// 2. 延遲載入（Lazy Payload Loading）：進入詳情頁時才呼叫 [resolvePayload] 自磁碟讀取完整 JSON。
@immutable
class ApiLogEntry implements DeletableLog {
  @override
  final String id;

  @override
  final File file;

  @override
  final DateTime timestamp;

  final ApiLogCategory category;
  final String actionType;
  final String sourceName;
  final String method;
  final int? statusCode;
  final int durationMs;
  final bool isError;
  final String displayTime;

  const ApiLogEntry({
    required this.id,
    required this.file,
    required this.timestamp,
    required this.category,
    required this.actionType,
    required this.sourceName,
    required this.method,
    this.statusCode,
    required this.durationMs,
    required this.isError,
    required this.displayTime,
  });

  /// 延遲自磁碟讀取完整 JSON 內容（供詳情頁與完整日誌複製使用）。
  Future<Map<String, dynamic>> resolvePayload() async {
    try {
      if (!await file.exists()) {
        return {'error': '日誌檔案已被清理或不存在 (${file.path})'};
      }
      final content = await file.readAsString();
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return {'raw': decoded};
    } catch (e) {
      return {'error': '無法解析日誌檔案內容: $e'};
    }
  }

  /// 從檔名與前 2KB 標頭預覽快速建立 [ApiLogEntry]。
  static ApiLogEntry fromFileWithHeader(File file, String headerPreview) {
    final fileName = file.path.split(Platform.pathSeparator).last;
    final id = fileName.replaceAll('.json', '');

    DateTime parsedTime = DateTime.now();
    ApiLogCategory parsedCategory = ApiLogCategory.other;
    String parsedAction = 'Other';
    String parsedSourceName = 'API';
    String parsedMethod = 'GET';
    int? parsedStatusCode;
    int parsedDuration = 0;
    bool parsedError = false;

    // 1. 由檔名解析時間與分類：yyyyMMdd_HHmmss_<category>_<action>_<random6>.json
    final parts = fileName.replaceAll('.json', '').split('_');
    if (parts.length >= 2) {
      try {
        final dateStr = parts[0];
        final timeStr = parts[1];
        if (dateStr.length == 8 && timeStr.length >= 6) {
          parsedTime = DateTime(
            int.parse(dateStr.substring(0, 4)),
            int.parse(dateStr.substring(4, 6)),
            int.parse(dateStr.substring(6, 8)),
            int.parse(timeStr.substring(0, 2)),
            int.parse(timeStr.substring(2, 4)),
            int.parse(timeStr.substring(4, 6)),
          );
        }
      } catch (_) {}
    }

    if (parts.length >= 4) {
      final cat = ApiLogCategory.fromKey(parts[2]);
      if (cat != null) parsedCategory = cat;
      parsedAction = parts[3];
      parsedSourceName = '${parsedCategory.label} · $parsedAction';
    }

    // 2. 由 2KB 標頭預覽精準擷取 metadata
    if (headerPreview.isNotEmpty) {
      final tsMatch =
          RegExp(r'"timestamp"\s*:\s*"([^"]+)"').firstMatch(headerPreview);
      if (tsMatch != null) {
        final dt = DateTime.tryParse(tsMatch.group(1) ?? '');
        if (dt != null) parsedTime = dt;
      }

      final catMatch =
          RegExp(r'"category"\s*:\s*"([^"]+)"').firstMatch(headerPreview);
      if (catMatch != null) {
        final cat = ApiLogCategory.fromKey(catMatch.group(1));
        if (cat != null) parsedCategory = cat;
      }

      final actionMatch =
          RegExp(r'"actionType"\s*:\s*"([^"]+)"').firstMatch(headerPreview);
      if (actionMatch != null) {
        parsedAction = actionMatch.group(1) ?? parsedAction;
      }

      final sourceMatch =
          RegExp(r'"sourceName"\s*:\s*"([^"]+)"').firstMatch(headerPreview);
      if (sourceMatch != null) {
        parsedSourceName = sourceMatch.group(1) ?? parsedSourceName;
      }

      final methodMatch =
          RegExp(r'"method"\s*:\s*"([^"]+)"').firstMatch(headerPreview);
      if (methodMatch != null) {
        parsedMethod = (methodMatch.group(1) ?? parsedMethod).toUpperCase();
      }

      final statusMatch =
          RegExp(r'"statusCode"\s*:\s*(\d+)').firstMatch(headerPreview);
      if (statusMatch != null) {
        parsedStatusCode = int.tryParse(statusMatch.group(1) ?? '');
      }

      final durationMatch =
          RegExp(r'"durationMs"\s*:\s*(\d+)').firstMatch(headerPreview);
      if (durationMatch != null) {
        parsedDuration = int.tryParse(durationMatch.group(1) ?? '0') ?? 0;
      }

      final isErrorMatch =
          RegExp(r'"isError"\s*:\s*(true|false)').firstMatch(headerPreview);
      if (isErrorMatch != null) {
        parsedError = isErrorMatch.group(1) == 'true';
      }
    }

    final displayTime =
        DateFormat('yyyy/MM/dd HH:mm:ss').format(parsedTime.toLocal());

    return ApiLogEntry(
      id: id,
      file: file,
      timestamp: parsedTime,
      category: parsedCategory,
      actionType: parsedAction,
      sourceName: parsedSourceName,
      method: parsedMethod,
      statusCode: parsedStatusCode,
      durationMs: parsedDuration,
      isError: parsedError,
      displayTime: displayTime,
    );
  }
}
