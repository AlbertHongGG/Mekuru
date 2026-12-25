import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/local_chapter_entity.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:mekuru/features/archive/domain/services/archive_package_service.dart';
import 'package:mekuru/features/archive/presentation/providers/archive_coordinator.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:path/path.dart' as p;

Uint8List _fakePngBytes([int fill = 1]) {
  final bytes = Uint8List(128)..fillRange(0, 128, fill);
  bytes[0] = 0x89;
  bytes[1] = 0x50;
  bytes[2] = 0x4E;
  bytes[3] = 0x47;
  return bytes;
}

Uint8List _fakeWebpBytes([int fill = 2]) {
  final bytes = Uint8List(128)..fillRange(0, 128, fill);
  bytes[0] = 0x52; // R
  bytes[1] = 0x49; // I
  bytes[2] = 0x46; // F
  bytes[3] = 0x46; // F
  bytes[8] = 0x57; // W
  bytes[9] = 0x45; // E
  bytes[10] = 0x42; // B
  bytes[11] = 0x50; // P
  return bytes;
}

Uint8List _fakeGifBytes([int fill = 3]) {
  final bytes = Uint8List(128)..fillRange(0, 128, fill);
  bytes[0] = 0x47; // G
  bytes[1] = 0x49; // I
  bytes[2] = 0x46; // F
  bytes[3] = 0x38; // 8
  return bytes;
}

class _InMemoryLocalArchiveStorage implements ILocalArchiveStorage {
  final Map<String, LocalComicEntity> _store = {};

  @override
  Future<void> saveComic(LocalComicEntity comic) async {
    _store[comic.archiveId] = comic;
  }

  @override
  Future<List<LocalComicEntity>> getAllComics() async =>
      _store.values.toList(growable: false);

  @override
  Future<LocalComicEntity?> getComic(String archiveId) async =>
      _store[archiveId];

  @override
  Future<bool> hasComic(String archiveId) async =>
      _store.containsKey(archiveId);

  @override
  Future<void> deleteComic(String archiveId) async {
    _store.remove(archiveId);
  }
}

class _InMemoryArchiveTaskStorage implements IArchiveTaskStorage {
  final Map<String, ArchiveTask> _store = {};

  @override
  Future<void> saveTask(ArchiveTask task) async {
    _store[task.taskId] = task;
  }

  @override
  Future<List<ArchiveTask>> getAllTasks() async =>
      _store.values.toList(growable: false);

  @override
  Future<void> deleteTask(String taskId) async {
    _store.remove(taskId);
  }
}

class _SpyCacheManager implements IComicCacheManager {
  int putCount = 0;
  int getCount = 0;

  @override
  Future<File?> getCachedFile(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async =>
      null;

  @override
  Future<Uint8List?> getCachedBytes(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async {
    getCount++;
    return null;
  }

  @override
  Future<bool> isCached(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async =>
      false;

  @override
  Future<File> putBytes(
    String providerId,
    String url,
    Uint8List bytes, {
    CacheCategory category = CacheCategory.page,
  }) async {
    putCount++;
    return File('spy_cache_file');
  }

  @override
  Future<void> remove(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async {}

  @override
  Future<void> clearAll() async {}

  @override
  String getCacheKey(String providerId, String url) => '$providerId:$url';
}

class _FakeRemoteProvider implements IComicProvider {
  final String id;
  final Map<String, ComicDetail> details;
  final Map<String, List<Chapter>> chapters;
  final Map<String, List<ComicPage>> pages;
  final Future<Uint8List> Function(String url, CancelToken? token)? onFetch;

  _FakeRemoteProvider({
    required this.id,
    required this.details,
    required this.chapters,
    required this.pages,
    this.onFetch,
  });

  @override
  ProviderDescriptor get descriptor => ProviderDescriptor(
        id: id,
        name: id.toUpperCase(),
        origin: ProviderOrigin.remote,
        defaultEnabledInGlobalSearch: true,
        supportsExplore: true,
      );

  @override
  String get providerId => descriptor.id;

  @override
  List<String> get aliases => const [];

  @override
  String get providerName => descriptor.name;

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async {
    final detail = details[comicId];
    if (detail == null) return const Error(ProviderFailure('not found'));
    return Success(detail);
  }

  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async {
    return Success(chapters[comicId] ?? const []);
  }

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
    String comicId,
    String chapterId,
  ) async {
    return Success(pages['$comicId:$chapterId'] ?? const []);
  }

  @override
  Future<Uint8List> fetchImageBytes(
    String url, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw DioException(
        requestOptions: RequestOptions(path: url),
        type: DioExceptionType.cancel,
      );
    }
    if (onFetch != null) {
      return onFetch!(url, cancelToken);
    }
    return _fakePngBytes();
  }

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
  late Directory tempRoot;
  late FileSystemArchiveMediaStorage mediaStorage;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('mekuru_archive_test_');
    mediaStorage = FileSystemArchiveMediaStorage(
      baseDirResolver: () async => Directory(p.join(tempRoot.path, 'archives')),
    );
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('FileSystemArchiveMediaStorage', () {
    test('detects image extensions from magic bytes', () {
      expect(
        FileSystemArchiveMediaStorage.detectImageExtension(_fakePngBytes()),
        'png',
      );
      expect(
        FileSystemArchiveMediaStorage.detectImageExtension(_fakeWebpBytes()),
        'webp',
      );
      expect(
        FileSystemArchiveMediaStorage.detectImageExtension(_fakeGifBytes()),
        'gif',
      );
      expect(
        FileSystemArchiveMediaStorage.detectImageExtension(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        ),
        'jpg',
      );
    });

    test('saves cover, replaces old cover extension, and blocks unsafe paths',
        () async {
      final path1 = await mediaStorage.saveCover('copymg_1', _fakePngBytes(7));
      expect(path1, 'copymg_1/cover.png');
      expect(await mediaStorage.readImage(path1), _fakePngBytes(7));

      final path2 = await mediaStorage.saveCover('copymg_1', _fakeWebpBytes(9));
      expect(path2, 'copymg_1/cover.webp');
      expect(await mediaStorage.readImage(path1), isNull);
      expect(await mediaStorage.readImage(path2), _fakeWebpBytes(9));

      // Blocks HTTP URLs and path traversal
      expect(await mediaStorage.readImage('https://example.com/a.jpg'), isNull);
      expect(await mediaStorage.readImage('../escape.png'), isNull);
    });

    test('lists chapter pages in numeric order asynchronously', () async {
      for (final idx in [10, 2, 0, 1]) {
        await mediaStorage.savePage('copymg_1', 'ch1', idx, _fakePngBytes(idx));
      }

      final pages = await mediaStorage.listChapterPages('copymg_1', 'ch1');
      expect(pages, [
        'copymg_1/chapters/ch1/000.png',
        'copymg_1/chapters/ch1/001.png',
        'copymg_1/chapters/ch1/002.png',
        'copymg_1/chapters/ch1/010.png',
      ]);
    });
  });

  group('LocalProvider & ComicImagePipeline', () {
    test('isolates cross-provider comicIds via archiveId and filters unarchived chapters',
        () async {
      final repo = LocalArchiveRepository(_InMemoryLocalArchiveStorage());
      addTearDown(repo.dispose);

      final coverA = await mediaStorage.saveCover('copymg_100', _fakePngBytes(11));
      final coverB = await mediaStorage.saveCover('manwa_100', _fakeWebpBytes(22));
      await mediaStorage.savePage('copymg_100', 'ch1', 0, _fakePngBytes(33));

      await repo.saveComic(
        LocalComicEntity(
          archiveId: 'copymg_100',
          originProviderId: 'copymg',
          originComicId: '100',
          title: 'CopyMG Comic',
          coverPath: coverA,
          chapters: [
            LocalChapterEntity(
              chapterId: 'ch2',
              title: 'Ch 2 (Unarchived)',
              order: 2,
            ),
            LocalChapterEntity(
              chapterId: 'ch1',
              title: 'Ch 1',
              order: 1,
              pageCount: 1,
              archivedAt: DateTime(2026, 1, 1),
            ),
          ],
          archivedAt: DateTime(2026, 1, 1),
        ),
      );

      await repo.saveComic(
        LocalComicEntity(
          archiveId: 'manwa_100',
          originProviderId: 'manwa',
          originComicId: '100',
          title: 'Manwa Comic',
          coverPath: coverB,
          archivedAt: DateTime(2026, 1, 2),
        ),
      );

      final localProvider = LocalProvider(repo, mediaStorage);

      final detailA = (await localProvider.getComicDetail('copymg_100')).getOrThrow();
      final detailB = (await localProvider.getComicDetail('manwa_100')).getOrThrow();
      expect(detailA.title, 'CopyMG Comic');
      expect(detailA.coverUrl, coverA);
      expect(detailB.title, 'Manwa Comic');
      expect(detailB.coverUrl, coverB);

      final chapters = (await localProvider.getChapterList('copymg_100')).getOrThrow();
      expect(chapters.map((c) => c.id), ['ch1']);

      final pages = (await localProvider.getChapterImages('copymg_100', 'ch1')).getOrThrow();
      expect(pages.length, 1);

      // Verify ComicImagePipeline bypasses disk cache for local origin
      final spyCache = _SpyCacheManager();
      final pipeline = ComicImagePipeline(cacheManager: spyCache);
      final coverBytes = await pipeline.getImageBytes(
        provider: localProvider,
        url: detailA.coverUrl,
        category: CacheCategory.cover,
      );
      expect(coverBytes, _fakePngBytes(11));
      expect(spyCache.getCount, 0);
      expect(spyCache.putCount, 0);
    });
  });

  group('ArchiveCoordinator & ArchiveDownloadWorker', () {
    test('downloads cover to disk and pausing first task does not block second task',
        () async {
      final archiveStorage = _InMemoryLocalArchiveStorage();
      final taskStorage = _InMemoryArchiveTaskStorage();
      final archiveRepo = LocalArchiveRepository(archiveStorage);
      addTearDown(archiveRepo.dispose);

      final firstPageStarted = Completer<void>();
      final blockFirstTask = Completer<void>();

      final remote = _FakeRemoteProvider(
        id: 'copymg',
        details: {
          'c1': const ComicDetail(
            providerId: 'copymg',
            comicId: 'c1',
            title: 'Comic One',
            coverUrl: 'https://img.test/c1_cover.png',
            description: 'desc 1',
          ),
          'c2': const ComicDetail(
            providerId: 'copymg',
            comicId: 'c2',
            title: 'Comic Two',
            coverUrl: 'https://img.test/c2_cover.webp',
            description: 'desc 2',
          ),
        },
        chapters: {
          'c1': const [Chapter(id: 'ch1', title: 'Ch 1', order: 1)],
          'c2': const [Chapter(id: 'ch1', title: 'Ch 1', order: 1)],
        },
        pages: {
          'c1:ch1': const [ComicPage(index: 0, imageUrl: 'https://img.test/c1_p0')],
          'c2:ch1': const [ComicPage(index: 0, imageUrl: 'https://img.test/c2_p0')],
        },
        onFetch: (url, cancelToken) async {
          if (url == 'https://img.test/c1_p0') {
            if (!firstPageStarted.isCompleted) firstPageStarted.complete();
            cancelToken?.whenCancel.then((_) {
              if (!blockFirstTask.isCompleted) blockFirstTask.complete();
            });
            await blockFirstTask.future;
            if (cancelToken?.isCancelled ?? false) {
              throw DioException(
                requestOptions: RequestOptions(path: url),
                type: DioExceptionType.cancel,
              );
            }
          }
          if (url.endsWith('.webp')) return _fakeWebpBytes(5);
          return _fakePngBytes(6);
        },
      );

      final registry = ProviderRegistry()
        ..register(remote)
        ..register(LocalProvider(archiveRepo, mediaStorage));

      final container = ProviderContainer(
        overrides: [
          localArchiveRepositoryProvider.overrideWithValue(archiveRepo),
          archiveMediaStorageProvider.overrideWithValue(mediaStorage),
          archiveTaskStorageProvider.overrideWithValue(taskStorage),
          providerRegistryProvider.overrideWithValue(registry),
        ],
      );
      addTearDown(container.dispose);

      final coordinator = container.read(archiveCoordinatorProvider.notifier);
      await coordinator.enqueueDownload('copymg', 'c1');
      await coordinator.enqueueDownload('copymg', 'c2');

      // Wait until task 1 is actively downloading page 0, then pause task 1
      await firstPageStarted.future;
      await coordinator.pauseTask('copymg_c1');

      // Wait for task 2 to finish even though task 1 is paused
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        final tasks = container.read(archiveCoordinatorProvider);
        final t2 = tasks.where((t) => t.taskId == 'copymg_c2').firstOrNull;
        if (t2?.status == ArchiveTaskStatus.completed) break;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      final tasks = container.read(archiveCoordinatorProvider);
      expect(
        tasks.firstWhere((t) => t.taskId == 'copymg_c1').status,
        ArchiveTaskStatus.paused,
      );
      expect(
        tasks.firstWhere((t) => t.taskId == 'copymg_c2').status,
        ArchiveTaskStatus.completed,
      );

      // Verify cover was downloaded locally for c2
      final savedC2 = await archiveRepo.getComic('copymg_c2');
      expect(savedC2, isNotNull);
      expect(savedC2!.coverPath, 'copymg_c2/cover.webp');
      expect(await mediaStorage.readImage(savedC2.coverPath), _fakeWebpBytes(5));

      // Verify deleteArchivedComic cleans task, media, and DB record
      await coordinator.deleteArchivedComic('copymg_c2');
      expect(await archiveRepo.getComic('copymg_c2'), isNull);
      expect(await mediaStorage.readImage('copymg_c2/cover.webp'), isNull);
      expect(
        container
            .read(archiveCoordinatorProvider)
            .any((t) => t.taskId == 'copymg_c2'),
        isFalse,
      );
    });
  });

  group('ArchivePackageService', () {
    test('round-trips single comic and full archive with cover and pages',
        () async {
      final repo = LocalArchiveRepository(_InMemoryLocalArchiveStorage());
      addTearDown(repo.dispose);
      final service = ArchivePackageService(
        archiveRepository: repo,
        mediaStorage: mediaStorage,
      );

      final coverPath = await mediaStorage.saveCover('copymg_7', _fakePngBytes(77));
      await mediaStorage.savePage('copymg_7', 'ch1', 0, _fakeWebpBytes(88));
      final comic = LocalComicEntity(
        archiveId: 'copymg_7',
        originProviderId: 'copymg',
        originComicId: '7',
        title: 'Exported Comic',
        coverPath: coverPath,
        author: 'Author A',
        tags: const ['Action'],
        chapters: [
          LocalChapterEntity(
            chapterId: 'ch1',
            title: 'Ep 1',
            order: 1,
            pageCount: 1,
            archivedAt: DateTime(2026, 2, 1),
          ),
        ],
        archivedAt: DateTime(2026, 2, 1),
      );
      await repo.saveComic(comic);

      final exportDir = Directory(p.join(tempRoot.path, 'exports'));
      await exportDir.create(recursive: true);

      // Single comic export -> wipe -> import
      final exportedSingle =
          (await service.exportSingleComic('copymg_7', exportDir.path))
              .getOrThrow();
      expect(await exportedSingle.exists(), isTrue);

      await mediaStorage.deleteComicMedia('copymg_7');
      await repo.deleteComicRecord('copymg_7');
      expect(await repo.getComic('copymg_7'), isNull);

      final importedSingle =
          (await service.importSingleComic(exportedSingle.path)).getOrThrow();
      expect(importedSingle.archiveId, 'copymg_7');
      expect(await mediaStorage.readImage(coverPath), _fakePngBytes(77));
      expect(
        await mediaStorage.listChapterPages('copymg_7', 'ch1'),
        ['copymg_7/chapters/ch1/000.webp'],
      );

      // Full archive export -> wipe -> import
      final exportedFull =
          (await service.exportFullArchive(exportDir.path)).getOrThrow();
      await mediaStorage.deleteComicMedia('copymg_7');
      await repo.deleteComicRecord('copymg_7');

      final importedCount =
          (await service.importFullArchive(exportedFull.path)).getOrThrow();
      expect(importedCount, 1);
      expect(await repo.getComic('copymg_7'), isNotNull);
      expect(await mediaStorage.readImage(coverPath), _fakePngBytes(77));
    });

    test('rejects invalid archive without leaving staging directory behind',
        () async {
      final repo = LocalArchiveRepository(_InMemoryLocalArchiveStorage());
      addTearDown(repo.dispose);
      final service = ArchivePackageService(
        archiveRepository: repo,
        mediaStorage: mediaStorage,
      );

      final badFile = File(p.join(tempRoot.path, 'bad.mekuru_comic'));
      await badFile.writeAsString('not a valid zip');

      final result = await service.importSingleComic(badFile.path);
      expect(result.isFailure, isTrue);

      final baseDir = Directory(await mediaStorage.getBaseDirectoryPath());
      final stagingDirs = baseDir
          .listSync()
          .where((e) => p.basename(e.path).startsWith('.staging_'))
          .toList();
      expect(stagingDirs, isEmpty);
    });
  });

  group('ArchiveTask progress helpers', () {
    test('computes activeChapter and smoothProgress across lifecycle states', () {
      const emptyTask = ArchiveTask(
        providerId: 'copymg',
        comicId: 'empty',
        status: ArchiveTaskStatus.queued,
      );
      expect(emptyTask.activeChapter, isNull);
      expect(emptyTask.smoothProgress, 0.0);
      expect(emptyTask.isOngoing, isTrue);
      expect(emptyTask.canPause, isTrue);
      expect(emptyTask.canResume, isFalse);

      const downloadingTask = ArchiveTask(
        providerId: 'copymg',
        comicId: 'dl',
        status: ArchiveTaskStatus.downloading,
        chapters: {
          'ch1': ChapterTask(
            chapterId: 'ch1',
            title: '第 1 話',
            status: ArchiveTaskStatus.completed,
            totalPages: 10,
            downloadedPages: 10,
          ),
          'ch2': ChapterTask(
            chapterId: 'ch2',
            title: '第 2 話',
            status: ArchiveTaskStatus.downloading,
            totalPages: 20,
            downloadedPages: 10,
          ),
          'ch3': ChapterTask(
            chapterId: 'ch3',
            title: '第 3 話',
            status: ArchiveTaskStatus.queued,
          ),
          'ch4': ChapterTask(
            chapterId: 'ch4',
            title: '第 4 話',
            status: ArchiveTaskStatus.queued,
          ),
        },
      );
      expect(downloadingTask.activeChapter?.chapterId, 'ch2');
      // (1 completed + 10/20 partial) / 4 = 0.375
      expect(downloadingTask.smoothProgress, closeTo(0.375, 0.0001));

      final errorTask = downloadingTask.copyWith(
        status: ArchiveTaskStatus.error,
        chapters: {
          'ch1': const ChapterTask(
            chapterId: 'ch1',
            title: '第 1 話',
            status: ArchiveTaskStatus.error,
            totalPages: 10,
            downloadedPages: 3,
            errorMessage: 'network error',
          ),
          'ch2': const ChapterTask(
            chapterId: 'ch2',
            title: '第 2 話',
            status: ArchiveTaskStatus.queued,
          ),
        },
      );
      expect(errorTask.activeChapter?.chapterId, 'ch1');
      expect(errorTask.canResume, isTrue);
      expect(errorTask.canPause, isFalse);

      const completedTask = ArchiveTask(
        providerId: 'copymg',
        comicId: 'done',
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
      );
      expect(completedTask.isCompleted, isTrue);
      expect(completedTask.isOngoing, isFalse);
      expect(completedTask.smoothProgress, 1.0);
    });
  });
}
