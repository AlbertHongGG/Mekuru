import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/widgets/swipe_to_obliterate_button.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:mekuru/features/archive/presentation/pages/archive_page.dart';
import 'package:mekuru/features/archive/presentation/providers/archive_coordinator.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/logger/domain/services/app_logger_service.dart';

class _NoopLogger implements IAppLogger {
  @override
  void logSystemEvent(String eventType, Map<String, dynamic> data) {}
}

class _StubArchiveCoordinator extends ArchiveCoordinator {
  final List<ArchiveTask> initialTasks;
  final List<String> pausedIds = [];
  final List<String> resumedIds = [];
  final List<String> cancelledIds = [];
  bool clearedCompleted = false;

  _StubArchiveCoordinator(this.initialTasks);

  @override
  List<ArchiveTask> build() => initialTasks;

  @override
  Future<void> pauseTask(String taskId) async {
    pausedIds.add(taskId);
    state = [
      for (final t in state)
        if (t.taskId == taskId) t.copyWith(status: ArchiveTaskStatus.paused) else t,
    ];
  }

  @override
  Future<void> resumeTask(String taskId) async {
    resumedIds.add(taskId);
    state = [
      for (final t in state)
        if (t.taskId == taskId) t.copyWith(status: ArchiveTaskStatus.queued) else t,
    ];
  }

  @override
  Future<void> cancelTask(String taskId) async {
    cancelledIds.add(taskId);
    state = state.where((t) => t.taskId != taskId).toList(growable: false);
  }

  @override
  Future<void> clearCompletedTasks() async {
    clearedCompleted = true;
    state = state.where((t) => t.isOngoing).toList(growable: false);
  }
}

class _StubProvider implements IComicProvider {
  final String id;
  final String name;

  _StubProvider(this.id, this.name);

  @override
  ProviderDescriptor get descriptor => ProviderDescriptor(
        id: id,
        name: name,
        origin: ProviderOrigin.remote,
        defaultEnabledInGlobalSearch: true,
        supportsExplore: true,
      );

  @override
  String get providerId => id;

  @override
  List<String> get aliases => const [];

  @override
  String get providerName => name;

  @override
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken}) async =>
      Uint8List(0);

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
    String comicId,
    String chapterId,
  ) async =>
      const Success([]);

  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async =>
      const Success([]);

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async =>
      const Error(ProviderFailure('unused'));

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
    int page,
  ) async =>
      Success(PaginatedResult(items: const [], page: page, hasNext: false));

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) async =>
      Success(PaginatedResult(items: const [], page: page, hasNext: false));
}

void main() {
  ProviderRegistry buildRegistry() =>
      ProviderRegistry()..register(_StubProvider('copymg', '拷貝漫畫'));

  testWidgets('renders empty state card when there are no archive tasks',
      (tester) async {
    final coordinator = _StubArchiveCoordinator(const []);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          archiveCoordinatorProvider.overrideWith(() => coordinator),
          providerRegistryProvider.overrideWithValue(buildRegistry()),
          appLoggerProvider.overrideWithValue(_NoopLogger()),
        ],
        child: const MaterialApp(home: ArchivePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('封存'), findsOneWidget);
    expect(find.text('目前沒有封存任務'), findsOneWidget);
  });

  testWidgets(
      'groups ongoing and completed tasks, shows chapter/page progress, supports pause and clear',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final coordinator = _StubArchiveCoordinator([
      const ArchiveTask(
        providerId: 'copymg',
        comicId: 'c1',
        comicTitle: '這是一個非常非常非常長的漫畫標題用來測試單行截斷不會爆版',
        status: ArchiveTaskStatus.downloading,
        chapters: {
          'ch1': ChapterTask(
            chapterId: 'ch1',
            title: '第 1 話',
            status: ArchiveTaskStatus.completed,
            totalPages: 12,
            downloadedPages: 12,
          ),
          'ch2': ChapterTask(
            chapterId: 'ch2',
            title: '第 2 話 怪物誕生',
            status: ArchiveTaskStatus.downloading,
            totalPages: 18,
            downloadedPages: 4,
          ),
        },
      ),
      const ArchiveTask(
        providerId: 'copymg',
        comicId: 'c2',
        comicTitle: '已完成作品',
        status: ArchiveTaskStatus.completed,
        chapters: {
          'ch1': ChapterTask(
            chapterId: 'ch1',
            title: '第 1 話',
            status: ArchiveTaskStatus.completed,
            totalPages: 10,
            downloadedPages: 10,
          ),
        },
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          archiveCoordinatorProvider.overrideWith(() => coordinator),
          providerRegistryProvider.overrideWithValue(buildRegistry()),
          appLoggerProvider.overrideWithValue(_NoopLogger()),
        ],
        child: const MaterialApp(home: ArchivePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('進行中'), findsOneWidget);
    expect(find.text('1 項'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.byTooltip('清除已完成紀錄'), findsOneWidget);
    expect(find.text('清除'), findsNothing);

    // Chapter & page counts are both displayed cleanly
    expect(find.text('1 / 2 章'), findsOneWidget);
    expect(find.text('第 2 話 怪物誕生'), findsOneWidget);
    expect(find.text('4 / 18 頁'), findsOneWidget);

    // Action buttons on ongoing row sit tightly next to each other
    final pauseCenter = tester.getCenter(find.byTooltip('暫停'));
    final moreCenter = tester.getCenter(find.byTooltip('更多操作').first);
    expect((moreCenter.dx - pauseCenter.dx).abs(), lessThan(36));

    // Completed task shows compact summary with localized provider name
    expect(find.text('已完成作品'), findsOneWidget);
    expect(find.text('拷貝漫畫 · 已封存 1 章'), findsOneWidget);

    // Pause ongoing task
    await tester.tap(find.byTooltip('暫停'));
    await tester.pumpAndSettle();
    expect(coordinator.pausedIds, ['copymg_c1']);
    expect(find.byTooltip('繼續'), findsOneWidget);

    // Open action sheet and remove task record only
    await tester.tap(find.byTooltip('更多操作').first);
    await tester.pumpAndSettle();
    expect(find.text('僅移除任務紀錄'), findsOneWidget);
    expect(find.text('徹底刪除本地漫畫'), findsOneWidget);
    await tester.tap(find.text('僅移除任務紀錄'));
    await tester.pumpAndSettle();
    expect(coordinator.cancelledIds, ['copymg_c1']);

    // Tap trash icon -> opens swipe-to-confirm sheet without clearing immediately
    await tester.tap(find.byTooltip('清除已完成紀錄'));
    await tester.pumpAndSettle();
    expect(find.text('清除已完成任務紀錄'), findsOneWidget);
    expect(find.text('滑動以清除'), findsOneWidget);
    expect(coordinator.clearedCompleted, isFalse);

    // Swipe right on slider thumb to confirm clearing
    final slider = find.byType(SwipeToObliterateButton);
    final sliderSize = tester.getSize(slider);
    final thumbCenter =
        tester.getCenter(find.byIcon(Icons.arrow_forward_ios_rounded));
    final gesture = await tester.startGesture(thumbCenter);
    await tester.pump();
    for (int i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(sliderSize.width / 8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(coordinator.clearedCompleted, isTrue);
    expect(find.text('目前沒有封存任務'), findsOneWidget);

    // Flush auto-dismiss timers created by NotificationController
    await tester.pump(const Duration(seconds: 5));
  });
}
