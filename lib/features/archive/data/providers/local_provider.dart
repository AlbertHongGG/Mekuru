import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';

class LocalProvider implements IComicProvider {
  static const String providerIdentifier = 'local';
  static const ProviderDescriptor _descriptor = ProviderDescriptor(
    id: providerIdentifier,
    name: '本地封存',
    origin: ProviderOrigin.local,
    defaultEnabledInGlobalSearch: true,
    supportsExplore: true,
  );

  final ILocalArchiveRepository _archiveRepository;
  final IArchiveMediaStorage _mediaStorage;

  LocalProvider(this._archiveRepository, this._mediaStorage);

  @override
  ProviderDescriptor get descriptor => _descriptor;

  @override
  String get providerId => descriptor.id;

  @override
  List<String> get aliases => descriptor.aliases;

  @override
  String get providerName => descriptor.name;

  @override
  Future<Uint8List> fetchImageBytes(
    String url, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw DioException(
        requestOptions: RequestOptions(path: url),
        type: DioExceptionType.cancel,
        error: cancelToken?.cancelError,
      );
    }

    final bytes = await _mediaStorage.readImage(url);
    if (bytes == null) {
      throw Exception('Local image not found: $url');
    }
    return bytes;
  }

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async {
    try {
      final comic = await _archiveRepository.getComic(comicId);
      if (comic == null) {
        return const Error(LocalComicNotFoundFailure());
      }
      return Success(
        ComicDetail(
          providerId: providerIdentifier,
          comicId: comic.archiveId,
          title: comic.title,
          coverUrl: comic.coverPath,
          author: comic.author,
          tags: comic.tags,
          description: comic.description,
        ),
      );
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async {
    try {
      final comic = await _archiveRepository.getComic(comicId);
      if (comic == null) {
        return const Error(LocalComicNotFoundFailure());
      }

      final archivedChapters = comic.chapters
          .where((c) => c.isArchived)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

      final chapters = archivedChapters.map((localCh) {
        final dt = localCh.archivedAt;
        final publishedAt = dt == null
            ? null
            : '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
                '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

        return Chapter(
          id: localCh.chapterId,
          title: localCh.title,
          order: localCh.order,
          publishedAt: publishedAt,
        );
      }).toList(growable: false);

      return Success(chapters);
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
    String comicId,
    String chapterId,
  ) async {
    try {
      final comic = await _archiveRepository.getComic(comicId);
      if (comic == null) {
        return const Error(LocalComicNotFoundFailure());
      }

      final pagePaths = await _mediaStorage.listChapterPages(
        comic.archiveId,
        chapterId,
      );
      if (pagePaths.isEmpty) {
        return const Error(
          ProviderFailure('Chapter not downloaded completely or missing'),
        );
      }

      final pages = [
        for (int i = 0; i < pagePaths.length; i++)
          ComicPage(index: i, imageUrl: pagePaths[i]),
      ];

      return Success(pages);
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      return const Error(CancelledFailure());
    }
    try {
      if (page > 1) {
        return Success(
          PaginatedResult<ComicSearchResult>(
            items: const [],
            page: page,
            hasNext: false,
          ),
        );
      }

      final normalized = keyword.trim().toLowerCase();
      if (normalized.isEmpty) {
        return Success(
          PaginatedResult<ComicSearchResult>(
            items: const [],
            page: page,
            hasNext: false,
          ),
        );
      }

      final comics = await _archiveRepository.getAllComics();
      final matches = comics
          .where(
            (c) =>
                c.title.toLowerCase().contains(normalized) ||
                c.author.toLowerCase().contains(normalized),
          )
          .map(
            (c) => ComicSearchResult(
              providerId: providerIdentifier,
              comicId: c.archiveId,
              title: c.title,
              coverUrl: c.coverPath,
              tags: c.tags,
            ),
          )
          .toList(growable: false);

      return Success(
        PaginatedResult<ComicSearchResult>(
          items: matches,
          page: 1,
          hasNext: false,
        ),
      );
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
    int page,
  ) async {
    try {
      if (page > 1) {
        return Success(
          PaginatedResult(items: const [], hasNext: false, page: page),
        );
      }

      final comics = (await _archiveRepository.getAllComics()).toList()
        ..sort((a, b) => b.archivedAt.compareTo(a.archivedAt));

      final results = comics
          .map(
            (c) => ComicExploreResult(
              providerId: providerIdentifier,
              comicId: c.archiveId,
              title: c.title,
              coverUrl: c.coverPath,
              tags: c.tags,
            ),
          )
          .toList(growable: false);

      return Success(PaginatedResult(items: results, hasNext: false, page: 1));
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }
}
