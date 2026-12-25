import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';

/// The standard contract that ALL comic providers must implement.
abstract class IComicProvider {
  /// Immutable metadata descriptor for this provider.
  ProviderDescriptor get descriptor;

  /// A unique identifier for this provider (e.g., 'comicwf', 'webtoon').
  String get providerId;

  /// A list of alternate identifiers that should resolve to this provider.
  List<String> get aliases;

  /// A human-readable name for this provider (e.g., 'ComicWF').
  String get providerName;

  /// Fetch the image bytes for a specific url using the provider's internal client.
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken});

  /// Fetch basic details and metadata for a specific comic.
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId);

  /// Fetch a list of all chapters for a comic in canonical chronological order (Chapter 1 -> Chapter N).
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId);

  /// Fetch the actual image pages for a specific chapter.
  Future<Result<List<ComicPage>, Failure>> getChapterImages(String comicId, String chapterId);

  /// Search for comics matching a keyword.
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String keyword,
    int page, {
    CancelToken? cancelToken,
  });

  /// Explore/discover comics from the provider.
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(int page);
}
