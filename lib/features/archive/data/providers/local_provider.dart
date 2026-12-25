import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mekuru/features/archive/domain/managers/i_local_library_manager.dart';

class LocalProvider implements IComicProvider {
  static const String providerIdentifier = 'local';
  static const ProviderDescriptor _descriptor = ProviderDescriptor(
    id: providerIdentifier,
    name: '本地封存',
    origin: ProviderOrigin.local,
    defaultEnabledInGlobalSearch: true,
    supportsExplore: true,
  );
  
  final ILocalLibraryManager _libraryManager;
  final IMediaStorage _mediaStorage;

  LocalProvider(this._libraryManager, this._mediaStorage);

  @override
  ProviderDescriptor get descriptor => _descriptor;

  @override
  String get providerId => descriptor.id;

  @override
  List<String> get aliases => descriptor.aliases;

  @override
  String get providerName => descriptor.name;

  @override
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken}) async {
    final bytes = await _mediaStorage.readImage(url);
    if (bytes == null) {
      throw Exception('Image not found: $url');
    }
    return bytes;
  }

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async {
    try {
      final comic = await _libraryManager.getComic(comicId);
      if (comic == null) {
        return const Error(LocalComicNotFoundFailure());
      }
      return Success(ComicDetail(
        providerId: 'local',
        comicId: comic.comicId,
        title: comic.title,
        coverUrl: comic.coverUrl,
        author: comic.author,
        tags: comic.tags,
        description: comic.description,
      ));
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async {
    try {
      final comic = await _libraryManager.getComic(comicId);
      if (comic == null) {
        return const Error(LocalComicNotFoundFailure());
      }
      final List<Chapter> chapters = [];
      for (int i = 0; i < comic.chapterIds.length; i++) {
        final id = comic.chapterIds[i];
        final localCh = comic.chapters.where((c) => c.chapterId == id).firstOrNull;
        
        String? publishedAt;
        if (localCh != null) {
          final dt = localCh.archivedAt;
          if (dt != null) {
            publishedAt = "${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
          }
        }

        chapters.add(Chapter(
          id: id,
          title: localCh?.title ?? 'Chapter $id',
          order: i + 1,
          publishedAt: publishedAt,
        ));
      }
      return Success(chapters);
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(String comicId, String chapterId) async {
    try {
      final comic = await _libraryManager.getComic(comicId);
      if (comic == null) return Error(ProviderFailure('Comic not found'));
      
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/archives/${comic.providerId}/$comicId/$chapterId');
      
      if (!await dir.exists()) {
        return Error(ProviderFailure('Chapter not downloaded completely or missing'));
      }
      
      final files = dir.listSync().whereType<File>().toList();
      files.sort((a, b) {
        final aName = a.uri.pathSegments.last.split('.').first;
        final bName = b.uri.pathSegments.last.split('.').first;
        return (int.tryParse(aName) ?? 0).compareTo((int.tryParse(bName) ?? 0));
      });
      
      final pages = files.map((f) {
        final index = int.tryParse(f.uri.pathSegments.last.split('.').first) ?? 0;
        final relPath = '${comic.providerId}/$comicId/$chapterId/${f.uri.pathSegments.last}';
        return ComicPage(index: index, imageUrl: relPath); 
      }).toList();
      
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
        return Success(PaginatedResult<ComicSearchResult>(
          items: const [],
          page: page,
          hasNext: false,
        ));
      }

      final normalized = keyword.trim().toLowerCase();
      if (normalized.isEmpty) {
        return Success(PaginatedResult<ComicSearchResult>(
          items: const [],
          page: page,
          hasNext: false,
        ));
      }

      final comics = await _libraryManager.getAllComics();
      final matches = comics
          .where(
            (c) =>
                c.title.toLowerCase().contains(normalized) ||
                c.author.toLowerCase().contains(normalized),
          )
          .map(
            (c) => ComicSearchResult(
              providerId: providerIdentifier,
              comicId: c.comicId,
              title: c.title,
              coverUrl: c.coverUrl,
              tags: c.tags,
            ),
          )
          .toList(growable: false);

      return Success(PaginatedResult<ComicSearchResult>(
        items: matches,
        page: 1,
        hasNext: false,
      ));
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(int page) async {
    try {
      final comics = await _libraryManager.getAllComics();
      // Optionally sort by archivedAt or keep natural order
      final results = comics.map((c) => ComicExploreResult(
        providerId: 'local',
        comicId: c.comicId,
        title: c.title,
        coverUrl: c.coverUrl,
      )).toList();
      
      return Success(PaginatedResult(items: results, hasNext: false, page: 1));
    } catch (e) {
      return Error(ProviderFailure(e.toString()));
    }
  }

}
