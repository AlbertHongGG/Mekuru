import 'dart:collection';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/search_query.dart';

/// 全專案唯一的搜尋查詢解析與繁簡展開入口。
///
/// 職責：
/// 1. 統一正規化使用者輸入（去除前後空白與摺疊多餘空白）。
/// 2. 對含中文輸入併發展開繁體／簡體變體，並依使用者輸入字體排序。
/// 3. 維護查詢級 LRU 快取，避免重複呼叫底層轉換。
class SearchQueryResolver {
  final IChineseConversionService _conversionService;
  final int maxCacheEntries;
  final LinkedHashMap<String, SearchQuery> _cache = LinkedHashMap();

  SearchQueryResolver(
    this._conversionService, {
    this.maxCacheEntries = 128,
  });

  /// 將原始輸入解析為不可變的 [SearchQuery]。
  Future<SearchQuery> resolve(String rawInput) async {
    final normalized = SearchQuery.normalize(rawInput);
    if (normalized.isEmpty) return const SearchQuery.empty();

    final cached = _getFromCache(normalized);
    if (cached != null) return cached;

    if (!_conversionService.containsChinese(normalized)) {
      final literal = SearchQuery.literal(normalized);
      _putInCache(normalized, literal);
      return literal;
    }

    final converted = await Future.wait<String>([
      _conversionService.toTraditional(normalized),
      _conversionService.toSimplified(normalized),
    ]);
    final trad = converted[0];
    final simp = converted[1];

    // 遠端查詢變體：嚴格上限 2 筆，使用者原本輸入的字體優先排第一
    final List<String> remoteVariants;
    if (trad == simp) {
      remoteVariants = [normalized];
    } else if (normalized == trad) {
      remoteVariants = [trad, simp];
    } else if (normalized == simp) {
      remoteVariants = [simp, trad];
    } else {
      // 繁簡混合輸入：以完整繁體與簡體作為遠端變體（避免 3 倍請求）
      remoteVariants = [trad, simp];
    }

    // 本地比對變體：保留原文（含混合字）、繁體與簡體之小寫去重集合
    final localSet = <String>{
      normalized.toLowerCase(),
      trad.toLowerCase(),
      simp.toLowerCase(),
    };

    final query = SearchQuery.resolved(
      raw: normalized,
      remoteVariants: remoteVariants,
      localVariants: localSet.toList(growable: false),
    );
    _putInCache(normalized, query);
    return query;
  }

  SearchQuery? _getFromCache(String key) {
    final value = _cache.remove(key);
    if (value != null) {
      _cache[key] = value;
    }
    return value;
  }

  void _putInCache(String key, SearchQuery value) {
    if (maxCacheEntries <= 0) return;
    _cache.remove(key);
    _cache[key] = value;
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }
}

final searchQueryResolverProvider = Provider<SearchQueryResolver>((ref) {
  final conversionService = ref.watch(chineseConversionServiceProvider);
  return SearchQueryResolver(conversionService);
});
