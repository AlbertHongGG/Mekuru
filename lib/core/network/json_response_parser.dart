import 'dart:convert';
import 'package:mekuru/features/comic/data/sources/base_comic_provider.dart';

/// 統一的 API JSON 回應防禦解析工具。
///
/// 解決遠端來源偶發回傳 `text/plain` JSON 字串、HTML 風控頁或空字串時，
/// 導致裸露 Dart `TypeError` (`type 'String' is not a subtype of type 'Map<String, dynamic>'`) 的問題。
class JsonResponseParser {
  /// 確保 [data] 為 `Map<String, dynamic>`；若為 JSON 字串則自動 `jsonDecode` 自癒，
  /// 否則拋出語意明確的 [ServerException]。
  static Map<String, dynamic> ensureJsonMap(
    dynamic data, {
    required String sourceName,
  }) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);

    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.isNotEmpty) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map<String, dynamic>) return decoded;
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      throw ServerException('$sourceName 回應格式異常（收到非 JSON 文字或風控回應）');
    }

    throw ServerException('$sourceName 回應格式異常 (${data.runtimeType})');
  }

  /// 若 [data] 為包含 JSON 物件或陣列的字串，嘗試解碼為結構化物件以便日誌樹狀展開。
  static dynamic tryDecodeIfJsonString(dynamic data) {
    if (data is! String) return data;
    final trimmed = data.trim();
    if (trimmed.isEmpty) return data;
    final first = trimmed[0];
    if (first != '{' && first != '[') return data;
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return data;
    }
  }
}
