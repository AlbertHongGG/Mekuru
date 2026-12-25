import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/local_chapter_entity.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/archive/domain/services/archive_download_worker.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';

/// 封存任務與本地漫畫生命週期的單一協調器。
///
/// 職責：
/// 1. 維護下載佇列狀態與持久化（[IArchiveTaskStorage]）。
/// 2. 透過 [ArchiveDownloadWorker] 循序執行任務，支援即時取消且暫停單一任務不會阻塞後續佇列。
/// 3. 統一協調「刪除本地封存漫畫」順序：取消進行中任務 → 清除實體圖檔 → 刪除 DB 紀錄（零循環依賴）。
class ArchiveCoordinator extends Notifier<List<ArchiveTask>> {
  late IArchiveTaskStorage _taskStorage;
  late IArchiveMediaStorage _mediaStorage;
  late ILocalArchiveRepository _archiveRepo;
  late ProviderRegistry _providerRegistry;
  late ArchiveDownloadWorker _worker;

  final Map<String, CancelToken> _activeCancelTokens = {};
  late Future<void> _initFuture;
  bool _isProcessing = false;
  bool _isDisposed = false;

  @override
  List<ArchiveTask> build() {
    _isDisposed = false;
    _taskStorage = ref.watch(archiveTaskStorageProvider);
    _mediaStorage = ref.watch(archiveMediaStorageProvider);
    _archiveRepo = ref.watch(localArchiveRepositoryProvider);
    _providerRegistry = ref.watch(providerRegistryProvider);
    _worker = ArchiveDownloadWorker(
      providerRegistry: _providerRegistry,
      archiveRepository: _archiveRepo,
      mediaStorage: _mediaStorage,
    );

    ref.onDispose(() {
      _isDisposed = true;
      for (final token in _activeCancelTokens.values) {
        if (!token.isCancelled) {
          token.cancel('ArchiveCoordinator disposed');
        }
      }
      _activeCancelTokens.clear();
    });

    _initFuture = Future.microtask(_init);
    return const [];
  }

  Future<void> _init() async {
    final storedTasks = await _taskStorage.getAllTasks();
    if (_isDisposed) return;

    bool hasQueued = false;
    final restored = <ArchiveTask>[];
    for (final rawTask in storedTasks) {
      var task = rawTask;
      if (task.status == ArchiveTaskStatus.downloading ||
          task.status == ArchiveTaskStatus.queued) {
        hasQueued = true;
        if (task.status == ArchiveTaskStatus.downloading) {
          task = task.copyWith(status: ArchiveTaskStatus.queued);
          await _taskStorage.saveTask(task);
        }
      }
      restored.add(task);
    }

    if (_isDisposed) return;
    final merged = <String, ArchiveTask>{
      for (final t in restored) t.taskId: t,
      for (final t in state) t.taskId: t,
    };
    state = merged.values.toList(growable: false);
    if (hasQueued || state.any((t) => t.status == ArchiveTaskStatus.queued)) {
      unawaited(_processQueue());
    }
  }

  Future<void> enqueueDownload(
    String originProviderId,
    String originComicId,
  ) async {
    await _initFuture;
    if (_isDisposed) return;
    final taskId =
        LocalComicEntity.buildArchiveId(originProviderId, originComicId);
    final existingIdx = state.indexWhere((t) => t.taskId == taskId);
    if (existingIdx != -1) {
      final existing = state[existingIdx];
      if (existing.status == ArchiveTaskStatus.paused ||
          existing.status == ArchiveTaskStatus.error) {
        await resumeTask(taskId);
      }
      return;
    }

    final provider = _providerRegistry.getProvider(originProviderId);
    final detailResult = await provider.getComicDetail(originComicId);

    String comicTitle = originComicId;
    String coverUrl = '';
    if (detailResult.isSuccess) {
      final detail = detailResult.getOrThrow();
      comicTitle = detail.title;
      coverUrl = detail.coverUrl;
    }

    final now = DateTime.now();
    final task = ArchiveTask(
      providerId: originProviderId,
      comicId: originComicId,
      comicTitle: comicTitle,
      coverUrl: coverUrl,
      status: ArchiveTaskStatus.queued,
      createdAt: now,
      updatedAt: now,
    );

    state = [...state, task];
    await _taskStorage.saveTask(task);
    unawaited(_processQueue());
  }

  /// 檢查已封存漫畫於原始來源是否有新章節，若有則追加至封存佇列並回傳新增章節數。
  Future<int> enqueueUpdate(String archiveId) async {
    await _initFuture;
    if (_isDisposed) return 0;
    final localComic = await _archiveRepo.getComic(archiveId);
    if (localComic == null) {
      throw Exception('找不到本地封存漫畫');
    }

    final provider = _providerRegistry.getProvider(localComic.originProviderId);
    final detailResult = await provider.getComicDetail(localComic.originComicId);
    if (detailResult.isFailure) {
      throw Exception('無法取得漫畫詳情');
    }
    final comicDetail = detailResult.getOrThrow();

    final chaptersResult =
        await provider.getChapterList(localComic.originComicId);
    if (chaptersResult.isFailure) {
      throw Exception('無法取得遠端章節清單');
    }
    final remoteChapters = chaptersResult.getOrThrow();

    final existingChapterIds =
        localComic.chapters.map((c) => c.chapterId).toSet();
    final newRemoteChapters = remoteChapters
        .where((c) => !existingChapterIds.contains(c.id))
        .toList(growable: false);

    if (newRemoteChapters.isEmpty) {
      return 0;
    }

    final updatedLocalChapters = List<LocalChapterEntity>.from(
      localComic.chapters,
    );
    var nextOrder = updatedLocalChapters.isEmpty
        ? 1
        : updatedLocalChapters
                .map((c) => c.order)
                .reduce((a, b) => a > b ? a : b) +
            1;

    final chapterTasks = <String, ChapterTask>{};
    for (final ch in newRemoteChapters) {
      updatedLocalChapters.add(
        LocalChapterEntity(
          chapterId: ch.id,
          title: ch.title,
          order: nextOrder++,
        ),
      );
      chapterTasks[ch.id] = ChapterTask(
        chapterId: ch.id,
        title: ch.title,
        status: ArchiveTaskStatus.queued,
      );
    }

    await _archiveRepo.saveComic(
      localComic.copyWith(
        title: comicDetail.title,
        tags: comicDetail.tags,
        author: comicDetail.author,
        description: comicDetail.description,
        chapters: updatedLocalChapters,
      ),
    );

    final taskId = archiveId;
    final existingIdx = state.indexWhere((t) => t.taskId == taskId);
    if (existingIdx != -1) {
      final existing = state[existingIdx];
      final mergedChapters = Map<String, ChapterTask>.from(existing.chapters)
        ..addAll(chapterTasks);
      final updatedTask = existing.copyWith(
        comicTitle: comicDetail.title,
        coverUrl: comicDetail.coverUrl,
        chapters: mergedChapters,
        status: ArchiveTaskStatus.queued,
        errorMessage: null,
        updatedAt: DateTime.now(),
      );
      _replaceTask(updatedTask, persist: true);
    } else {
      final now = DateTime.now();
      final task = ArchiveTask(
        providerId: localComic.originProviderId,
        comicId: localComic.originComicId,
        comicTitle: comicDetail.title,
        coverUrl: comicDetail.coverUrl,
        chapters: chapterTasks,
        status: ArchiveTaskStatus.queued,
        createdAt: now,
        updatedAt: now,
      );
      state = [...state, task];
      await _taskStorage.saveTask(task);
    }

    unawaited(_processQueue());
    return newRemoteChapters.length;
  }

  Future<void> pauseTask(String taskId) async {
    await _initFuture;
    if (_isDisposed) return;
    final idx = state.indexWhere((t) => t.taskId == taskId);
    if (idx == -1) return;

    final updated = state[idx].copyWith(
      status: ArchiveTaskStatus.paused,
      updatedAt: DateTime.now(),
    );
    _replaceTask(updated, persist: true);
    _cancelActiveToken(taskId, 'Task paused by user');
  }

  Future<void> resumeTask(String taskId) async {
    await _initFuture;
    if (_isDisposed) return;
    final idx = state.indexWhere((t) => t.taskId == taskId);
    if (idx == -1) return;

    final updated = state[idx].copyWith(
      status: ArchiveTaskStatus.queued,
      errorMessage: null,
      updatedAt: DateTime.now(),
    );
    _replaceTask(updated, persist: true);
    unawaited(_processQueue());
  }

  /// 僅取消佇列中的下載任務與紀錄，不刪除已落盤的漫畫檔案。
  Future<void> cancelTask(String taskId) async {
    await _initFuture;
    if (_isDisposed) return;
    _cancelActiveToken(taskId, 'Task cancelled');
    final exists = state.any((t) => t.taskId == taskId);
    if (exists) {
      state = state.where((t) => t.taskId != taskId).toList(growable: false);
    }
    await _taskStorage.deleteTask(taskId);
  }

  /// 清除所有已完成的封存任務紀錄（保留本地漫畫檔案）。
  Future<void> clearCompletedTasks() async {
    await _initFuture;
    if (_isDisposed) return;
    final completed = state
        .where((t) => t.status == ArchiveTaskStatus.completed)
        .toList(growable: false);
    if (completed.isEmpty) return;

    state = state
        .where((t) => t.status != ArchiveTaskStatus.completed)
        .toList(growable: false);
    for (final task in completed) {
      await _taskStorage.deleteTask(task.taskId);
    }
  }

  /// 徹底刪除本地封存漫畫：先中止並移除任務 → 清除實體圖檔 → 刪除 DB 紀錄。
  Future<void> deleteArchivedComic(String archiveId) async {
    await cancelTask(archiveId);
    await _mediaStorage.deleteComicMedia(archiveId);
    await _archiveRepo.deleteComicRecord(archiveId);
  }

  void _cancelActiveToken(String taskId, String reason) {
    final token = _activeCancelTokens.remove(taskId);
    if (token != null && !token.isCancelled) {
      token.cancel(reason);
    }
  }

  void _replaceTask(ArchiveTask task, {bool persist = false}) {
    if (_isDisposed) return;
    final idx = state.indexWhere((t) => t.taskId == task.taskId);
    if (idx == -1) return;

    final next = List<ArchiveTask>.from(state);
    next[idx] = task;
    state = next;
    if (persist) {
      unawaited(_taskStorage.saveTask(task));
    }
  }

  bool _isTaskStillDownloading(String taskId) {
    if (_isDisposed) return false;
    final current = state.where((t) => t.taskId == taskId).firstOrNull;
    return current != null && current.status == ArchiveTaskStatus.downloading;
  }

  Future<void> _processQueue() async {
    if (_isProcessing || _isDisposed) return;
    _isProcessing = true;

    try {
      while (!_isDisposed) {
        final nextTask = state
            .where((t) => t.status == ArchiveTaskStatus.queued)
            .firstOrNull;
        if (nextTask == null) break;

        final taskId = nextTask.taskId;
        final downloadingTask = nextTask.copyWith(
          status: ArchiveTaskStatus.downloading,
          errorMessage: null,
          updatedAt: DateTime.now(),
        );
        _replaceTask(downloadingTask, persist: true);

        final cancelToken = CancelToken();
        _activeCancelTokens[taskId] = cancelToken;

        try {
          await _worker.executeTask(
            initialTask: downloadingTask,
            cancelToken: cancelToken,
            shouldContinue: () => _isTaskStillDownloading(taskId),
            onTaskUpdate: (updated, {bool persist = false}) {
              if (_isTaskStillDownloading(taskId) ||
                  updated.status == ArchiveTaskStatus.completed ||
                  updated.status == ArchiveTaskStatus.error) {
                _replaceTask(updated, persist: persist);
              }
            },
          );
        } catch (e) {
          if (_isTaskStillDownloading(taskId) && !cancelToken.isCancelled) {
            final current = state.where((t) => t.taskId == taskId).firstOrNull;
            if (current != null) {
              _replaceTask(
                current.copyWith(
                  status: ArchiveTaskStatus.error,
                  errorMessage: e.toString(),
                  updatedAt: DateTime.now(),
                ),
                persist: true,
              );
            }
          }
        } finally {
          if (identical(_activeCancelTokens[taskId], cancelToken)) {
            _activeCancelTokens.remove(taskId);
          }
        }
      }
    } finally {
      _isProcessing = false;
    }
  }
}

final archiveCoordinatorProvider =
    NotifierProvider<ArchiveCoordinator, List<ArchiveTask>>(
  ArchiveCoordinator.new,
);

/// 監聽指定 [archiveId] 是否已存在於本地封存庫（反應式更新）。
final isComicArchivedProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, archiveId) async* {
  final repo = ref.watch(localArchiveRepositoryProvider);
  yield await repo.hasComic(archiveId);
  await for (final event in repo.watchChanges()) {
    if (event.archiveId == archiveId) {
      yield await repo.hasComic(archiveId);
    }
  }
});
