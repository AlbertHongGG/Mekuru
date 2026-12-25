import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/search/domain/models/provider_slot_status.dart';
import 'package:mekuru/features/search/domain/services/global_search_session.dart';

class _FakeMultiRepo implements IComicRepository {
  final List<(String providerId, String keyword, int page)> calls = [];
  final List<CancelToken?> receivedTokens = [];
  late Future<Result<PaginatedResult<ComicSearchResult>, Failure>> Function(
    String providerId,
    String keyword,
    int page,
    CancelToken? cancelToken,
  ) onSearch;

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) {
    calls.add((providerId, keyword, page));
    receivedTokens.add(cancelToken);
    return onSearch(providerId, keyword, page, cancelToken);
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

ComicSearchResult _result(String providerId, String id, String title) =>
    ComicSearchResult(
      providerId: providerId,
      comicId: id,
      title: title,
      coverUrl: '',
    );

void main() {
  const providers = [
    ProviderDescriptor(id: 'p1', name: 'Source 1'),
    ProviderDescriptor(id: 'p2', name: 'Source 2'),
    ProviderDescriptor(id: 'p3', name: 'Source 3'),
  ];

  group('GlobalSearchSession', () {
    test('streams fast provider results first, skips exhausted sources on page 2, and attaches sourceLabel',
        () async {
      final p2Gate = Completer<void>();
      final repo = _FakeMultiRepo()
        ..onSearch = (providerId, keyword, page, cancelToken) async {
          if (providerId == 'p1' && page == 1) {
            return Success(PaginatedResult(
              items: [_result('p1', 'a1', 'Test Alpha')],
              page: 1,
              hasNext: true,
            ));
          }
          if (providerId == 'p1' && page == 2) {
            return Success(PaginatedResult(
              items: [_result('p1', 'a2', 'Test Alpha 2')],
              page: 2,
              hasNext: false,
            ));
          }
          if (providerId == 'p2' && page == 1) {
            await p2Gate.future;
            return Success(PaginatedResult(
              items: [_result('p2', 'b1', 'Test')], // Exact match!
              page: 1,
              hasNext: false, // Exhausted after page 1
            ));
          }
          if (providerId == 'p3' && page == 1) {
            return const Success(PaginatedResult(
              items: [],
              page: 1,
              hasNext: false,
            ));
          }
          throw StateError('Unexpected call: $providerId page $page');
        };

      final session = GlobalSearchSession(
        repository: repo,
        query: SearchQuery.literal('Test'),
        providers: providers,
      );

      final updates = <GlobalSearchStreamUpdate>[];
      final sub = session.fetchInitialPage().listen(updates.add);

      // Allow p1 & p3 to finish while p2 is gated
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(updates.any((u) => u.page1Items.any((c) => c.comicId == 'a1')), isTrue);
      expect(updates.last.isBatchCompleted, isFalse);

      // Release p2 (exact match floats to top of Page 1)
      p2Gate.complete();
      await sub.asFuture<void>();
      await sub.cancel();

      final finalPage1 = updates.last;
      expect(finalPage1.isBatchCompleted, isTrue);
      expect(finalPage1.page1Items.map((c) => '${c.providerId}:${c.comicId}'), [
        'p2:b1',
        'p1:a1',
      ]);
      expect(finalPage1.page1Items.first.sourceLabel, 'Source 2');
      expect(finalPage1.slots['p1']!.phase, ProviderSlotPhase.succeeded);
      expect(finalPage1.slots['p2']!.phase, ProviderSlotPhase.exhausted);
      expect(finalPage1.slots['p3']!.phase, ProviderSlotPhase.empty);
      expect(finalPage1.hasNext, isTrue);

      // Page 2 must ONLY call p1 (skipping exhausted p2 and empty p3)
      final page2 = await session.fetchNextPage();
      expect(page2.isTotalFailure, isFalse);
      expect(page2.appendedItems.map((c) => '${c.providerId}:${c.comicId}'), [
        'p1:a2',
      ]);
      expect(page2.hasNext, isFalse);
      expect(
        repo.calls.where((c) => c.$3 == 2).map((c) => c.$1).toList(),
        ['p1'],
      );
    });

    test('isolates single provider failure and retries only the failed provider',
        () async {
      int p2Attempts = 0;
      final repo = _FakeMultiRepo()
        ..onSearch = (providerId, keyword, page, cancelToken) async {
          if (providerId == 'p1') {
            return Success(PaginatedResult(
              items: [_result('p1', '1', 'Hero 1')],
              page: page,
              hasNext: false,
            ));
          }
          if (providerId == 'p2') {
            p2Attempts++;
            if (p2Attempts == 1) {
              return const Error(NetworkFailure('timeout'));
            }
            return Success(PaginatedResult(
              items: [_result('p2', '2', 'Hero')],
              page: page,
              hasNext: false,
            ));
          }
          return const Success(PaginatedResult(items: [], page: 1, hasNext: false));
        };

      final session = GlobalSearchSession(
        repository: repo,
        query: SearchQuery.literal('Hero'),
        providers: providers,
      );

      final initialUpdates = await session.fetchInitialPage().toList();
      expect(initialUpdates.last.slots['p2']!.phase, ProviderSlotPhase.failed);
      expect(initialUpdates.last.page1Items.map((c) => c.comicId), ['1']);
      expect(session.hasFailedProviders, isTrue);

      final callsBeforeRetry = repo.calls.length;
      final retryUpdates = await session.retryFailedProviders().toList();
      expect(repo.calls.length, callsBeforeRetry + 1); // Only retried p2
      expect(retryUpdates.last.slots['p2']!.phase, ProviderSlotPhase.exhausted);
      expect(
        retryUpdates.last.page1Items.map((c) => '${c.providerId}:${c.comicId}'),
        ['p2:2', 'p1:1'],
      );
    });

    test('cancelAll cancels active Dio CancelTokens immediately', () async {
      final gate = Completer<void>();
      final repo = _FakeMultiRepo()
        ..onSearch = (providerId, keyword, page, cancelToken) async {
          await gate.future;
          if (cancelToken?.isCancelled ?? false) {
            return const Error(CancelledFailure());
          }
          return const Success(PaginatedResult(items: [], page: 1, hasNext: false));
        };

      final session = GlobalSearchSession(
        repository: repo,
        query: SearchQuery.literal('CancelMe'),
        providers: providers,
      );

      final streamFuture = session.fetchInitialPage().toList();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      session.cancelAll();
      expect(session.isCancelled, isTrue);
      expect(
        repo.receivedTokens.where((t) => t != null && t.isCancelled).isNotEmpty,
        isTrue,
      );

      gate.complete();
      await streamFuture;
    });
  });
}
