import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/comic/data/repositories/comic_source_repository.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/explore/presentation/pages/explore_page.dart';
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
    int page, {
    CancelToken? cancelToken,
  }) async =>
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

class _StubComicProvider implements IComicProvider {
  @override
  final ProviderDescriptor descriptor;

  _StubComicProvider(this.descriptor);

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

Widget _buildTestApp({
  required _FakeRepo repo,
  _MemoryStorage<dynamic>? tagsBox,
  ProviderRegistry? registry,
}) {
  final settingsBox = _MemoryStorage<dynamic>();
  settingsBox.put('exploreSourceId', 'comicwf');

  final effectiveRegistry = registry ??
      (ProviderRegistry()
        ..register(
          _StubComicProvider(
            const ProviderDescriptor(id: 'comicwf', name: 'ComicWF'),
          ),
        )
        ..register(
          _StubComicProvider(
            const ProviderDescriptor(id: 'copymg', name: 'CopyMG'),
          ),
        ));

  return ProviderScope(
    overrides: [
      comicRepositoryProvider.overrideWithValue(repo),
      providerRegistryProvider.overrideWithValue(effectiveRegistry),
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

    testWidgets(
        'local source inline AppSearchBar supports Traditional/Simplified search, in-place edit, and X to close',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final localComics = [
        LocalComicEntity(
          archiveId: 'copymg_l1',
          originProviderId: 'copymg',
          originComicId: 'l1',
          title: '进击的巨人',
          author: '谏山创',
          coverPath: '',
          archivedAt: DateTime(2025, 1, 1),
        ),
        LocalComicEntity(
          archiveId: 'webtoon_l2',
          originProviderId: 'webtoon',
          originComicId: 'l2',
          title: '進擊的番外',
          author: '諫山創',
          coverPath: '',
          archivedAt: DateTime(2025, 1, 2),
        ),
        LocalComicEntity(
          archiveId: 'manwa_l3',
          originProviderId: 'manwa',
          originComicId: 'l3',
          title: '火影忍者',
          author: '岸本齊史',
          coverPath: '',
          archivedAt: DateTime(2025, 1, 3),
        ),
      ];

      final archiveRepo = _StubLocalArchiveRepository(localComics);
      final registry = ProviderRegistry()
        ..register(LocalProvider(archiveRepo, _StubArchiveMediaStorage()));
      final repo = ComicSourceRepository(registry);

      final settingsBox = _MemoryStorage<dynamic>();
      await settingsBox.put('exploreSourceId', 'local');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            comicRepositoryProvider.overrideWithValue(repo),
            providerRegistryProvider.overrideWithValue(registry),
            localArchiveRepositoryProvider.overrideWithValue(archiveRepo),
            settingsBoxProvider.overrideWithValue(settingsBox),
            tagsBoxProvider.overrideWithValue(_MemoryStorage<dynamic>()),
            appLoggerProvider.overrideWithValue(_NoopLogger()),
            chineseConversionServiceProvider.overrideWithValue(
              ChineseConversionService(
                engine: _StubConversionEngine((t, mode) async {
                  if (mode == ChineseConversionMode.s2t && t == '进击') {
                    return '進擊';
                  }
                  if (mode == ChineseConversionMode.t2s && t == '進擊') {
                    return '进击';
                  }
                  return t;
                }),
              ),
            ),
          ],
          child: const MaterialApp(home: ExplorePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('进击的巨人'), findsOneWidget);
      expect(find.text('進擊的番外'), findsOneWidget);
      expect(find.text('火影忍者'), findsOneWidget);

      // Open inline AppSearchBar and submit Traditional Chinese query
      await tester.tap(find.byKey(const Key('explore_search_open_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('explore_search_input')),
        '  進擊  ',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      // Search bar remains editable with normalized query
      final inputField =
          tester.widget<TextField>(find.byKey(const Key('explore_search_input')));
      expect(inputField.controller?.text, '進擊');
      expect(find.text('进击的巨人'), findsOneWidget);
      expect(find.text('進擊的番外'), findsOneWidget);
      expect(find.text('火影忍者'), findsNothing);

      // Edit query directly in place without closing/reopening
      await tester.enterText(
        find.byKey(const Key('explore_search_input')),
        '火影',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('火影忍者'), findsOneWidget);
      expect(find.text('进击的巨人'), findsNothing);

      // Tap X directly closes search and restores source switch title
      await tester.tap(find.byKey(const Key('explore_search_clear_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('explore_search_input')), findsNothing);
      expect(find.byKey(const Key('explore_source_switch_button')), findsOneWidget);
    });

    testWidgets(
        'source switch button in AppBar opens bottom sheet drawer and switches explore source',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeRepo()
        ..onExplore = (providerId, page) async {
          return Success(PaginatedResult(
            items: [
              ComicExploreResult(
                comicId: '${providerId}_1',
                providerId: providerId,
                title: 'From $providerId',
                coverUrl: '',
              ),
            ],
            page: page,
            hasNext: false,
          ));
        };

      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('ComicWF'), findsOneWidget);
      expect(find.text('From comicwf'), findsOneWidget);

      // Tap source switch button to open bottom sheet drawer
      await tester.tap(find.byKey(const Key('explore_source_switch_button')));
      await tester.pumpAndSettle();

      expect(find.text('選擇漫畫來源'), findsOneWidget);
      expect(find.text('CopyMG'), findsOneWidget);

      // Select CopyMG in drawer
      await tester.tap(find.text('CopyMG'));
      await tester.pumpAndSettle();

      expect(find.text('From copymg'), findsOneWidget);
    });
  });
}

class _StubLocalArchiveRepository implements ILocalArchiveRepository {
  final List<LocalComicEntity> comics;
  _StubLocalArchiveRepository(this.comics);

  @override
  Future<List<LocalComicEntity>> getAllComics() async => comics;

  @override
  Future<LocalComicEntity?> getComic(String archiveId) async =>
      comics.where((c) => c.archiveId == archiveId).firstOrNull;

  @override
  Future<bool> hasComic(String archiveId) async =>
      comics.any((c) => c.archiveId == archiveId);

  @override
  Future<void> saveComic(LocalComicEntity comic) async {}

  @override
  Future<void> deleteComicRecord(String archiveId) async {}

  @override
  Stream<ArchiveChangeEvent> watchChanges() => const Stream.empty();
}

class _StubArchiveMediaStorage implements IArchiveMediaStorage {
  @override
  Future<String> saveCover(String archiveId, Uint8List bytes) async => '';

  @override
  Future<String> savePage(
    String archiveId,
    String chapterId,
    int pageIndex,
    Uint8List bytes,
  ) async =>
      '';

  @override
  Future<List<String>> listChapterPages(
    String archiveId,
    String chapterId,
  ) async =>
      const [];

  @override
  Future<Uint8List?> readImage(String relativePath) async => null;

  @override
  Future<void> deleteComicMedia(String archiveId) async {}

  @override
  Future<void> deleteChapterMedia(String archiveId, String chapterId) async {}

  @override
  Future<String> getBaseDirectoryPath() async => '';

  @override
  Future<String> getComicDirectoryPath(String archiveId) async => '';
}
