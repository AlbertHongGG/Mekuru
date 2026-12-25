import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/painting.dart';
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
import 'package:mekuru/features/viewer/domain/services/viewer_memory_pool.dart';

/// 1x1 透明 PNG 位元組（用於真實 ui.Codec 解碼測試）
final Uint8List _validPngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// 補齊至 >= 100 bytes 的有效 PNG（後方附加 padding 不影響 PNG IEND 結尾解碼）
final Uint8List _paddedValidPngBytes = Uint8List.fromList([
  ..._validPngBytes,
  ...List.filled(60, 0),
]);

class _MemoryCacheManager implements IComicCacheManager {
  final Map<String, Uint8List> storage = {};

  @override
  String getCacheKey(String providerId, String url) => '$providerId:$url';

  @override
  Future<bool> isCached(String providerId, String url,
          {CacheCategory category = CacheCategory.page}) async =>
      storage.containsKey(getCacheKey(providerId, url));

  @override
  Future<File?> getCachedFile(String providerId, String url,
          {CacheCategory category = CacheCategory.page}) async =>
      null;

  @override
  Future<Uint8List?> getCachedBytes(String providerId, String url,
          {CacheCategory category = CacheCategory.page}) async =>
      storage[getCacheKey(providerId, url)];

  @override
  Future<File> putBytes(String providerId, String url, Uint8List bytes,
      {CacheCategory category = CacheCategory.page}) async {
    storage[getCacheKey(providerId, url)] = bytes;
    return File('');
  }

  @override
  Future<void> remove(String providerId, String url,
      {CacheCategory category = CacheCategory.page}) async {
    storage.remove(getCacheKey(providerId, url));
  }

  @override
  Future<void> clearAll() async => storage.clear();
}

class _StubProvider implements IComicProvider {
  int fetchCount = 0;

  @override
  ProviderDescriptor get descriptor =>
      const ProviderDescriptor(id: 'stub', name: 'Stub');
  @override
  String get providerId => 'stub';
  @override
  List<String> get aliases => [];
  @override
  String get providerName => 'Stub';

  @override
  Future<Uint8List> fetchImageBytes(String url,
      {CancelToken? cancelToken}) async {
    fetchCount++;
    return _paddedValidPngBytes;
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
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MemoryCacheManager cache;
  late _StubProvider provider;
  late ComicImagePipeline pipeline;

  setUp(() {
    cache = _MemoryCacheManager();
    provider = _StubProvider();
    pipeline = ComicImagePipeline(cacheManager: cache);
  });

  test('evicts behind-current pages first and protects upcoming pages', () async {
    final evicted = <int>[];
    final pool = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 5,
      maxEntries: 4,
      onEvicted: evicted.add,
    );

    // Prime pages 2, 3 (behind), 5 (current), 6, 7 (ahead)
    await pool.primePage(
        pageIndex: 2, url: 'https://example.com/2.png', preloadedBytes: _paddedValidPngBytes);
    await pool.primePage(
        pageIndex: 3, url: 'https://example.com/3.png', preloadedBytes: _paddedValidPngBytes);
    await pool.primePage(
        pageIndex: 5, url: 'https://example.com/5.png', preloadedBytes: _paddedValidPngBytes);
    await pool.primePage(
        pageIndex: 6, url: 'https://example.com/6.png', preloadedBytes: _paddedValidPngBytes);

    // Adding page 7 exceeds maxEntries (4) -> must evict page 2 (farthest behind currentIndex=5),
    // NEVER page 6 (immediately ahead)!
    await pool.primePage(
        pageIndex: 7, url: 'https://example.com/7.png', preloadedBytes: _paddedValidPngBytes);

    expect(evicted, [2]);
    expect(pool.hasEntry(2), isFalse);
    expect(pool.hasEntry(5), isTrue);
    expect(pool.hasEntry(6), isTrue);
    expect(pool.hasEntry(7), isTrue);

    // Adding page 8 -> must evict page 3 (remaining behind page)
    await pool.primePage(
        pageIndex: 8, url: 'https://example.com/8.png', preloadedBytes: _paddedValidPngBytes);

    expect(evicted, [2, 3]);
    expect(pool.hasEntry(6), isTrue);
    expect(pool.hasEntry(7), isTrue);
    expect(pool.hasEntry(8), isTrue);

    pool.dispose();
  });

  test('delivers synchronous frame hit when page is already primed', () async {
    final pool = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 0,
      maxEntries: 6,
    );

    await pool.primePage(
      pageIndex: 1,
      url: 'https://example.com/1.png',
      preloadedBytes: _paddedValidPngBytes,
    );

    expect(pool.isReady(1), isTrue);
    expect(pool.getKnownAspectRatio(1), closeTo(1.0, 0.01));

    bool receivedSync = false;
    final completer =
        pool.acquireCompleter(pageIndex: 1, url: 'https://example.com/1.png');
    late final ImageStreamListener listener;
    listener = ImageStreamListener((ImageInfo info, bool synchronousCall) {
      receivedSync = synchronousCall;
      info.dispose();
    });
    completer.addListener(listener);
    completer.removeListener(listener);

    expect(receivedSync, isTrue);
    pool.dispose();
  });

  test('recovers from corrupt cached bytes via purgeAndRefetch', () async {
    const url = 'https://example.com/corrupt.png';
    // Seed invalid bytes >= 100 bytes so cache returns them, causing decode failure
    cache.storage['stub:$url'] = Uint8List.fromList(List.filled(150, 0xFF));

    final pool = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 0,
    );

    await pool.primePage(pageIndex: 0, url: url);

    expect(pool.isReady(0), isTrue);
    expect(provider.fetchCount, 1);
    pool.dispose();
  });

  test('invalidates stale entries when targetDecodeWidth changes', () async {
    final evicted = <int>[];
    final pool = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 0,
      targetDecodeWidth: 1080,
      onEvicted: evicted.add,
    );

    await pool.primePage(
      pageIndex: 0,
      url: 'https://example.com/0.png',
      preloadedBytes: _paddedValidPngBytes,
    );
    expect(pool.hasEntry(0), isTrue);

    final changed = pool.updateTargetDecodeWidth(1440);
    expect(changed, isTrue);
    expect(evicted, [0]);
    expect(pool.hasEntry(0), isFalse);

    pool.dispose();
  });

  test('disposing one chapter pool never affects another chapter pool', () async {
    final poolA = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 0,
    );
    final poolB = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: 0,
    );

    await poolA.primePage(
      pageIndex: 0,
      url: 'https://example.com/a0.png',
      preloadedBytes: _paddedValidPngBytes,
    );
    await poolB.primePage(
      pageIndex: 0,
      url: 'https://example.com/b0.png',
      preloadedBytes: _paddedValidPngBytes,
    );

    poolA.dispose();

    expect(poolA.isDisposed, isTrue);
    expect(poolB.isDisposed, isFalse);
    expect(poolB.isReady(0), isTrue);

    poolB.dispose();
  });
}
