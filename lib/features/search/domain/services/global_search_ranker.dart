import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';

class _RankedEntry {
  final ComicCardData item;
  final int matchTier;
  final int rankInProvider;
  final int providerOrderIndex;

  const _RankedEntry({
    required this.item,
    required this.matchTier,
    required this.rankInProvider,
    required this.providerOrderIndex,
  });
}

/// 單一聚合池子的跨來源排序器（純函數領域物件）。
///
/// 排序規則（確定性、零額外網路請求）：
/// 1. **書名相關度分層（Match Tier）**：
///    - Tier 0：書名正規化後完全等於任一繁／簡／原文變體（不同來源的目標同名作品緊鄰置頂）
///    - Tier 1：書名以查詢變體開頭（前綴命中）
///    - Tier 2：書名包含查詢變體
///    - Tier 3：其餘結果（例如無標題或來源模糊命中）
/// 2. **同層內依各來源名次輪詢交錯（Rank-based Round-Robin）**：
///    防止單一來源以大量較低相關結果洗版。
/// 3. **同層同排名依 [providerOrder] 穩定排序**，並以 `(providerId, comicId)` 去重。
class GlobalSearchRanker {
  const GlobalSearchRanker();

  /// 產生卡片唯一識別鍵。
  static String itemKey(ComicCardData item) =>
      '${item.providerId}:${item.comicId}';

  /// 將各來源本批結果合併排序為單一池子清單。
  ///
  /// [excludeKeys] 可傳入前幾頁已呈現的鍵值集合，保證跨頁不重複。
  List<ComicCardData> rank({
    required SearchQuery query,
    required Map<String, List<ComicCardData>> providerBuckets,
    required List<String> providerOrder,
    Set<String> excludeKeys = const {},
  }) {
    final seen = Set<String>.from(excludeKeys);
    final entries = <_RankedEntry>[];

    for (int pIndex = 0; pIndex < providerOrder.length; pIndex++) {
      final providerId = providerOrder[pIndex];
      final bucket = providerBuckets[providerId];
      if (bucket == null || bucket.isEmpty) continue;

      for (int rank = 0; rank < bucket.length; rank++) {
        final item = bucket[rank];
        if (!seen.add(itemKey(item))) continue;

        entries.add(
          _RankedEntry(
            item: item,
            matchTier: computeMatchTier(query, item.title),
            rankInProvider: rank,
            providerOrderIndex: pIndex,
          ),
        );
      }
    }

    entries.sort((a, b) {
      final tierCmp = a.matchTier.compareTo(b.matchTier);
      if (tierCmp != 0) return tierCmp;

      final rankCmp = a.rankInProvider.compareTo(b.rankInProvider);
      if (rankCmp != 0) return rankCmp;

      return a.providerOrderIndex.compareTo(b.providerOrderIndex);
    });

    return List<ComicCardData>.unmodifiable(entries.map((e) => e.item));
  }

  /// 計算書名對查詢詞的相關度層級（0 最高，3 最低）。
  int computeMatchTier(SearchQuery query, String? rawTitle) {
    if (query.isEmpty || rawTitle == null) return 3;
    final normalizedTitle = SearchQuery.normalize(rawTitle).toLowerCase();
    if (normalizedTitle.isEmpty) return 3;

    int bestTier = 3;
    for (final variant in query.localVariants) {
      if (normalizedTitle == variant) {
        return 0;
      }
      if (bestTier > 1 && normalizedTitle.startsWith(variant)) {
        bestTier = 1;
      } else if (bestTier > 2 && normalizedTitle.contains(variant)) {
        bestTier = 2;
      }
    }
    return bestTier;
  }
}
