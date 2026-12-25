import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/library/domain/models/comic_record.dart';
import 'package:mekuru/features/library/domain/models/library_sort_mode.dart';

/// 封裝書庫篩選（來源、繁簡雙向搜尋查詢）與排序條件的純領域值物件。
class LibraryFilterCriteria {
  final String? providerId;
  final SearchQuery searchQuery;
  final LibrarySortMode sortMode;

  const LibraryFilterCriteria({
    this.providerId,
    this.searchQuery = const SearchQuery.empty(),
    this.sortMode = LibrarySortMode.added,
  });

  /// 評估單一書庫紀錄是否符合目前來源與搜尋變體（繁／簡／原文）條件。
  bool matches(ComicRecord record) {
    if (providerId != null && record.providerId != providerId) {
      return false;
    }
    if (searchQuery.isNotEmpty && !searchQuery.matchesText(record.title)) {
      return false;
    }
    return true;
  }

  /// 套用篩選與排序條件並回傳結果清單。
  List<ComicRecord> apply(List<ComicRecord> source) {
    final filtered = source.where(matches).toList();
    filtered.sort((a, b) => sortMode.strategy.compare(a, b));
    return filtered;
  }

  LibraryFilterCriteria copyWith({
    String? providerId,
    bool clearProviderFilter = false,
    SearchQuery? searchQuery,
    LibrarySortMode? sortMode,
  }) {
    return LibraryFilterCriteria(
      providerId: clearProviderFilter ? null : (providerId ?? this.providerId),
      searchQuery: searchQuery ?? this.searchQuery,
      sortMode: sortMode ?? this.sortMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LibraryFilterCriteria &&
        other.providerId == providerId &&
        other.searchQuery == searchQuery &&
        other.sortMode == sortMode;
  }

  @override
  int get hashCode => Object.hash(providerId, searchQuery, sortMode);
}
