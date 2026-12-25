import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';

/// 敏感憑證遮罩與 Zero-Phantom-Field 清理工具。
///
/// 為利於漫畫源簽章與搜尋除錯，保留 `devid`、`x-token` 與搜尋參數（如 `key`），
/// 僅遮罩 `cookie`、`set-cookie` 與含實際憑證之 `authorization` 標頭。
class LogSanitizer {
  static const List<String> _sensitiveHeaderKeys = [
    'cookie',
    'set-cookie',
    'authorization',
  ];

  /// 遮罩敏感字串，保留前 4 碼與後 3 碼。
  static String maskSecret(String secret) {
    final trimmed = secret.trim();
    if (trimmed.length <= 8) return '********';
    return '${trimmed.substring(0, 4)}...${trimmed.substring(trimmed.length - 3)}';
  }

  /// 轉換並遮罩 Header Map（相容 Dio 的 `Map<String, dynamic>` 與 `Map<String, List<String>>`）。
  static Map<String, dynamic>? sanitizeHeaders(Map<String, dynamic>? headers) {
    if (headers == null || headers.isEmpty) return null;
    final sanitized = <String, dynamic>{};

    headers.forEach((key, value) {
      if (value == null) return;
      final normalizedValue = _normalizeHeaderValue(value);
      if (normalizedValue == null) return;

      final lowerKey = key.toLowerCase();
      if (_sensitiveHeaderKeys.contains(lowerKey)) {
        if (lowerKey == 'authorization') {
          sanitized[key] = _sanitizeAuthorization(normalizedValue);
        } else {
          sanitized[key] = maskSecret(normalizedValue);
        }
      } else {
        sanitized[key] = normalizedValue;
      }
    });

    return sanitized.isEmpty ? null : sanitized;
  }

  static String? _normalizeHeaderValue(dynamic value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (value is List) {
      final joined = value
          .where((e) => e != null)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .join(', ');
      return joined.isEmpty ? null : joined;
    }
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  static String _sanitizeAuthorization(String value) {
    final parts = value.split(RegExp(r'\s+'));
    // 例如 CopyMG 僅帶 "Token" 無實際密鑰時直接保留原文
    if (parts.length < 2 || parts[1].isEmpty) {
      return value;
    }
    final scheme = parts.first;
    final secret = parts.sublist(1).join(' ');
    return '$scheme ${maskSecret(secret)}';
  }

  /// 移除 Map 中的 null、空字串、空 Map 與空 List（Zero-Phantom-Field 原則）。
  static Map<String, dynamic> cleanPhantomFields(Map<String, dynamic> raw) {
    final result = <String, dynamic>{};
    raw.forEach((key, value) {
      final cleaned = _cleanValue(value);
      if (cleaned != null) {
        result[key] = cleaned;
      }
    });
    return result;
  }

  static dynamic _cleanValue(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      return value.trim().isEmpty ? null : value;
    }
    if (value is Map) {
      final map = <String, dynamic>{};
      value.forEach((k, v) {
        final cleanedChild = _cleanValue(v);
        if (cleanedChild != null) {
          map[k.toString()] = cleanedChild;
        }
      });
      return map.isEmpty ? null : map;
    }
    if (value is List) {
      final list = <dynamic>[];
      for (final item in value) {
        final cleanedItem = _cleanValue(item);
        if (cleanedItem != null) {
          list.add(cleanedItem);
        }
      }
      return list.isEmpty ? null : list;
    }
    if (value is num || value is bool) {
      return value;
    }
    return value.toString();
  }
}

/// 結構化 API 請求模型。
@immutable
class ApiLogRequest {
  final String url;
  final String method;
  final Map<String, dynamic>? headers;
  final Map<String, dynamic>? queryParameters;
  final dynamic body;

  const ApiLogRequest({
    required this.url,
    required this.method,
    this.headers,
    this.queryParameters,
    this.body,
  });

  Map<String, dynamic> toMap() {
    return LogSanitizer.cleanPhantomFields({
      'url': url,
      'method': method.toUpperCase(),
      'headers': LogSanitizer.sanitizeHeaders(headers),
      'queryParameters': queryParameters,
      'body': body,
    });
  }
}

/// 結構化 API 回應模型。
@immutable
class ApiLogResponse {
  final int? statusCode;
  final Map<String, dynamic>? headers;
  final dynamic body;
  final String? error;

  const ApiLogResponse({
    this.statusCode,
    this.headers,
    this.body,
    this.error,
  });

  Map<String, dynamic> toMap() {
    return LogSanitizer.cleanPhantomFields({
      'statusCode': statusCode,
      'headers': LogSanitizer.sanitizeHeaders(headers),
      'body': body,
      'error': error,
    });
  }
}

/// 完整 API 互動紀錄模型（對齊 EquityTracker JSON 結構）。
///
/// 頂層 metadata 欄位固定排在 JSON 最前端，確保 2KB 標頭預覽可完整讀取所有列表索引資訊。
@immutable
class ApiLogRecord {
  final String timestamp;
  final ApiLogCategory category;
  final String actionType;
  final String sourceName;
  final String method;
  final int? statusCode;
  final int durationMs;
  final bool isError;
  final ApiLogRequest request;
  final ApiLogResponse response;

  const ApiLogRecord({
    required this.timestamp,
    required this.category,
    required this.actionType,
    required this.sourceName,
    required this.method,
    this.statusCode,
    required this.durationMs,
    required this.isError,
    required this.request,
    required this.response,
  });

  Map<String, dynamic> toJson() {
    return LogSanitizer.cleanPhantomFields({
      'timestamp': timestamp,
      'category': category.key,
      'actionType': actionType,
      'sourceName': sourceName,
      'method': method.toUpperCase(),
      'statusCode': statusCode,
      'durationMs': durationMs,
      'isError': isError,
      'request': request.toMap(),
      'response': response.toMap(),
    });
  }

  /// 直接轉換為記憶體輕量 [ApiLogEntry]，無需重讀磁碟。
  ApiLogEntry toEntry(File file) {
    final fileName = file.path.split(Platform.pathSeparator).last;
    final id = fileName.replaceAll('.json', '');
    final dt = DateTime.tryParse(timestamp) ?? DateTime.now();
    final displayTime = DateFormat('yyyy/MM/dd HH:mm:ss').format(dt.toLocal());

    return ApiLogEntry(
      id: id,
      file: file,
      timestamp: dt,
      category: category,
      actionType: actionType,
      sourceName: sourceName,
      method: method.toUpperCase(),
      statusCode: statusCode,
      durationMs: durationMs,
      isError: isError,
      displayTime: displayTime,
    );
  }
}
