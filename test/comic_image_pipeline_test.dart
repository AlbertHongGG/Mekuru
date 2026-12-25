import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';

class MockCacheManager implements IComicCacheManager {
  final Map<String, Uint8List> memoryStorage = {};
  Completer<void>? putBytesGate;

  @override
  String getCacheKey(String providerId, String url) => '$providerId:$url';

  @override
  Future<bool> isCached(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async {
    return memoryStorage.containsKey(getCacheKey(providerId, url));
  }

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
    return memoryStorage[getCacheKey(providerId, url)];
  }

  @override
  Future<File> putBytes(
    String providerId,
    String url,
    Uint8List bytes, {
    CacheCategory category = CacheCategory.page,
  }) async {
    if (putBytesGate != null) {
      await putBytesGate!.future;
    }
    memoryStorage[getCacheKey(providerId, url)] = bytes;
    return File('');
  }

  @override
  Future<void> remove(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) async {
    memoryStorage.remove(getCacheKey(providerId, url));
  }

  @override
  Future<void> clearAll() async {
    memoryStorage.clear();
  }
}

class MockComicProvider implements IComicProvider {
  int fetchCallCount = 0;

  @override
  ProviderDescriptor get descriptor =>
      const ProviderDescriptor(id: 'mock_provider', name: 'Mock');
  @override
  String get providerId => 'mock_provider';
  @override
  List<String> get aliases => [];
  @override
  String get providerName => 'Mock';

  @override
  Future<Uint8List> fetchImageBytes(String url, {CancelToken? cancelToken}) async {
    fetchCallCount++;
    for (int i = 0; i < 5; i++) {
      if (cancelToken != null && cancelToken.isCancelled) {
        throw DioException(
          requestOptions: RequestOptions(path: url),
          type: DioExceptionType.cancel,
          error: cancelToken.cancelError,
        );
      }
      await Future.delayed(const Duration(milliseconds: 10));
    }
    return Uint8List.fromList(List.filled(200, 1));
  }

  @override
  Future<Result<ComicDetail, Failure>> getComicDetail(String comicId) async =>
      throw UnimplementedError();
  @override
  Future<Result<List<Chapter>, Failure>> getChapterList(String comicId) async =>
      throw UnimplementedError();
  @override
  Future<Result<List<ComicPage>, Failure>> getChapterImages(
          String comicId, String chapterId) async =>
      throw UnimplementedError();
  @override
  Future<Result<PaginatedResult<ComicSearchResult>, Failure>> searchComics(
          String keyword, int page, {CancelToken? cancelToken}) async =>
      throw UnimplementedError();
  @override
  Future<Result<PaginatedResult<ComicExploreResult>, Failure>> exploreComics(
          int page) async =>
      throw UnimplementedError();
}

void main() {
  late MockCacheManager mockCache;
  late MockComicProvider mockProvider;
  late ComicImagePipeline pipeline;

  setUp(() {
    mockCache = MockCacheManager();
    mockProvider = MockComicProvider();
    pipeline = ComicImagePipeline(cacheManager: mockCache);
  });

  test('deduplicates concurrent in-flight requests for the same URL', () async {
    const testUrl = 'https://example.com/image_1.jpg';

    final futures = List.generate(
        5, (_) => pipeline.getImageBytes(provider: mockProvider, url: testUrl));
    final results = await Future.wait(futures);

    for (final res in results) {
      expect(res.length, 200);
    }

    expect(mockProvider.fetchCallCount, 1);
    await Future.delayed(Duration.zero);
    expect(mockCache.memoryStorage.containsKey('mock_provider:$testUrl'), isTrue);
  });

  test('serves directly from cache on subsequent calls without hitting provider',
      () async {
    const testUrl = 'https://example.com/image_cached.jpg';
    mockCache.memoryStorage['mock_provider:$testUrl'] =
        Uint8List.fromList(List.filled(150, 9));

    final bytes =
        await pipeline.getImageBytes(provider: mockProvider, url: testUrl);

    expect(bytes.length, 150);
    expect(mockProvider.fetchCallCount, 0);
  });

  test(
      'Cancellation Shielding: cancelling a preloader subscriber does NOT cancel active UI subscribers',
      () async {
    const testUrl = 'https://example.com/image_shield.jpg';
    final preloaderToken = CancelToken();

    final preloaderFuture = pipeline.getImageBytes(
      provider: mockProvider,
      url: testUrl,
      cancelToken: preloaderToken,
    );

    final uiFuture = pipeline.getImageBytes(
      provider: mockProvider,
      url: testUrl,
      cancelToken: null,
    );

    await Future.delayed(const Duration(milliseconds: 10));
    preloaderToken.cancel('Preloader moved away');

    expect(preloaderFuture, throwsA(isA<DioException>()));

    final uiBytes = await uiFuture;
    expect(uiBytes.length, 200);
    await Future.delayed(Duration.zero);
    expect(mockCache.memoryStorage.containsKey('mock_provider:$testUrl'), isTrue);
  });

  test('purgeAndRefetch removes corrupted cache and fetches fresh bytes',
      () async {
    const testUrl = 'https://example.com/image_corrupt.jpg';
    mockCache.memoryStorage['mock_provider:$testUrl'] =
        Uint8List.fromList([1, 2, 3]);

    final freshBytes =
        await pipeline.purgeAndRefetch(provider: mockProvider, url: testUrl);

    expect(freshBytes.length, 200);
    expect(mockProvider.fetchCallCount, 1);
    await Future.delayed(Duration.zero);
    expect(mockCache.memoryStorage['mock_provider:$testUrl']?.length, 200);
  });

  test(
      'pendingDiskWrites serves bytes while disk write is in flight and releases memory once flushed',
      () async {
    const testUrl = 'https://example.com/image_pending.jpg';
    final gate = Completer<void>();
    mockCache.putBytesGate = gate;

    await pipeline.getImageBytes(provider: mockProvider, url: testUrl);

    // Disk write hasn't completed yet, so pendingDiskWrites holds the bytes
    expect(pipeline.pendingDiskWriteCount, 1);
    expect(mockCache.memoryStorage.containsKey('mock_provider:$testUrl'), isFalse);

    // Immediate read & isCached hit pendingDiskWrites without re-downloading
    expect(
      await pipeline.isCached(providerId: mockProvider.providerId, url: testUrl),
      isTrue,
    );
    final immediateBytes =
        await pipeline.getImageBytes(provider: mockProvider, url: testUrl);
    expect(immediateBytes.length, 200);
    expect(mockProvider.fetchCallCount, 1);

    // Complete disk write -> pendingDiskWrites automatically releases memory
    gate.complete();
    await Future.delayed(Duration.zero);
    expect(pipeline.pendingDiskWriteCount, 0);
    expect(mockCache.memoryStorage.containsKey('mock_provider:$testUrl'), isTrue);
  });

  test('computeTargetDecodeWidth clamps to [480, 1440]', () {
    expect(ComicImagePipeline.computeTargetDecodeWidth(300, 1.0), 480);
    expect(ComicImagePipeline.computeTargetDecodeWidth(400, 2.5), 1000);
    expect(ComicImagePipeline.computeTargetDecodeWidth(1000, 3.0), 1440);
  });
}
