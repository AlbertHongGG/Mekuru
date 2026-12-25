import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/utils/chinese_conversion_service.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/explore/presentation/pages/explore_page.dart';
import 'package:mekuru/features/logger/domain/models/log_entry.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';

class _MemoryStorage<T> implements ILocalStorage<T> {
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
  void logApi(ApiLogEntry entry) {}

  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {}
}

class _PassthroughChinese implements IChineseConversionService {
  @override
  bool containsChinese(String text) => false;

  @override
  Future<String> toSimplified(String text) async => text;

  @override
  Future<String> toTraditional(String text) async => text;
}

class _FakeRepo implements IComicRepository {
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> Function(
    String providerId,
    int page,
  )? onExplore;

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
    String providerId,
    int page,
  ) =>
      onExplore!(providerId, page);

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page,
  ) async =>
      const Success(PaginatedResult(items: [], page: 1, hasNext: false));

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
    String providerId,
    String comicId,
    String chapterId,
  ) =>
      throw UnimplementedError();
}

List<ComicExploreResult> _makeExplorePage(
  int page,
  int count, {
  List<String> tags = const ['熱血'],
}) {
  return List.generate(
    count,
    (i) => ComicExploreResult(
      comicId: 'p${page}_$i',
      providerId: 'comicwf',
      title: 'Comic P$page-$i',
      coverUrl: '',
      tags: tags,
    ),
  );
}

Widget _buildTestApp({
  required _FakeRepo repo,
  _MemoryStorage<dynamic>? tagsBox,
}) {
  final settingsBox = _MemoryStorage<dynamic>();
  settingsBox.put('currentSourceId', 'comicwf');

  return ProviderScope(
    overrides: [
      comicRepositoryProvider.overrideWithValue(repo),
      settingsBoxProvider.overrideWithValue(settingsBox),
      tagsBoxProvider.overrideWithValue(tagsBox ?? _MemoryStorage<dynamic>()),
      appLoggerProvider.overrideWithValue(_NoopLogger()),
      chineseConversionServiceProvider
          .overrideWithValue(_PassthroughChinese()),
    ],
    child: const MaterialApp(
      home: ExplorePage(),
    ),
  );
}

void main() {
  group('ExplorePage Integration Tests', () {
    testWidgets(
        'preserves loaded comics on page 2 failure and recovers via footer retry button',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int page2Attempts = 0;
      final repo = _FakeRepo()
        ..onExplore = (_, page) async {
          if (page == 1) {
            // 4 items -> triggers underflow auto-fill for page 2 immediately
            return Success(PaginatedResult(
              items: _makeExplorePage(1, 4),
              page: 1,
              hasNext: true,
            ));
          }
          page2Attempts++;
          if (page2Attempts == 1) {
            return const Error(NetworkFailure('第2頁連線失敗'));
          }
          return Success(PaginatedResult(
            items: _makeExplorePage(2, 4),
            page: 2,
            hasNext: false,
          ));
        };

      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pumpAndSettle();

      // Page 1 comics must STILL be rendered; footer shows localized error + retry
      expect(find.text('Comic P1-0'), findsOneWidget);
      expect(find.text('第2頁連線失敗'), findsOneWidget);
      expect(find.text('重試'), findsOneWidget);

      // Tap retry button in footer
      await tester.tap(find.text('重試'));
      await tester.pumpAndSettle();

      expect(find.text('Comic P1-0'), findsOneWidget);
      expect(find.text('Comic P2-0'), findsOneWidget);

      // Scroll down to verify exhausted footer renders at end of list
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('已顯示全部內容'), findsOneWidget);

      // Drain notification auto-dismiss timers cleanly
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets(
        'auto-fills pages when filter produces empty display list and pauses cleanly at circuit breaker',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fetchedPages = <int>[];
      final repo = _FakeRepo()
        ..onExplore = (_, page) async {
          fetchedPages.add(page);
          return Success(PaginatedResult(
            items: _makeExplorePage(page, 6, tags: ['戀愛']),
            page: page,
            hasNext: true,
          ));
        };

      final tagsBox = _MemoryStorage<dynamic>();
      await tagsBox.put('comicwf_activeTags', ['科幻']);

      await tester.pumpWidget(_buildTestApp(repo: repo, tagsBox: tagsBox));
      await tester.pumpAndSettle();

      // Automatically scanned pages 1, 2, 3 and paused at circuit breaker without infinite loop
      expect(fetchedPages, [1, 2, 3]);
      expect(find.text('已連續掃描 3 頁無符合篩選條件的漫畫'), findsOneWidget);
      expect(find.text('繼續載入更多'), findsOneWidget);
      expect(find.text('清除篩選'), findsOneWidget);

      // Clearing filter immediately reveals all already-fetched comics without re-fetching
      await tester.tap(find.text('清除篩選'));
      await tester.pumpAndSettle();

      expect(find.text('Comic P1-0'), findsOneWidget);

      // Drain notification auto-dismiss timers cleanly
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
