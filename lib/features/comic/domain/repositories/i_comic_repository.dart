import 'package:dio/dio.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';

abstract class IComicRepository {
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(String providerId, int page);
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  });
  Future<Result<ComicDetail, Failure>> getComic(String providerId, String comicId);
  Future<Result<List<Chapter>, Failure>> getChapters(String providerId, String comicId);
  Future<Result<List<ComicPage>, Failure>> getChapterImages(String providerId, String comicId, String chapterId);
}
