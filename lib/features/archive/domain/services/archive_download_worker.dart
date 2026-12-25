import 'package:dio/dio.dart';
import 'package:mekuru/core/data/local/models/local_chapter_entity.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';

typedef ArchiveTaskUpdateCallback = void Function(
  ArchiveTask updatedTask, {
  bool persist,
});

/// 純領域下載執行器：負責單本漫畫的 metadata、封面圖、章節圖片抓取與本地落盤。
///
/// 不持有任何 UI 或 Riverpod 狀態，所有中斷控制皆透過 [CancelToken] 與 [shouldContinue] 進行。
class ArchiveDownloadWorker {
  static const int _pageBatchSize = 5;

  final ProviderRegistry _providerRegistry;
  final ILocalArchiveRepository _archiveRepo;
  final IArchiveMediaStorage _mediaStorage;

  ArchiveDownloadWorker({
    required ProviderRegistry providerRegistry,
    required ILocalArchiveRepository archiveRepository,
    required IArchiveMediaStorage mediaStorage,
  })  : _providerRegistry = providerRegistry,
        _archiveRepo = archiveRepository,
        _mediaStorage = mediaStorage;

  Future<ArchiveTask> executeTask({
    required ArchiveTask initialTask,
    required CancelToken cancelToken,
    required bool Function() shouldContinue,
    required ArchiveTaskUpdateCallback onTaskUpdate,
  }) async {
    var task = initialTask;
    final archiveId = LocalComicEntity.buildArchiveId(
      task.providerId,
      task.comicId,
    );
    final provider = _providerRegistry.getProvider(task.providerId);

    var localComic = await _archiveRepo.getComic(archiveId);

    // 1. 首次封存：取得詳情、章節清單與下載本地封面
    if (task.chapters.isEmpty) {
      if (!shouldContinue() || cancelToken.isCancelled) return task;

      final detailResult = await provider.getComicDetail(task.comicId);
      if (detailResult.isFailure) {
        throw Exception('無法取得漫畫詳情');
      }
      final comicDetail = detailResult.getOrThrow();

      final chaptersResult = await provider.getChapterList(task.comicId);
      if (chaptersResult.isFailure) {
        throw Exception('無法取得章節清單');
      }
      final chapters = chaptersResult.getOrThrow();

      if (!shouldContinue() || cancelToken.isCancelled) return task;

      final coverPath = await _downloadCoverIfPossible(
        provider: provider,
        archiveId: archiveId,
        coverUrl: comicDetail.coverUrl,
        cancelToken: cancelToken,
      );

      final chapterTasks = <String, ChapterTask>{};
      final localChapters = <LocalChapterEntity>[];
      for (int i = 0; i < chapters.length; i++) {
        final ch = chapters[i];
        chapterTasks[ch.id] = ChapterTask(
          chapterId: ch.id,
          title: ch.title,
          status: ArchiveTaskStatus.queued,
        );
        localChapters.add(
          LocalChapterEntity(
            chapterId: ch.id,
            title: ch.title,
            order: i + 1,
          ),
        );
      }

      localComic = LocalComicEntity(
        archiveId: archiveId,
        originProviderId: task.providerId,
        originComicId: task.comicId,
        title: comicDetail.title,
        coverPath: coverPath,
        tags: comicDetail.tags,
        author: comicDetail.author,
        description: comicDetail.description,
        chapters: localChapters,
        archivedAt: DateTime.now(),
      );
      await _archiveRepo.saveComic(localComic);

      task = task.copyWith(
        chapters: chapterTasks,
        comicTitle: comicDetail.title,
        coverUrl: comicDetail.coverUrl,
        updatedAt: DateTime.now(),
      );
      onTaskUpdate(task, persist: true);
    } else if (localComic != null &&
        localComic.coverPath.isEmpty &&
        task.coverUrl.isNotEmpty) {
      // 補抓遺漏的本地封面
      final coverPath = await _downloadCoverIfPossible(
        provider: provider,
        archiveId: archiveId,
        coverUrl: task.coverUrl,
        cancelToken: cancelToken,
      );
      if (coverPath.isNotEmpty) {
        localComic = localComic.copyWith(coverPath: coverPath);
        await _archiveRepo.saveComic(localComic);
      }
    }

    // 2. 逐章下載頁面圖片
    for (final chId in task.chapters.keys) {
      if (!shouldContinue() || cancelToken.isCancelled) return task;

      final chTask = task.chapters[chId]!;
      if (chTask.status == ArchiveTaskStatus.completed) continue;

      task = _withUpdatedChapter(
        task,
        chTask.copyWith(
          status: ArchiveTaskStatus.downloading,
          errorMessage: null,
        ),
      );
      onTaskUpdate(task, persist: true);

      try {
        final pagesResult = await provider.getChapterImages(task.comicId, chId);
        if (pagesResult.isFailure) {
          throw Exception('無法取得章節圖片清單');
        }
        final pages = pagesResult.getOrThrow();

        if (!shouldContinue() || cancelToken.isCancelled) return task;

        // 依磁碟實際檔案數量作為斷點續傳起點，避免記憶體狀態與實體檔案漂移
        final existingPages =
            await _mediaStorage.listChapterPages(archiveId, chId);
        int downloaded = existingPages.length;
        if (downloaded > pages.length) {
          await _mediaStorage.deleteChapterMedia(archiveId, chId);
          downloaded = 0;
        }

        task = _withUpdatedChapter(
          task,
          task.chapters[chId]!.copyWith(
            totalPages: pages.length,
            downloadedPages: downloaded,
          ),
        );
        onTaskUpdate(task, persist: true);

        for (int i = downloaded; i < pages.length; i += _pageBatchSize) {
          if (!shouldContinue() || cancelToken.isCancelled) return task;

          final end = (i + _pageBatchSize < pages.length)
              ? i + _pageBatchSize
              : pages.length;
          final batch = pages.sublist(i, end);

          await Future.wait(
            batch.asMap().entries.map((entry) async {
              final pageIndex = i + entry.key;
              final page = entry.value;
              final bytes = await provider.fetchImageBytes(
                page.imageUrl,
                cancelToken: cancelToken,
              );
              await _mediaStorage.savePage(archiveId, chId, pageIndex, bytes);
            }),
          );

          if (!shouldContinue() || cancelToken.isCancelled) return task;

          downloaded += batch.length;
          task = _withUpdatedChapter(
            task,
            task.chapters[chId]!.copyWith(downloadedPages: downloaded),
          );
          onTaskUpdate(task, persist: false);
        }

        final completedAt = DateTime.now();
        task = _withUpdatedChapter(
          task,
          task.chapters[chId]!.copyWith(
            status: ArchiveTaskStatus.completed,
            downloadedPages: pages.length,
            archivedAt: completedAt,
          ),
        );
        onTaskUpdate(task, persist: true);

        if (localComic != null) {
          localComic = _markLocalChapterArchived(
            localComic,
            chapterId: chId,
            chapterTitle: task.chapters[chId]!.title,
            pageCount: pages.length,
            completedAt: completedAt,
          );
          await _archiveRepo.saveComic(localComic);
        }
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel || cancelToken.isCancelled) {
          return task;
        }
        task = _withUpdatedChapter(
          task,
          task.chapters[chId]!.copyWith(
            status: ArchiveTaskStatus.error,
            errorMessage: e.toString(),
          ),
        );
        onTaskUpdate(task, persist: true);
        rethrow;
      } catch (e) {
        if (cancelToken.isCancelled || !shouldContinue()) {
          return task;
        }
        task = _withUpdatedChapter(
          task,
          task.chapters[chId]!.copyWith(
            status: ArchiveTaskStatus.error,
            errorMessage: e.toString(),
          ),
        );
        onTaskUpdate(task, persist: true);
        rethrow;
      }
    }

    if (!shouldContinue() || cancelToken.isCancelled) return task;

    final completedAt = DateTime.now();
    task = task.copyWith(
      status: ArchiveTaskStatus.completed,
      updatedAt: completedAt,
      errorMessage: null,
    );
    onTaskUpdate(task, persist: true);

    if (localComic != null) {
      await _archiveRepo.saveComic(
        localComic.copyWith(archivedAt: completedAt),
      );
    }

    return task;
  }

  Future<String> _downloadCoverIfPossible({
    required IComicProvider provider,
    required String archiveId,
    required String coverUrl,
    required CancelToken cancelToken,
  }) async {
    if (coverUrl.isEmpty) return '';
    try {
      final bytes = await provider.fetchImageBytes(
        coverUrl,
        cancelToken: cancelToken,
      );
      if (bytes.isEmpty) return '';
      return await _mediaStorage.saveCover(archiveId, bytes);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || cancelToken.isCancelled) {
        rethrow;
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  ArchiveTask _withUpdatedChapter(ArchiveTask task, ChapterTask chapterTask) {
    final nextChapters = Map<String, ChapterTask>.from(task.chapters);
    nextChapters[chapterTask.chapterId] = chapterTask;
    return task.copyWith(
      chapters: nextChapters,
      updatedAt: DateTime.now(),
    );
  }

  LocalComicEntity _markLocalChapterArchived(
    LocalComicEntity comic, {
    required String chapterId,
    required String chapterTitle,
    required int pageCount,
    required DateTime completedAt,
  }) {
    final chapters = List<LocalChapterEntity>.from(comic.chapters);
    final idx = chapters.indexWhere((c) => c.chapterId == chapterId);
    if (idx != -1) {
      chapters[idx] = chapters[idx].copyWith(
        pageCount: pageCount,
        archivedAt: completedAt,
      );
    } else {
      chapters.add(
        LocalChapterEntity(
          chapterId: chapterId,
          title: chapterTitle,
          order: chapters.length + 1,
          pageCount: pageCount,
          archivedAt: completedAt,
        ),
      );
    }
    return comic.copyWith(
      chapters: chapters,
      archivedAt: completedAt,
    );
  }
}
