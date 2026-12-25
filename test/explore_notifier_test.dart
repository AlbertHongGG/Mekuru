import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/explore/domain/models/explore_feed_state.dart';
import 'package:mekuru/features/explore/presentation/providers/explore_provider.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';

class _StubConversionEngine implements IChineseConversionEngine {
  final Future<String> Function(String text, ChineseConversionMode mode)
      _onConvert;

  _StubConversionEngine(this._onConvert);

  @override
  Future<String> convert(String text, ChineseConversionMode mode) =>
      _onConvert(text, mode);

  @override
  void dispose() {}
}

class _InMemoryLocalStorage<T> implements ILocalStorage<T> {
  final Map<String, T> _store = {};

  @override
  T? get(String id) => _store[id];

  @override
  List<T> getAll() => _store.values.toList();

  @override
  List<String> get keys => _store.keys.toList();

  @override
  Future<void> put(String id, T item) async {
    _store[id] = item;
  }

  @override
  Future<void> delete(String id) async {
    _store.remove(id);
  }

  @override
  Future<void> deleteAll(List<String> ids) async {
    for (final id in ids) {
      _store.remove(id);
    }
  }

  @override
  Future<void> clear() async {
    _store.clear();
  }

  @override
  Stream<T?> watch(String id) => const Stream.empty();

  @override
  Stream<void> watchAll() => const Stream.empty();
}

class _NoopAppLogger implements IAppLogger {
  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {}
}

class _PassthroughChineseService implements IChineseConversionService {
  @override
  bool containsChinese(String text) => false;

  @override
  Future<String> toSimplified(String text) async => text;

  @override
  Future<String> toTraditional(String text) async => text;
}

class _FakeComicRepository implements IComicRepository {
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> Function(
    String providerId,
    int page,
  )? onExplore;

  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> Function(
    String providerId,
    String keyword,
    int page,
  )? onSearch;

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
    String providerId,
    int page,
  ) {
    return onExplore!(providerId, page);
  }

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) {
    return onSearch!(providerId, keyword, page);
  }

  @override
  Future<Result<ComicDetail, Failure>> getComic(String providerId, String comicId) =>
      throw UnimplementedError();

  @override
  Future<Result<List<Chapter>, Failure>> getChapters(String providerId, String comicId) =>
      throw UnimplementedError();

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
    String providerId,
    String comicId,
    String chapterId,
  ) =>
      throw UnimplementedError();
}

ComicExploreResult _exploreComic(
  String id, {
  String providerId = 'test_src',
  List<String> tags = const ['熱血'],
}) {
  return ComicExploreResult(
    comicId: id,
    providerId: providerId,
    title: 'Comic $id',
    coverUrl: 'https://example.com/$id.jpg',
    tags: tags,
  );
}

ComicSearchResult _searchComic(
  String id, {
  String providerId = 'test_src',
  List<String> tags = const ['冒險'],
}) {
  return ComicSearchResult(
    comicId: id,
    providerId: providerId,
    title: 'Search $id',
    coverUrl: 'https://example.com/s_$id.jpg',
    tags: tags,
  );
}

ProviderContainer _createContainer({
  required _FakeComicRepository repo,
  _InMemoryLocalStorage<dynamic>? tagsBox,
}) {
  return ProviderContainer(
    overrides: [
      comicRepositoryProvider.overrideWithValue(repo),
      tagsBoxProvider.overrideWithValue(tagsBox ?? _InMemoryLocalStorage<dynamic>()),
      appLoggerProvider.overrideWithValue(_NoopAppLogger()),
      chineseConversionServiceProvider.overrideWithValue(_PassthroughChineseService()),
    ],
  );
}

Future<void> _pumpMicrotasks() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  const sourceId = 'test_src';

  group('ExploreNotifier', () {
    test('loads initial page, extracts known tags, and deduplicates appended pages', () async {
      final repo = _FakeComicRepository()
        ..onExplore = (_, page) async {
          if (page == 1) {
            return Success(PaginatedResult(
              items: [
                _exploreComic('1', tags: ['熱血']),
                _exploreComic('2', tags: ['校園']),
              ],
              page: 1,
              hasNext: true,
            ));
          }
          // Page 2 intentionally repeats comic '2' to simulate server offset shift
          return Success(PaginatedResult(
            items: [
              _exploreComic('2', tags: ['校園']),
              _exploreComic('3', tags: ['奇幻']),
            ],
            page: 2,
            hasNext: false,
          ));
        };

      final container = _createContainer(repo: repo);
      addTearDown(container.dispose);

      // Keep autoDispose provider alive during test
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();

      var state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.ready);
      expect(state.currentPage, 1);
      expect(state.hasNext, isTrue);
      expect(state.displayComics.map((c) => c.comicId), ['1', '2']);
      expect(state.knownTags, {'熱血', '校園'});

      await container.read(exploreProvider(sourceId).notifier).loadNextPage();

      state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.exhausted);
      expect(state.currentPage, 2);
      expect(state.hasNext, isFalse);
      expect(state.displayComics.map((c) => c.comicId), ['1', '2', '3']);
      expect(state.knownTags, {'熱血', '校園', '奇幻'});
    });

    test('preserves loaded comics on appendFailure and allows manual retry', () async {
      int page2Attempts = 0;
      final repo = _FakeComicRepository()
        ..onExplore = (_, page) async {
          if (page == 1) {
            return Success(PaginatedResult(
              items: [_exploreComic('1'), _exploreComic('2')],
              page: 1,
              hasNext: true,
            ));
          }
          page2Attempts++;
          if (page2Attempts == 1) {
            return const Error(NetworkFailure('timeout'));
          }
          return Success(PaginatedResult(
            items: [_exploreComic('3')],
            page: 2,
            hasNext: false,
          ));
        };

      final container = _createContainer(repo: repo);
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();

      final notifier = container.read(exploreProvider(sourceId).notifier);
      await notifier.loadNextPage();

      var state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.appendFailure);
      expect(state.errorMessage, 'timeout');
      expect(state.displayComics.map((c) => c.comicId), ['1', '2']);
      expect(state.canAutoPrefetch, isFalse);
      expect(state.canManualLoadMore, isTrue);

      // Automatic prefetch must NOT fire while in appendFailure
      await notifier.loadNextPage(isManual: false);
      expect(page2Attempts, 1);

      // Manual retry recovers cleanly and appends page 2
      await notifier.loadNextPage(isManual: true);
      state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.exhausted);
      expect(state.errorMessage, isNull);
      expect(state.displayComics.map((c) => c.comicId), ['1', '2', '3']);
    });

    test('search immediately preempts in-flight loadNextPage and discards stale response', () async {
      final page2Completer =
          Completer<Result<PaginatedResult<ComicExploreResult>, Failure>>();
      final searchCompleter =
          Completer<Result<PaginatedResult<ComicSearchResult>, Failure>>();

      final repo = _FakeComicRepository()
        ..onExplore = (_, page) {
          if (page == 1) {
            return Future.value(Success(PaginatedResult(
              items: [_exploreComic('1')],
              page: 1,
              hasNext: true,
            )));
          }
          return page2Completer.future;
        }
        ..onSearch = (_, keyword, page) => searchCompleter.future;

      final container = _createContainer(repo: repo);
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();

      final notifier = container.read(exploreProvider(sourceId).notifier);

      // Start page 2 loadNextPage (stays pending)
      final staleFuture = notifier.loadNextPage();
      expect(container.read(exploreProvider(sourceId)).status, FeedStatus.loadingMore);

      // User immediately triggers search while page 2 is still in flight
      final searchFuture = notifier.search('onepiece');
      expect(container.read(exploreProvider(sourceId)).status, FeedStatus.initialLoading);
      expect(container.read(exploreProvider(sourceId)).searchQuery.raw, 'onepiece');

      // Search finishes first
      searchCompleter.complete(Success(PaginatedResult(
        items: [_searchComic('s1')],
        page: 1,
        hasNext: false,
      )));
      await searchFuture;

      expect(container.read(exploreProvider(sourceId)).displayComics.map((c) => c.comicId), ['s1']);
      expect(container.read(exploreProvider(sourceId)).status, FeedStatus.exhausted);

      // Stale page 2 resolves late -> must be ignored completely
      page2Completer.complete(Success(PaginatedResult(
        items: [_exploreComic('stale_2')],
        page: 2,
        hasNext: true,
      )));
      await staleFuture;

      final finalState = container.read(exploreProvider(sourceId));
      expect(finalState.searchQuery.raw, 'onepiece');
      expect(finalState.status, FeedStatus.exhausted);
      expect(finalState.displayComics.map((c) => c.comicId), ['s1']);
    });

    test('refresh preserves existing comics while refreshing and on refresh failure', () async {
      int page1Calls = 0;
      final refreshCompleter =
          Completer<Result<PaginatedResult<ComicExploreResult>, Failure>>();

      final repo = _FakeComicRepository()
        ..onExplore = (_, page) {
          page1Calls++;
          if (page1Calls == 1) {
            return Future.value(Success(PaginatedResult(
              items: [_exploreComic('1'), _exploreComic('2')],
              page: 1,
              hasNext: true,
            )));
          }
          return refreshCompleter.future;
        };

      final container = _createContainer(repo: repo);
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();

      final notifier = container.read(exploreProvider(sourceId).notifier);
      final refreshFuture = notifier.refresh();

      // While refreshing, existing comics remain visible
      var state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.refreshing);
      expect(state.displayComics.map((c) => c.comicId), ['1', '2']);

      // Refresh fails -> keeps existing comics and returns to ready
      refreshCompleter.complete(const Error(NetworkFailure('offline')));
      await refreshFuture;

      state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.ready);
      expect(state.displayComics.map((c) => c.comicId), ['1', '2']);
    });

    test('pauses auto-fill after 3 consecutive filtered empty pages and resumes on manual trigger', () async {
      final repo = _FakeComicRepository()
        ..onExplore = (_, page) async {
          if (page <= 4) {
            return Success(PaginatedResult(
              items: [_exploreComic('p$page', tags: ['戀愛'])],
              page: page,
              hasNext: true,
            ));
          }
          return Success(PaginatedResult(
            items: [_exploreComic('p5', tags: ['科幻'])],
            page: page,
            hasNext: true,
          ));
        };

      final tagsBox = _InMemoryLocalStorage<dynamic>();
      await tagsBox.put('${sourceId}_activeTags', ['科幻']);

      final container = _createContainer(repo: repo, tagsBox: tagsBox);
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();
      final notifier = container.read(exploreProvider(sourceId).notifier);

      // Page 1 had 0 matches -> consecutive = 1
      var state = container.read(exploreProvider(sourceId));
      expect(state.displayComics, isEmpty);
      expect(state.consecutiveFilteredEmptyPages, 1);
      expect(state.canAutoPrefetch, isTrue);

      // Page 2 -> consecutive = 2
      await notifier.loadNextPage();
      state = container.read(exploreProvider(sourceId));
      expect(state.consecutiveFilteredEmptyPages, 2);
      expect(state.canAutoPrefetch, isTrue);

      // Page 3 -> consecutive = 3 -> circuit breaker pauses auto-fill
      await notifier.loadNextPage();
      state = container.read(exploreProvider(sourceId));
      expect(state.consecutiveFilteredEmptyPages, 3);
      expect(state.isAutoFillPaused, isTrue);
      expect(state.canAutoPrefetch, isFalse);

      // Automatic call is blocked
      await notifier.loadNextPage(isManual: false);
      expect(container.read(exploreProvider(sourceId)).currentPage, 3);

      // Manual continue resets counter and scans page 4 -> page 5 finds match
      await notifier.loadNextPage(isManual: true);
      state = container.read(exploreProvider(sourceId));
      expect(state.currentPage, 4);
      expect(state.consecutiveFilteredEmptyPages, 1);
      expect(state.canAutoPrefetch, isTrue);

      await notifier.loadNextPage();
      state = container.read(exploreProvider(sourceId));
      expect(state.currentPage, 5);
      expect(state.consecutiveFilteredEmptyPages, 0);
      expect(state.displayComics.map((c) => c.comicId), ['p5']);
    });

    test('converges to exhausted if server reports hasNext=true but returns empty items', () async {
      final repo = _FakeComicRepository()
        ..onExplore = (_, page) async {
          if (page == 1) {
            return Success(PaginatedResult(
              items: [_exploreComic('1')],
              page: 1,
              hasNext: true,
            ));
          }
          return const Success(PaginatedResult(
            items: [],
            page: 2,
            hasNext: true,
          ));
        };

      final container = _createContainer(repo: repo);
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();
      await container.read(exploreProvider(sourceId).notifier).loadNextPage();

      final state = container.read(exploreProvider(sourceId));
      expect(state.status, FeedStatus.exhausted);
      expect(state.hasNext, isFalse);
    });

    test('Chinese search tracks per-variant exhaustion across pages and resets cursors on refresh',
        () async {
      final searchCalls = <(String, int)>[];
      final repo = _FakeComicRepository()
        ..onExplore = (_, page) async {
          return const Success(PaginatedResult(
            items: [],
            page: 1,
            hasNext: false,
          ));
        }
        ..onSearch = (_, keyword, page) async {
          searchCalls.add((keyword, page));
          if (keyword == '進擊' && page == 1) {
            return Success(PaginatedResult(
              items: [_searchComic('t1')],
              page: 1,
              hasNext: false, // Traditional exhausted on page 1
            ));
          }
          if (keyword == '进击' && page == 1) {
            return Success(PaginatedResult(
              items: [_searchComic('s1')],
              page: 1,
              hasNext: true,
            ));
          }
          if (keyword == '进击' && page == 2) {
            return Success(PaginatedResult(
              items: [_searchComic('s2')],
              page: 2,
              hasNext: false,
            ));
          }
          return const Success(PaginatedResult(items: [], page: 1, hasNext: false));
        };

      final container = ProviderContainer(
        overrides: [
          comicRepositoryProvider.overrideWithValue(repo),
          tagsBoxProvider.overrideWithValue(_InMemoryLocalStorage<dynamic>()),
          appLoggerProvider.overrideWithValue(_NoopAppLogger()),
          chineseConversionServiceProvider.overrideWithValue(
            ChineseConversionService(
              engine: _StubConversionEngine((t, mode) async {
                if (mode == ChineseConversionMode.s2t && t == '进击') return '進擊';
                if (mode == ChineseConversionMode.t2s && t == '進擊') return '进击';
                return t;
              }),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(exploreProvider(sourceId), (_, _) {});
      addTearDown(sub.close);

      await _pumpMicrotasks();
      final notifier = container.read(exploreProvider(sourceId).notifier);

      await notifier.search('進擊');
      expect(searchCalls, [('進擊', 1), ('进击', 1)]);
      expect(
        container.read(exploreProvider(sourceId)).displayComics.map((c) => c.comicId),
        ['t1', 's1'],
      );

      // Page 2 skips exhausted '進擊' and only fetches '进击'
      await notifier.loadNextPage();
      expect(searchCalls, [('進擊', 1), ('进击', 1), ('进击', 2)]);
      expect(
        container.read(exploreProvider(sourceId)).displayComics.map((c) => c.comicId),
        ['t1', 's1', 's2'],
      );

      // Refresh resets session cursors and fetches both variants for page 1 again
      await notifier.refresh();
      expect(
        searchCalls,
        [('進擊', 1), ('进击', 1), ('进击', 2), ('進擊', 1), ('进击', 1)],
      );
    });
  });
}
