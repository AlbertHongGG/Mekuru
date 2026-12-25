import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/comic/domain/services/comic_search_session.dart';

class _RecordingRepository implements IComicRepository {
  final List<(String keyword, int page)> calls = [];
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> Function(
    String keyword,
    int page, {
    CancelToken? cancelToken,
  })? handler;

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) {
    calls.add((keyword, page));
    return handler!(keyword, page, cancelToken: cancelToken);
  }

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
          String providerId, int page) =>
      throw UnimplementedError();

  @override
  Future<Result<ComicDetail, Failure>> getComic(
          String providerId, String comicId) =>
      throw UnimplementedError();

  @override
  Future<Result<List<Chapter>, Failure>> getChapters(
          String providerId, String comicId) =>
      throw UnimplementedError();

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
          String providerId, String comicId, String chapterId) =>
      throw UnimplementedError();
}

ComicSearchResult _comic(String id, String title) => ComicSearchResult(
      comicId: id,
      providerId: 'comicwf',
      title: title,
      coverUrl: '',
    );

void main() {
  group('ComicSearchSession', () {
    test('stops requesting exhausted variant on subsequent pages while continuing active variant',
        () async {
      final repo = _RecordingRepository()
        ..handler = (keyword, page, {cancelToken}) async {
          if (keyword == '進擊' && page == 1) {
            return Success(PaginatedResult(
              items: [_comic('t1', '進擊1'), _comic('shared', '進擊共有')],
              page: 1,
              hasNext: false, // Traditional exhausted on page 1
            ));
          }
          if (keyword == '进击' && page == 1) {
            return Success(PaginatedResult(
              items: [_comic('shared', '进击共有'), _comic('s1', '进击1')],
              page: 1,
              hasNext: true, // Simplified still has page 2
            ));
          }
          if (keyword == '进击' && page == 2) {
            return Success(PaginatedResult(
              items: [_comic('s2', '进击2')],
              page: 2,
              hasNext: false,
            ));
          }
          throw StateError('Unexpected call: ($keyword, $page)');
        };

      final query = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final session = ComicSearchSession(
        repository: repo,
        providerId: 'comicwf',
        query: query,
      );

      // Page 1: requests both variants, interleaves with Trad priority, deduplicates 'shared'
      final page1 = (await session.fetchPage(1)).getOrThrow();
      expect(repo.calls, [('進擊', 1), ('进击', 1)]);
      expect(page1.paginated.items.map((c) => c.comicId), ['t1', 'shared', 's1']);
      expect(page1.paginated.hasNext, isTrue);

      // Page 2: ONLY requests '进击', completely skips exhausted '進擊'
      final page2 = (await session.fetchPage(2)).getOrThrow();
      expect(repo.calls, [('進擊', 1), ('进击', 1), ('进击', 2)]);
      expect(page2.paginated.items.map((c) => c.comicId), ['s2']);
      expect(page2.paginated.hasNext, isFalse);

      // Page 3 after full exhaustion: zero additional network calls
      final page3 = (await session.fetchPage(3)).getOrThrow();
      expect(repo.calls.length, 3);
      expect(page3.paginated.items, isEmpty);
      expect(page3.paginated.hasNext, isFalse);
    });

    test('preserves cursors on full failure so retry succeeds, and surfaces partial failures',
        () async {
      int attempt = 0;
      final repo = _RecordingRepository()
        ..handler = (keyword, page, {cancelToken}) async {
          attempt++;
          // First page 1 call: both fail
          if (attempt <= 2) {
            return const Error(NetworkFailure('down'));
          }
          // Retry page 1: Traditional succeeds, Simplified fails (partial failure)
          if (keyword == '進擊') {
            return Success(PaginatedResult(
              items: [_comic('t1', '進擊1')],
              page: page,
              hasNext: false,
            ));
          }
          return const Error(NetworkFailure('rate limited'));
        };

      final query = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final session = ComicSearchSession(
        repository: repo,
        providerId: 'comicwf',
        query: query,
      );

      final firstResult = await session.fetchPage(1);
      expect(firstResult.isFailure, isTrue);
      expect(session.hasNext, isTrue); // Cursors untouched for retry

      final retryOutcome = (await session.fetchPage(1)).getOrThrow();
      expect(retryOutcome.paginated.items.map((c) => c.comicId), ['t1']);
      expect(retryOutcome.hasPartialFailures, isTrue);
      expect(retryOutcome.partialFailures.first.message, 'rate limited');
    });

    test('sends only a single request for non-Chinese or single-variant query',
        () async {
      final repo = _RecordingRepository()
        ..handler = (keyword, page, {cancelToken}) async => Success(PaginatedResult(
              items: [_comic('n1', 'Naruto')],
              page: page,
              hasNext: false,
            ));

      final session = ComicSearchSession(
        repository: repo,
        providerId: 'comicwf',
        query: SearchQuery.literal('Naruto'),
      );

      final outcome = (await session.fetchPage(1)).getOrThrow();
      expect(repo.calls, [('Naruto', 1)]);
      expect(outcome.paginated.items.map((c) => c.comicId), ['n1']);
    });

    test('preserves cursors and returns CancelledFailure when cancelled before fetch',
        () async {
      final token = CancelToken();
      final repo = _RecordingRepository()
        ..handler = (keyword, page, {cancelToken}) async {
          if (cancelToken?.isCancelled ?? false) {
            return const Error(CancelledFailure());
          }
          return Success(PaginatedResult(
            items: [_comic('c1', 'Comic 1')],
            page: page,
            hasNext: false,
          ));
        };

      final session = ComicSearchSession(
        repository: repo,
        providerId: 'comicwf',
        query: SearchQuery.resolved(
          raw: '進擊',
          remoteVariants: const ['進擊', '进击'],
          localVariants: const ['進擊', '进击'],
        ),
      );

      token.cancel('user typed new query');
      final cancelledRes = await session.fetchPage(1, cancelToken: token);
      expect(cancelledRes.isFailure, isTrue);
      cancelledRes.fold(
        (_) => fail('expected failure'),
        (f) => expect(f, isA<CancelledFailure>()),
      );
      expect(repo.calls, isEmpty);
      expect(session.hasNext, isTrue);

      final freshRes = (await session.fetchPage(1)).getOrThrow();
      expect(freshRes.paginated.items.map((c) => c.comicId), ['c1']);
    });
  });
}
