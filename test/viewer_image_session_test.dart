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
import 'package:mekuru/features/viewer/domain/services/preload_window_policy.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_image_session.dart';

final Uint8List _validPngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ...List.filled(60, 0),
]);

class _MockCacheManager implements IComicCacheManager {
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

class _MockProvider implements IComicProvider {
  final List<String> requestedUrls = [];
  final Map<String, CancelToken?> cancelTokens = {};
  final Duration fetchDelay;
  final Map<String, Completer<void>> gates = {};
  final void Function(String url)? onFetch;

  _MockProvider({
    this.fetchDelay = const Duration(milliseconds: 10),
    this.onFetch,
  });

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
  Future<Uint8List> fetchImageBytes(String url,
      {CancelToken? cancelToken}) async {
    requestedUrls.add(url);
    cancelTokens[url] = cancelToken;
    onFetch?.call(url);
    final gate = gates[url];
    if (gate != null) {
      await gate.future;
    } else if (fetchDelay > Duration.zero) {
      await Future.delayed(fetchDelay);
    }
    return _validPngBytes;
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

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for condition after ${timeout.inMilliseconds}ms');
    }
    await Future.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockCacheManager cache;
  late _MockProvider provider;
  late ComicImagePipeline pipeline;
  late List<ComicPage> pages;

  setUp(() {
    cache = _MockCacheManager();
    provider = _MockProvider();
    pipeline = ComicImagePipeline(cacheManager: cache);
    pages = List.generate(
      25,
      (i) => ComicPage(imageUrl: 'https://example.com/p_$i.png', index: i),
    );
  });

  test(
      'CORE REGRESSION: pages 7..15 downloaded as diskCached MUST be GPU-primed when scrolling forward without re-downloading',
      () async {
    final session = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages,
      initialIndex: 0,
    );

    // Wait for initial window (0..6 primed, 7..15 diskCached)
    await _waitUntil(() =>
        List.generate(7, (i) => i)
            .every((i) => session.stageOf(i) == PageReadyStage.memoryPrimed) &&
        List.generate(9, (i) => i + 7)
            .every((i) => session.stageOf(i) == PageReadyStage.diskCached));

    // Pages 0..6 must be memoryPrimed
    for (int i = 0; i <= 6; i++) {
      expect(session.stageOf(i), PageReadyStage.memoryPrimed,
          reason: 'Page $i should be memoryPrimed initially');
    }
    // Pages 7..15 must be diskCached ONLY (not prematurely GPU-primed)
    for (int i = 7; i <= 15; i++) {
      expect(session.stageOf(i), PageReadyStage.diskCached,
          reason: 'Page $i should be diskCached initially');
    }

    final downloadCountBeforeScroll =
        provider.requestedUrls.where((u) => u.endsWith('p_7.png')).length;
    expect(downloadCountBeforeScroll, 1);

    // Scroll down to page 5 -> pages 7..11 enter primeAhead window (6 ahead)
    session.updateWindow(currentIndex: 5);
    await _waitUntil(() => List.generate(5, (i) => i + 7)
        .every((i) => session.stageOf(i) == PageReadyStage.memoryPrimed));

    for (int i = 7; i <= 11; i++) {
      expect(session.stageOf(i), PageReadyStage.memoryPrimed,
          reason: 'Page $i MUST be promoted from diskCached to memoryPrimed');
      expect(session.memoryPool.isReady(i), isTrue);
    }

    // Verify page 7 was NOT re-downloaded from network (served from disk cache)
    final downloadCountAfterScroll =
        provider.requestedUrls.where((u) => u.endsWith('p_7.png')).length;
    expect(downloadCountAfterScroll, 1);

    session.dispose();
  });

  test('fully disk-cached chapter still GPU-primes pages as user scrolls down',
      () async {
    for (final page in pages) {
      cache.storage['mock_provider:${page.imageUrl}'] = _validPngBytes;
    }

    final session = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages,
      initialIndex: 0,
    );

    await _waitUntil(() =>
        session.stageOf(6) == PageReadyStage.memoryPrimed &&
        session.stageOf(10) == PageReadyStage.diskCached);
    expect(session.stageOf(6), PageReadyStage.memoryPrimed);
    expect(session.stageOf(10), PageReadyStage.diskCached);

    session.updateWindow(currentIndex: 6);
    await _waitUntil(() => List.generate(6, (i) => i + 7)
        .every((i) => session.stageOf(i) == PageReadyStage.memoryPrimed));

    for (int i = 7; i <= 12; i++) {
      expect(session.stageOf(i), PageReadyStage.memoryPrimed,
          reason: 'Disk-cached page $i must still be GPU-primed on scroll');
    }
    expect(provider.requestedUrls, isEmpty);

    session.dispose();
  });

  test('mid-flight promotion from medium/diskCached to immediate/memoryPrimed primes upon download completion',
      () async {
    final gate7 = Completer<void>();
    final gatedProvider = _MockProvider(fetchDelay: const Duration(milliseconds: 5));
    gatedProvider.gates['https://example.com/p_7.png'] = gate7;

    final gatedPipeline = ComicImagePipeline(cacheManager: cache);
    final session = ViewerImageSession(
      pipeline: gatedPipeline,
      provider: gatedProvider,
      pages: pages,
      initialIndex: 0,
    );

    // Wait until page 7 starts downloading as medium (diskCached)
    await _waitUntil(
        () => gatedProvider.requestedUrls.contains('https://example.com/p_7.png'));
    expect(gatedProvider.requestedUrls, contains('https://example.com/p_7.png'));

    // Promote page 7 mid-flight by scrolling to index 5
    session.updateWindow(currentIndex: 5);

    // Now finish page 7 download -> must prime memory immediately!
    gate7.complete();
    await _waitUntil(() => session.stageOf(7) == PageReadyStage.memoryPrimed);

    expect(session.stageOf(7), PageReadyStage.memoryPrimed);
    expect(session.memoryPool.isReady(7), isTrue);

    session.dispose();
  });

  test('evicted page downgrades to diskCached and re-primes when scrolling back',
      () async {
    for (final page in pages) {
      cache.storage['mock_provider:${page.imageUrl}'] = _validPngBytes;
    }

    final session = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages,
      initialIndex: 0,
    );

    await _waitUntil(() => session.stageOf(0) == PageReadyStage.memoryPrimed);
    expect(session.stageOf(0), PageReadyStage.memoryPrimed);

    // Scroll far ahead so page 0 gets evicted from memory pool
    session.updateWindow(currentIndex: 15);
    await _waitUntil(() => session.stageOf(0) == PageReadyStage.diskCached);
    expect(session.stageOf(0), PageReadyStage.diskCached);
    expect(session.memoryPool.isReady(0), isFalse);

    // Scroll back to page 0 -> must automatically re-prime from disk
    session.updateWindow(currentIndex: 0);
    await _waitUntil(() => session.stageOf(0) == PageReadyStage.memoryPrimed);
    expect(session.stageOf(0), PageReadyStage.memoryPrimed);
    expect(session.memoryPool.isReady(0), isTrue);
    expect(provider.requestedUrls, isEmpty);

    session.dispose();
  });

  test('speculative downloads respect maxSpeculativeConcurrent quota', () async {
    // Pre-cache pages 0..6 so immediate/high tasks finish without network
    for (int i = 0; i <= 6; i++) {
      cache.storage['mock_provider:https://example.com/p_$i.png'] = _validPngBytes;
    }

    final slowProvider = _MockProvider(fetchDelay: const Duration(milliseconds: 80));
    final slowPipeline = ComicImagePipeline(cacheManager: cache);

    final session = ViewerImageSession(
      pipeline: slowPipeline,
      provider: slowProvider,
      pages: pages,
      initialIndex: 0,
      maxNetworkConcurrent: 6,
      maxSpeculativeConcurrent: 3,
    );

    await Future.delayed(const Duration(milliseconds: 25));

    expect(slowProvider.requestedUrls, contains('https://example.com/p_7.png'));
    expect(slowProvider.requestedUrls, contains('https://example.com/p_8.png'));
    expect(slowProvider.requestedUrls, contains('https://example.com/p_9.png'));
    expect(slowProvider.requestedUrls, isNot(contains('https://example.com/p_10.png')));

    session.dispose();
  });

  test('retries transient download failure with backoff and succeeds', () async {
    int attemptsForP1 = 0;
    final flakyProvider = _MockProvider(
      fetchDelay: const Duration(milliseconds: 5),
      onFetch: (url) {
        if (url.endsWith('p_1.png')) {
          attemptsForP1++;
          if (attemptsForP1 == 1) {
            throw Exception('Temporary network glitch');
          }
        }
      },
    );
    final flakyPipeline = ComicImagePipeline(cacheManager: cache);

    final session = ViewerImageSession(
      pipeline: flakyPipeline,
      provider: flakyProvider,
      pages: pages.take(3).toList(),
      initialIndex: 0,
      maxRetries: 2,
      retryDelays: const [
        Duration(milliseconds: 25),
        Duration(milliseconds: 50),
      ],
    );

    await Future.delayed(const Duration(milliseconds: 160));
    expect(attemptsForP1, 2);
    expect(session.stageOf(1), PageReadyStage.memoryPrimed);

    session.dispose();
  });

  test('triggers onApproachChapterEnd once when nearing last pages', () async {
    int triggerCount = 0;
    final session = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages.take(20).toList(),
      initialIndex: 10,
      onApproachChapterEnd: () async {
        triggerCount++;
      },
    );

    expect(triggerCount, 0);
    session.updateWindow(currentIndex: 15);
    session.updateWindow(currentIndex: 16);
    await Future.delayed(const Duration(milliseconds: 20));
    expect(triggerCount, 1);

    session.dispose();
  });

  test('session isolation: disposing old chapter session never affects new chapter session',
      () async {
    final oldSession = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages.take(5).toList(),
      initialIndex: 0,
    );
    final newSession = ViewerImageSession(
      pipeline: pipeline,
      provider: provider,
      pages: pages.skip(10).take(5).toList(),
      initialIndex: 0,
    );

    await Future.delayed(const Duration(milliseconds: 120));
    expect(newSession.stageOf(0), PageReadyStage.memoryPrimed);

    // Simulates old route's dispose() firing 300ms after pushReplacement
    oldSession.dispose();

    expect(oldSession.isDisposed, isTrue);
    expect(newSession.isDisposed, isFalse);
    expect(newSession.stageOf(0), PageReadyStage.memoryPrimed);
    expect(newSession.memoryPool.isReady(0), isTrue);

    newSession.dispose();
  });
}
