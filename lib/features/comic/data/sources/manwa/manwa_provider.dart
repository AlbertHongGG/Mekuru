import 'dart:isolate';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:mekuru/core/network/api_client.dart';
import 'package:mekuru/features/comic/data/sources/base_comic_provider.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'manwa_api_client.dart';
import 'manwa_interceptor.dart';
import 'manwa_crypto.dart';

class ManwaProvider extends BaseComicProvider {
  static const String _id = 'manwa';
  static const ProviderDescriptor _descriptor = ProviderDescriptor(
    id: _id,
    name: 'Manwa',
    origin: ProviderOrigin.remote,
  );

  late final ManwaApiClient _apiClient;

  late final Dio _apiDio;
  late final Dio _imageDio;

  ManwaProvider(ApiClient apiClient) {
    _apiDio = apiClient.createProviderDio(
      'http://mseeowpm.pro',
      providerId: _id,
      interceptorBuilder: (_) => [ManwaInterceptor()],
    );
    _apiClient = ManwaApiClient(_apiDio);

    _imageDio = apiClient.createImageDio();
    _imageDio.options.headers.addAll({
      'Referer': 'http://mseeowpm1.xyz',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 10; SM-A315G) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36 mwa-1.1.26+1',
    });
  }

  @override
  Dio get imageDio => _imageDio;

  @override
  ProviderDescriptor get descriptor => _descriptor;

  @override
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken}) async {
    final response = await imageDio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
      cancelToken: cancelToken,
    );
    final raw = response.data!;
    final encryptedBytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
    final decryptedBytes = await Isolate.run(
      () => ManwaCrypto.decryptImageBytes(encryptedBytes),
    );

    return decryptedBytes ?? encryptedBytes;
  }

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async {
    return handleApiCall(() async {
      final response = await _apiClient.getComicDetail(comicId);
      final data = response.data;

      return ComicDetail(
        providerId: providerId,
        comicId: comicId,
        title: data.name,
        coverUrl: data.picx ?? '',
        author: data.author.isNotEmpty ? data.author.join(', ') : '未知作者',
        description: data.text ?? '',
        status: data.state ?? '',
        tags: data.tags.map((t) => t.name).toList(),
      );
    });
  }

  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async {
    return handleApiCall(() async {
      final response = await _apiClient.getComicDetail(comicId, actionType: 'Chapters');
      final chapters = response.data.chapterList.asMap().entries.map((e) {
        final c = e.value;
        return Chapter(
          id: c.id.toString(),
          title: c.name,
          publishedAt: c.addtime,
          order: e.key + 1,
        );
      }).toList();

      return chapters;
    });
  }

  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
      String comicId, String chapterId) async {
    return handleApiCall(() async {
      final response = await _apiClient.getChapterImages(chapterId);
      return response.data.piclist.asMap().entries.map((e) {
        return ComicPage(
          imageUrl: e.value.pic,
          index: e.key,
        );
      }).toList();
    });
  }

  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
    String keyword,
    int page, {
    CancelToken? cancelToken,
  }) async {
    return handleApiCall(() async {
      final response = await _apiClient.searchComics(
        keyword,
        page: page,
        cancelToken: cancelToken,
      );
      final list = response.data.list.map((item) {
        return ComicSearchResult(
          providerId: providerId,
          comicId: item.id.toString(),
          title: item.name,
          coverUrl: item.picx ?? item.pic ?? '',
          tags: const [],
        );
      }).toList();

      return PaginatedResult(
        items: list,
        page: page,
        hasNext: list.isNotEmpty,
      );
    });
  }

  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
      int page) async {
    return handleApiCall(() async {
      final response = await _apiClient.getExploreComics(page: page);
      final list = response.data.list.map((item) {
        return ComicExploreResult(
          providerId: providerId,
          comicId: item.id.toString(),
          title: item.name,
          coverUrl: item.picx ?? item.pic ?? '',
          tags: const [],
        );
      }).toList();

      return PaginatedResult(
        items: list,
        page: page,
        hasNext: list.isNotEmpty,
      );
    });
  }

}
