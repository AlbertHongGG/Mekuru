import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/widgets/app_switch.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';
import 'package:mekuru/features/search/data/repositories/search_history_repository.dart';
import 'package:mekuru/features/search/presentation/pages/global_search_page.dart';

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

class _PassthroughChinese implements IChineseConversionService {
  @override
  bool containsChinese(String text) => false;
  @override
  Future<String> toSimplified(String text) async => text;
  @override
  Future<String> toTraditional(String text) async => text;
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

class _FakeRepo implements IComicRepository {
  late Future<Result<PaginatedResult<ComicSearchResult>, Failure>> Function(
    String providerId,
    String keyword,
    int page,
  ) onSearch;

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) =>
      onSearch(providerId, keyword, page);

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

Widget _buildTestApp(_FakeRepo repo, {_MemStorage<dynamic>? settingsBox}) {
  final registry = ProviderRegistry()
    ..register(
      _StubProvider(const ProviderDescriptor(id: 'comicwf', name: 'ComicWF')),
    )
    ..register(
      _StubProvider(const ProviderDescriptor(id: 'copymg', name: 'CopyMG')),
    );

  return ProviderScope(
    overrides: [
      comicRepositoryProvider.overrideWithValue(repo),
      providerRegistryProvider.overrideWithValue(registry),
      settingsBoxProvider.overrideWithValue(settingsBox ?? _MemStorage<dynamic>()),
      appLoggerProvider.overrideWithValue(_NoopLogger()),
      chineseConversionServiceProvider
          .overrideWithValue(_PassthroughChinese()),
    ],
    child: const MaterialApp(
      home: GlobalSearchPage(),
    ),
  );
}

void main() {
  group('GlobalSearchPage Widget Tests', () {
    testWidgets(
        'renders unified pool with provider badges, partial failure retry, and source drawer',
        (tester) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int copymgAttempts = 0;
      final repo = _FakeRepo()
        ..onSearch = (providerId, keyword, page) async {
          if (providerId == 'comicwf') {
            return Success(PaginatedResult(
              items: const [
                ComicSearchResult(
                  providerId: 'comicwf',
                  comicId: 'cw1',
                  title: 'Naruto',
                  coverUrl: '',
                ),
              ],
              page: page,
              hasNext: false,
            ));
          }
          copymgAttempts++;
          if (copymgAttempts == 1) {
            return const Error(NetworkFailure('CopyMG timeout'));
          }
          return Success(PaginatedResult(
            items: const [
              ComicSearchResult(
                providerId: 'copymg',
                comicId: 'cm1',
                title: 'Naruto Shippuuden',
                coverUrl: '',
              ),
            ],
            page: page,
            hasNext: false,
          ));
        };

      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Idle editorial home visible
      expect(find.text('全域搜尋'), findsOneWidget);
      expect(find.text('GLOBAL SEARCH'), findsOneWidget);
      expect(find.text('輸入關鍵字開始搜尋'), findsOneWidget);

      // Submit search -> header collapses smoothly
      await tester.enterText(
        find.byKey(const Key('global_search_input')),
        'Naruto',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('GLOBAL SEARCH'), findsNothing);

      // Unified pool displays ComicWF card with provider badge + partial failure banner
      expect(find.text('Naruto'), findsWidgets);
      expect(find.text('ComicWF'), findsOneWidget);
      expect(
        find.byKey(const Key('global_search_partial_failure_banner')),
        findsOneWidget,
      );
      expect(find.text('部分來源失敗'), findsOneWidget);

      // Tap retry in banner -> CopyMG recovers and joins the same pool
      await tester.tap(find.text('重試'));
      await tester.pumpAndSettle();

      expect(find.text('Naruto Shippuuden'), findsOneWidget);
      expect(find.text('CopyMG'), findsOneWidget);
      expect(
        find.byKey(const Key('global_search_partial_failure_banner')),
        findsNothing,
      );

      // Open toggle source drawer (same layout as Explore source sheet + AppSwitch)
      await tester.tap(find.byKey(const Key('global_search_source_button')));
      await tester.pumpAndSettle();

      expect(find.text('搜尋來源'), findsOneWidget);
      expect(find.byType(AppSwitch), findsNWidgets(2));
      // Tap CopyMG row inside the bottom sheet to toggle it off
      await tester.tap(find.text('CopyMG').last);
      await tester.pumpAndSettle();

      // Close sheet and confirm CopyMG item was filtered out immediately
      Navigator.of(tester.element(find.text('搜尋來源'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('Naruto Shippuuden'), findsNothing);
      expect(find.text('ComicWF'), findsOneWidget);
    });

    testWidgets(
        'supports editorial history card: fill, tap to search, swipe delete, collapse/expand, and clear all',
        (tester) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final searchedKeywords = <String>[];
      final repo = _FakeRepo()
        ..onSearch = (providerId, keyword, page) async {
          searchedKeywords.add(keyword);
          return Success(PaginatedResult(
            items: [
              ComicSearchResult(
                providerId: providerId,
                comicId: '${providerId}_1',
                title: keyword,
                coverUrl: '',
              ),
            ],
            page: page,
            hasNext: false,
          ));
        };

      final settingsBox = _MemStorage<dynamic>();
      await settingsBox.put(SearchHistoryRepository.storageKey, [
        '進擊的巨人',
        '骷髏',
        '海賊王',
        '死神',
        '火影忍者',
        '獵人',
        '鬼滅之刃',
      ]);

      await tester.pumpWidget(_buildTestApp(repo, settingsBox: settingsBox));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Shows collapsed 5 items + expand toggle
      expect(find.text('最近搜尋'), findsOneWidget);
      expect(find.text('進擊的巨人'), findsOneWidget);
      expect(find.text('獵人'), findsNothing);
      expect(find.text('顯示更多 (2)'), findsOneWidget);

      // Expand to see remaining items
      await tester.tap(find.byKey(const Key('search_history_toggle_expand')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('獵人'), findsOneWidget);
      expect(find.text('鬼滅之刃'), findsOneWidget);
      expect(find.text('收合'), findsOneWidget);

      // Tapping fill button populates input without triggering search
      await tester.tap(find.byKey(const ValueKey('history_fill_骷髏')));
      await tester.pump(const Duration(milliseconds: 300));
      final textField =
          tester.widget<TextField>(find.byKey(const Key('global_search_input')));
      expect(textField.controller?.text, '骷髏');
      expect(searchedKeywords, isEmpty);

      // Swipe left removes single history item
      await tester.drag(
        find.byKey(const ValueKey('dismiss_鬼滅之刃')),
        const Offset(-400, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('鬼滅之刃'), findsNothing);

      // Tapping history row triggers immediate search
      await tester.tap(find.text('海賊王'));
      await tester.pumpAndSettle();
      expect(searchedKeywords, contains('海賊王'));
      expect(find.text('GLOBAL SEARCH'), findsNothing);

      // Clear search returns to idle history view
      await tester.tap(find.byKey(const Key('global_search_clear_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('最近搜尋'), findsOneWidget);

      // Clear all history shows empty state card
      await tester.tap(find.byKey(const Key('search_history_clear_all')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('最近搜尋'), findsNothing);
      expect(find.text('輸入關鍵字開始搜尋'), findsOneWidget);
    });
  });
}
