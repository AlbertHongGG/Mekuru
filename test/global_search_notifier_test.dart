import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/feed_status.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';
import 'package:mekuru/features/search/presentation/providers/global_search_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_history_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_source_preference_provider.dart';

class _IdentityConversionEngine implements IChineseConversionEngine {
  @override
  Future<String> convert(String text, ChineseConversionMode mode) async => text;

  @override
  void dispose() {}
}

class _MemStorage<T> implements ILocalStorage<T> {
  final Map<String, T> _map = {};
  @override
  T? get(String id) => _map[id];
  @override
  List<T> getAll() => _map.values.toList();
  @override
  List<String> get keys => _map.keys.toList();
  @override
  Future<void> put(String id, T item) async => _map[id] = item;
  @override
  Future<void> delete(String id) async => _map.remove(id);
  @override
  Future<void> deleteAll(List<String> ids) async {
    for (final id in ids) {
      _map.remove(id);
    }
  }

  @override
  Future<void> clear() async => _map.clear();
  @override
  Stream<T?> watch(String id) => const Stream.empty();
  @override
  Stream<void> watchAll() => const Stream.empty();
}

class _NoopLogger implements IAppLogger {
  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {}
}

class _StubProvider implements IComicProvider {
  @override
  final ProviderDescriptor descriptor;
  _StubProvider(this.descriptor);

  @override
  String get providerId => descriptor.id;
  @override
  String get providerName => descriptor.name;
  @override
  List<String> get aliases => descriptor.aliases;
  @override
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken}) =>
      throw UnimplementedError();
  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) =>
      throw UnimplementedError();
  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) =>
      throw UnimplementedError();
  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
          String comicId, String chapterId) =>
      throw UnimplementedError();
  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
          String keyword, int page, {CancelToken? cancelToken}) =>
      throw UnimplementedError();
  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
          int page) =>
      throw UnimplementedError();
}

class _MockRepo implements IComicRepository {
  int callCount = 0;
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
    callCount++;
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

ProviderContainer _makeContainer(_MockRepo repo) {
  final registry = ProviderRegistry()
    ..register(_StubProvider(const ProviderDescriptor(id: 'p1', name: 'P1')))
    ..register(_StubProvider(const ProviderDescriptor(id: 'p2', name: 'P2')));

  return ProviderContainer(
    overrides: [
      comicRepositoryProvider.overrideWithValue(repo),
      providerRegistryProvider.overrideWithValue(registry),
      settingsBoxProvider.overrideWithValue(_MemStorage<dynamic>()),
      appLoggerProvider.overrideWithValue(_NoopLogger()),
      chineseConversionServiceProvider.overrideWithValue(
        ChineseConversionService(
          engine: _IdentityConversionEngine(),
        ),
      ),
    ],
  );
}

void main() {
  group('GlobalSearchNotifier', () {
    test('preempts stale search, appends page 2 without reordering page 1, and records history',
        () async {
      final firstGate = Completer<void>();
      final repo = _MockRepo()
        ..onSearch = (providerId, keyword, page, cancelToken) async {
          if (keyword == 'old') {
            await firstGate.future;
            return Success(PaginatedResult(
              items: [
                ComicSearchResult(
                  providerId: providerId,
                  comicId: 'stale_$providerId',
                  title: 'Old',
                ),
              ],
              page: page,
              hasNext: false,
            ));
          }
          if (page == 1) {
            return Success(PaginatedResult(
              items: [
                ComicSearchResult(
                  providerId: providerId,
                  comicId: '${providerId}_p1',
                  title: providerId == 'p2' ? 'New' : 'New Extra',
                ),
              ],
              page: 1,
              hasNext: providerId == 'p1',
            ));
          }
          return Success(PaginatedResult(
            items: [
              ComicSearchResult(
                providerId: providerId,
                comicId: '${providerId}_p2',
                title: 'New', // Even exact match on page 2 must stay appended at tail!
              ),
            ],
            page: 2,
            hasNext: false,
          ));
        };

      final container = _makeContainer(repo);
      addTearDown(container.dispose);

      final notifier = container.read(globalSearchProvider.notifier);

      final staleFuture = notifier.search('old');
      await Future<void>.delayed(Duration.zero);

      await notifier.search('New');
      firstGate.complete();
      await staleFuture;

      var state = container.read(globalSearchProvider);
      expect(state.query.raw, 'New');
      expect(state.status, FeedStatus.ready);
      expect(state.items.map((c) => c.comicId), ['p2_p1', 'p1_p1']);
      expect(container.read(searchHistoryProvider), ['New', 'old']);

      // Page 2 appends strictly at the tail without disturbing Page 1 order
      await notifier.loadNextPage();
      state = container.read(globalSearchProvider);
      expect(state.status, FeedStatus.exhausted);
      expect(state.items.map((c) => c.comicId), ['p2_p1', 'p1_p1', 'p1_p2']);
    });

    test('disabling a provider filters pool immediately with zero extra requests, re-enabling re-searches',
        () async {
      final repo = _MockRepo()
        ..onSearch = (providerId, keyword, page, cancelToken) async {
          return Success(PaginatedResult(
            items: [
              ComicSearchResult(
                providerId: providerId,
                comicId: '${providerId}_1',
                title: 'Naruto',
              ),
            ],
            page: page,
            hasNext: false,
          ));
        };

      final container = _makeContainer(repo);
      addTearDown(container.dispose);

      await container.read(globalSearchProvider.notifier).search('Naruto');
      expect(container.read(globalSearchProvider).items.length, 2);
      final callsAfterSearch = repo.callCount;

      // Disable p2 -> zero network calls, immediate removal from pool
      await container
          .read(searchSourcePreferenceProvider.notifier)
          .toggle('p2');
      expect(repo.callCount, callsAfterSearch);
      expect(
        container.read(globalSearchProvider).items.map((c) => c.providerId),
        ['p1'],
      );

      // Re-enable p2 -> triggers fresh search restoring both providers
      await container
          .read(searchSourcePreferenceProvider.notifier)
          .toggle('p2');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.callCount, greaterThan(callsAfterSearch));
      expect(container.read(globalSearchProvider).items.length, 2);
    });
  });
}
