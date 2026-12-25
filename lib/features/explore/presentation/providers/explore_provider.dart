import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/core/search/search_query_resolver.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/comic/domain/models/comic_base.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/services/comic_search_session.dart';
import 'package:mekuru/features/explore/domain/models/explore_feed_state.dart';
import 'package:mekuru/features/explore/domain/models/explore_filter_criteria.dart';

enum _FetchMode { initial, refresh, append }

/// 探索瀏覽流狀態控制器。
///
/// 核心保證：
/// 1. 嚴格遵循 [FeedStatus] 有限狀態機，清楚隔離首頁載入、下拉刷新、背景續頁與局部失敗。
/// 2. 透過 `_requestGeneration` 世代編號防護併發競態：搜尋或刷新立即搶佔背景續頁，
///    過期回應一律安全丟棄。
/// 3. 跨頁依 `(providerId, comicId)` 去重合併，防止來源分頁位移造成重複卡片或 Duplicate Key。
/// 4. 於狀態層同步派生 `displayComics`，並對篩選後的連續空頁實施熔斷保護。
/// 5. 搜尋模式統一透過 [SearchQueryResolver] 與有狀態 [ComicSearchSession] 執行繁簡雙向查詢，
///    並於各變體耗盡時自動止損。
class ExploreNotifier extends Notifier<ExploreFeedState> {
  final String arg;

  ExploreNotifier(this.arg);

  late ILocalStorage<dynamic> _tagsBox;

  ComicSearchSession? _activeSearchSession;
  CancelToken? _activeSearchCancelToken;
  int _requestGeneration = 0;
  bool _isDisposed = false;

  String get _knownTagsKey => '${arg}_knownTags';
  String get _activeTagsKey => '${arg}_activeTags';
  String get _isExcludeModeKey => '${arg}_isExcludeMode';

  @override
  ExploreFeedState build() {
    _isDisposed = false;
    _requestGeneration = 0;
    _activeSearchSession = null;
    _tagsBox = ref.watch(tagsBoxProvider);

    final loadedKnownTags =
        (_tagsBox.get(_knownTagsKey) as List?)?.cast<String>() ?? <String>[];
    final loadedActiveTags =
        (_tagsBox.get(_activeTagsKey) as List?)?.cast<String>() ?? <String>[];
    final loadedExcludeMode = _tagsBox.get(_isExcludeModeKey) as bool? ?? false;

    if (arg == LocalProvider.providerIdentifier) {
      final subscription = ref
          .watch(localArchiveRepositoryProvider)
          .watchChanges()
          .listen((_) {
        if (!_isDisposed) {
          refresh();
        }
      });
      ref.onDispose(subscription.cancel);
    }

    ref.onDispose(() {
      _isDisposed = true;
      _requestGeneration++;
      _cancelActiveSearchToken();
      _activeSearchSession = null;
    });

    Future.microtask(loadInitial);

    return ExploreFeedState(
      status: FeedStatus.initial,
      knownTags: Set<String>.unmodifiable(loadedKnownTags),
      filter: ExploreFilterCriteria(
        activeTags: Set<String>.unmodifiable(loadedActiveTags),
        isExcludeMode: loadedExcludeMode,
      ),
    );
  }

  /// 首次載入（或首頁失敗重試）：清空現有資料並由第 1 頁重新開始。
  Future<void> loadInitial() async {
    if (_isDisposed) return;
    final generation = ++_requestGeneration;

    _resetSearchSessionForCurrentQuery();

    state = state.copyWith(
      status: FeedStatus.initialLoading,
      rawComics: const [],
      displayComics: const [],
      currentPage: 0,
      hasNext: false,
      consecutiveFilteredEmptyPages: 0,
      clearError: true,
    );

    await _fetchPage(
      page: 1,
      generation: generation,
      mode: _FetchMode.initial,
    );
  }

  /// 下拉重新整理：保留既有畫面直到第 1 頁返回，並立刻搶佔任何進行中的續頁請求。
  Future<void> refresh() async {
    if (_isDisposed) return;
    final generation = ++_requestGeneration;

    _resetSearchSessionForCurrentQuery();

    final nextStatus = state.rawComics.isEmpty
        ? FeedStatus.initialLoading
        : FeedStatus.refreshing;

    state = state.copyWith(
      status: nextStatus,
      clearError: true,
    );

    await _fetchPage(
      page: 1,
      generation: generation,
      mode: _FetchMode.refresh,
    );
  }

  /// 載入下一頁。
  ///
  /// - `isManual == false`：供視口預載器自動呼叫，受 `canAutoPrefetch`（含空頁熔斷與失敗鎖定）守門。
  /// - `isManual == true`：供頁尾重試或繼續掃描按鈕呼叫，允許自 `appendFailure` 或熔斷狀態恢復。
  Future<void> loadNextPage({bool isManual = false}) async {
    if (_isDisposed) return;
    if (isManual) {
      if (!state.canManualLoadMore) return;
    } else {
      if (!state.canAutoPrefetch) return;
    }

    final generation = _requestGeneration;
    final nextPage = state.currentPage + 1;

    state = state.copyWith(
      status: FeedStatus.loadingMore,
      clearError: true,
      consecutiveFilteredEmptyPages:
          isManual ? 0 : state.consecutiveFilteredEmptyPages,
    );

    await _fetchPage(
      page: nextPage,
      generation: generation,
      mode: _FetchMode.append,
    );
  }

  /// 更新搜尋關鍵字並透過統一 [SearchQueryResolver] 展開繁簡變體後重新載入。
  Future<void> search(String rawQuery) async {
    if (_isDisposed) return;
    final generation = ++_requestGeneration;
    final previewQuery = SearchQuery.literal(rawQuery);
    _cancelActiveSearchToken();
    _activeSearchSession = null;

    state = state.copyWith(
      searchQuery: previewQuery,
      status: FeedStatus.initialLoading,
      rawComics: const [],
      displayComics: const [],
      currentPage: 0,
      hasNext: false,
      consecutiveFilteredEmptyPages: 0,
      clearError: true,
    );

    final resolvedQuery =
        await ref.read(searchQueryResolverProvider).resolve(rawQuery);
    if (_isDisposed || generation != _requestGeneration) return;

    if (resolvedQuery.isNotEmpty) {
      _activeSearchSession = ComicSearchSession(
        repository: ref.read(comicRepositoryProvider),
        providerId: arg,
        query: resolvedQuery,
      );
    }

    if (state.searchQuery != resolvedQuery) {
      state = state.copyWith(searchQuery: resolvedQuery);
    }

    await _fetchPage(
      page: 1,
      generation: generation,
      mode: _FetchMode.initial,
    );
  }

  void toggleTag(String tag) {
    final nextFilter = state.filter.toggleTag(tag);
    _applyFilter(nextFilter);
    _tagsBox.put(_activeTagsKey, nextFilter.activeTags.toList());
  }

  void toggleExcludeMode() {
    final nextFilter = state.filter.toggleExcludeMode();
    _applyFilter(nextFilter);
    _tagsBox.put(_isExcludeModeKey, nextFilter.isExcludeMode);
  }

  void clearTags() {
    final nextFilter = state.filter.clearTags();
    _applyFilter(nextFilter);
    _tagsBox.put(_activeTagsKey, <String>[]);
    ref.read(notificationProvider.notifier).showInfo('已重置標籤過濾');
  }

  void _cancelActiveSearchToken() {
    final token = _activeSearchCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('ExploreNotifier request preempted');
    }
    _activeSearchCancelToken = null;
  }

  void _resetSearchSessionForCurrentQuery() {
    _cancelActiveSearchToken();
    final query = state.searchQuery;
    if (query.isNotEmpty) {
      _activeSearchSession = ComicSearchSession(
        repository: ref.read(comicRepositoryProvider),
        providerId: arg,
        query: query,
      );
    } else {
      _activeSearchSession = null;
    }
  }

  void _applyFilter(ExploreFilterCriteria nextFilter) {
    final nextDisplay = nextFilter.apply(state.rawComics);
    state = state.copyWith(
      filter: nextFilter,
      displayComics: nextDisplay,
      consecutiveFilteredEmptyPages: 0,
    );
  }

  Future<void> _fetchPage({
    required int page,
    required int generation,
    required _FetchMode mode,
  }) async {
    final session = _activeSearchSession;
    final Result<PaginatedResult<IComicItem>, Failure> result;

    if (session != null) {
      final cancelToken = CancelToken();
      _activeSearchCancelToken = cancelToken;
      final sessionResult =
          await session.fetchPage(page, cancelToken: cancelToken);
      if (identical(_activeSearchCancelToken, cancelToken)) {
        _activeSearchCancelToken = null;
      }
      if (_isDisposed || generation != _requestGeneration) return;

      late final Result<PaginatedResult<IComicItem>, Failure> unwrapped;
      sessionResult.fold(
        (outcome) {
          if (outcome.hasPartialFailures) {
            debugPrint(
              '[ExploreNotifier] Partial search failures on page $page: '
              '${outcome.partialFailures.map((f) => f.message).join(', ')}',
            );
          }
          unwrapped = Success<PaginatedResult<IComicItem>, Failure>(
            outcome.paginated,
          );
        },
        (failure) {
          unwrapped = Error<PaginatedResult<IComicItem>, Failure>(failure);
        },
      );
      result = unwrapped;
    } else {
      final repo = ref.read(comicRepositoryProvider);
      result = await repo.exploreComics(arg, page);
      if (_isDisposed || generation != _requestGeneration) return;
    }

    result.fold(
      (paginated) {
        final incoming = paginated.items
            .map((comic) => ComicCardData.fromComic(comic))
            .toList(growable: false);

        final updatedKnownTags = _extractTags(state.knownTags, incoming);
        final mergedRaw = mode == _FetchMode.append
            ? _mergeUnique(state.rawComics, incoming)
            : _mergeUnique(const [], incoming);

        final nextDisplay = state.filter.apply(mergedRaw);
        final effectiveHasNext = paginated.hasNext && incoming.isNotEmpty;
        final nextStatus =
            effectiveHasNext ? FeedStatus.ready : FeedStatus.exhausted;

        final int nextConsecutiveEmpty;
        if (!effectiveHasNext) {
          nextConsecutiveEmpty = 0;
        } else if (mode == _FetchMode.append) {
          final addedVisibleCount =
              nextDisplay.length - state.displayComics.length;
          nextConsecutiveEmpty = addedVisibleCount > 0
              ? 0
              : state.consecutiveFilteredEmptyPages + 1;
        } else {
          nextConsecutiveEmpty =
              (state.filter.isActive && nextDisplay.isEmpty) ? 1 : 0;
        }

        state = state.copyWith(
          status: nextStatus,
          rawComics: mergedRaw,
          displayComics: nextDisplay,
          currentPage: paginated.page,
          hasNext: effectiveHasNext,
          knownTags: updatedKnownTags,
          consecutiveFilteredEmptyPages: nextConsecutiveEmpty,
          clearError: true,
        );
      },
      (failure) {
        if (failure is CancelledFailure) return;
        ref
            .read(notificationProvider.notifier)
            .showError('載入失敗: ${failure.message}');

        switch (mode) {
          case _FetchMode.initial:
            state = state.copyWith(
              status: FeedStatus.initialFailure,
              errorMessage: failure.message,
            );
          case _FetchMode.refresh:
            if (state.rawComics.isEmpty) {
              state = state.copyWith(
                status: FeedStatus.initialFailure,
                errorMessage: failure.message,
              );
            } else {
              state = state.copyWith(
                status:
                    state.hasNext ? FeedStatus.ready : FeedStatus.exhausted,
                clearError: true,
              );
            }
          case _FetchMode.append:
            state = state.copyWith(
              status: FeedStatus.appendFailure,
              errorMessage: failure.message,
            );
        }
      },
    );
  }

  List<ComicCardData> _mergeUnique(
    List<ComicCardData> existing,
    List<ComicCardData> incoming,
  ) {
    final seen = <String>{
      for (final item in existing) '${item.providerId}:${item.comicId}',
    };
    final merged = List<ComicCardData>.from(existing);
    for (final item in incoming) {
      final key = '${item.providerId}:${item.comicId}';
      if (seen.add(key)) {
        merged.add(item);
      }
    }
    return merged;
  }

  Set<String> _extractTags(
    Set<String> currentKnown,
    List<ComicCardData> fetchedComics,
  ) {
    final updated = Set<String>.from(currentKnown);
    bool addedNew = false;

    for (final comic in fetchedComics) {
      for (final tag in comic.tags) {
        if (updated.add(tag)) {
          addedNew = true;
        }
      }
    }

    if (addedNew) {
      _tagsBox.put(_knownTagsKey, updated.toList());
      return updated;
    }
    return currentKnown;
  }
}

final exploreProvider =
    NotifierProvider.autoDispose.family<ExploreNotifier, ExploreFeedState, String>(
  ExploreNotifier.new,
);
