import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';

class ComicSourceRepository implements IComicRepository {
  final ProviderRegistry _registry;

  ComicSourceRepository(this._registry);

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(String providerId, int page) async {
    final provider = _registry.getProvider(providerId);
    return provider.exploreComics(page);
  }

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String providerId,
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) async {
    final provider = _registry.getProvider(providerId);
    return provider.searchComics(keyword, page, cancelToken: cancelToken);
  }

  @override
  Future<Result<ComicDetail, Failure>> getComic(String providerId, String comicId) async {
    final provider = _registry.getProvider(providerId);
    return provider.getComicDetail(comicId);
  }

  @override
  Future<Result<List<Chapter>, Failure>> getChapters(String providerId, String comicId) async {
    return _registry.getProvider(providerId).getChapterList(comicId);
  }

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(String providerId, String comicId, String chapterId) async {
    return _registry.getProvider(providerId).getChapterImages(comicId, chapterId);
  }
}

final comicSourceRepositoryProvider = Provider<ComicSourceRepository>((ref) {
  return ComicSourceRepository(ref.watch(providerRegistryProvider));
});
