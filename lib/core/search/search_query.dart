import 'package:flutter/foundation.dart';

/// 經過正規化與繁簡展開後的強型別搜尋查詢值物件。
///
/// 全專案所有搜尋入口（書庫本地篩選、本地封存來源、遠端漫畫來源）
/// 皆統一消費此不可變物件，徹底消除多條搜尋路徑的規則分裂。
@immutable
class SearchQuery {
  /// 經 `trim()` 與連續空白摺疊後的顯示用原文（用於 AppBar 標題等 UI 呈現）。
  final String raw;

  /// 供遠端／Provider 查詢使用的有序不重複變體清單（嚴格上限 2 筆，使用者輸入字體優先）。
  final List<String> remoteVariants;

  /// 供本地同步匹配使用的預先小寫化不重複變體清單（包含原文、繁體與簡體）。
  final List<String> localVariants;

  const SearchQuery._({
    required this.raw,
    required this.remoteVariants,
    required this.localVariants,
  });

  /// 空查詢單例。
  const SearchQuery.empty()
      : raw = '',
        remoteVariants = const [],
        localVariants = const [];

  /// 不經繁簡展開建立字面查詢（用於純英文／數字查詢、降級路徑或單元測試）。
  factory SearchQuery.literal(String input) {
    final normalized = normalize(input);
    if (normalized.isEmpty) return const SearchQuery.empty();
    return SearchQuery._(
      raw: normalized,
      remoteVariants: List<String>.unmodifiable([normalized]),
      localVariants: List<String>.unmodifiable([normalized.toLowerCase()]),
    );
  }

  /// 由 [SearchQueryResolver] 建構已展開之完整查詢物件。
  factory SearchQuery.resolved({
    required String raw,
    required List<String> remoteVariants,
    required List<String> localVariants,
  }) {
    final normalized = normalize(raw);
    if (normalized.isEmpty) return const SearchQuery.empty();
    return SearchQuery._(
      raw: normalized,
      remoteVariants: List<String>.unmodifiable(remoteVariants),
      localVariants: List<String>.unmodifiable(localVariants),
    );
  }

  /// 統一文字正規化：去除前後空白並將連續空白摺疊為單一空格。
  static String normalize(String input) {
    return input.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  bool get isEmpty => raw.isEmpty;
  bool get isNotEmpty => raw.isNotEmpty;

  /// 高速同步比對目標文字是否命中任一繁／簡／原文變體（大小寫不敏感）。
  bool matchesText(String text) {
    if (isEmpty) return true;
    if (text.isEmpty) return false;
    final lower = text.toLowerCase();
    for (final variant in localVariants) {
      if (lower.contains(variant)) return true;
    }
    return false;
  }

  /// 比對多個可選文字欄位（例如書名與作者），任一欄位命中即回傳 `true`。
  bool matchesAny(Iterable<String?> fields) {
    if (isEmpty) return true;
    for (final field in fields) {
      if (field != null && field.isNotEmpty && matchesText(field)) {
        return true;
      }
    }
    return false;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchQuery &&
        other.raw == raw &&
        listEquals(other.remoteVariants, remoteVariants) &&
        listEquals(other.localVariants, localVariants);
  }

  @override
  int get hashCode => Object.hash(
        raw,
        Object.hashAll(remoteVariants),
        Object.hashAll(localVariants),
      );

  @override
  String toString() =>
      'SearchQuery(raw: "$raw", remoteVariants: $remoteVariants)';
}
