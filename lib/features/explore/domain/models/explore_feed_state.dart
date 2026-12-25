import 'package:flutter/foundation.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/comic/domain/models/feed_status.dart';
import 'package:mekuru/features/explore/domain/models/explore_filter_criteria.dart';

export 'package:mekuru/features/comic/domain/models/feed_status.dart';

/// 探索頁瀏覽狀態的單一真相來源（SSOT）。
@immutable
class ExploreFeedState {
  static const int maxConsecutiveFilteredEmptyPages = 3;

  final FeedStatus status;
  final List<ComicCardData> rawComics;
  final List<ComicCardData> displayComics;
  final int currentPage;
  final bool hasNext;
  final SearchQuery searchQuery;
  final ExploreFilterCriteria filter;
  final Set<String> knownTags;
  final String? errorMessage;
  final int consecutiveFilteredEmptyPages;

  const ExploreFeedState({
    this.status = FeedStatus.initial,
    this.rawComics = const [],
    this.displayComics = const [],
    this.currentPage = 0,
    this.hasNext = false,
    this.searchQuery = const SearchQuery.empty(),
    this.filter = const ExploreFilterCriteria(),
    this.knownTags = const {},
    this.errorMessage,
    this.consecutiveFilteredEmptyPages = 0,
  });

  /// 連續多頁篩選後無新結果時啟動熔斷，暫停自動補頁改由使用者手動觸發。
  bool get isAutoFillPaused =>
      hasNext &&
      consecutiveFilteredEmptyPages >= maxConsecutiveFilteredEmptyPages;

  /// 是否允許視口預載器自動發起下一頁背景請求。
  bool get canAutoPrefetch =>
      status == FeedStatus.ready && hasNext && !isAutoFillPaused;

  /// 是否允許使用者透過頁尾按鈕手動重試或繼續掃描下一頁。
  bool get canManualLoadMore =>
      hasNext &&
      (status == FeedStatus.ready || status == FeedStatus.appendFailure);

  bool get isInitialLoading =>
      status == FeedStatus.initial || status == FeedStatus.initialLoading;

  bool get isLoadingMore => status == FeedStatus.loadingMore;

  bool get isRefreshing => status == FeedStatus.refreshing;

  bool get hasInitialFailure => status == FeedStatus.initialFailure;

  bool get hasAppendFailure => status == FeedStatus.appendFailure;

  bool get isExhausted => status == FeedStatus.exhausted;

  ExploreFeedState copyWith({
    FeedStatus? status,
    List<ComicCardData>? rawComics,
    List<ComicCardData>? displayComics,
    int? currentPage,
    bool? hasNext,
    SearchQuery? searchQuery,
    ExploreFilterCriteria? filter,
    Set<String>? knownTags,
    String? errorMessage,
    bool clearError = false,
    int? consecutiveFilteredEmptyPages,
  }) {
    return ExploreFeedState(
      status: status ?? this.status,
      rawComics: rawComics != null
          ? List<ComicCardData>.unmodifiable(rawComics)
          : this.rawComics,
      displayComics: displayComics != null
          ? List<ComicCardData>.unmodifiable(displayComics)
          : this.displayComics,
      currentPage: currentPage ?? this.currentPage,
      hasNext: hasNext ?? this.hasNext,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      knownTags: knownTags != null
          ? Set<String>.unmodifiable(knownTags)
          : this.knownTags,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      consecutiveFilteredEmptyPages:
          consecutiveFilteredEmptyPages ?? this.consecutiveFilteredEmptyPages,
    );
  }
}
