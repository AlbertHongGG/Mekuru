import 'package:flutter/foundation.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/explore/domain/models/explore_filter_criteria.dart';

/// 分頁探索瀏覽流的嚴格生命週期有限狀態機（FSM）。
enum FeedStatus {
  /// 剛建立，尚未發起初始載入
  initial,

  /// 首次載入中（畫面尚無可顯示資料）
  initialLoading,

  /// 資料就緒，可瀏覽並允許自動預載下一頁
  ready,

  /// 下拉重新整理中（保留現有列表於畫面，不清空閃爍）
  refreshing,

  /// 背景預載或載入下一頁中（不影響既有清單）
  loadingMore,

  /// 首次載入失敗（畫面無資料，呈現全畫面錯誤與重試）
  initialFailure,

  /// 載入下一頁失敗（完整保留既有清單，於頁尾呈現局部重試）
  appendFailure,

  /// 已達尾端（無更多資料可載入）
  exhausted,
}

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
