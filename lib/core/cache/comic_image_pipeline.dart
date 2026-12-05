import 'dart:async';
import 'dart:collection';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/cache/comic_disk_cache_manager.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/widgets/provider_image_provider.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';

/// 漫畫影像載入、去重、快取與 GPU 記憶體預熱的權威管線。
class ComicImagePipeline {
  static ComicImagePipeline? _instance;

  static ComicImagePipeline get instance {
    _instance ??= ComicImagePipeline();
    return _instance!;
  }

  /// 依裝置邏輯寬度與像素密度計算統一的解碼寬度上限，確保預載與 UI 命中同一 ImageCache 鍵。
  static int computeTargetDecodeWidth(
      double logicalWidth, double devicePixelRatio) {
    if (logicalWidth <= 0 || devicePixelRatio <= 0) return 1080;
    return (logicalWidth * devicePixelRatio).round().clamp(480, 1440);
  }

  final IComicCacheManager cacheManager;

  final Map<String, _InFlightDownload> _inFlightDownloads = {};

  /// 短暫記憶體 bytes 緩衝，讓預載下載完的圖片直接進 GPU 解碼而無需重讀磁碟。
  final LinkedHashMap<String, Uint8List> _recentBytesBuffer = LinkedHashMap();
  static const int _maxRecentBytesEntries = 8;

  /// 視窗感知的 GPU 記憶體 Pin 池
  final Map<String, _PinnedMemoryEntry> _pinnedMemoryHandles = {};
  static const int maxPinnedHandles = 12;

  ComicImagePipeline({IComicCacheManager? cacheManager})
      : cacheManager = cacheManager ?? ComicDiskCacheManager.instance;

  String _buildKey(String providerId, String url, CacheCategory category) =>
      '${category.name}:$providerId:$url';

  @visibleForTesting
  int get pinnedHandleCount => _pinnedMemoryHandles.length;

  @visibleForTesting
  bool hasPinnedHandle(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) =>
      _pinnedMemoryHandles.containsKey(_buildKey(providerId, url, category));

  void _putRecentBytes(String key, Uint8List bytes) {
    _recentBytesBuffer.remove(key);
    _recentBytesBuffer[key] = bytes;
    while (_recentBytesBuffer.length > _maxRecentBytesEntries) {
      _recentBytesBuffer.remove(_recentBytesBuffer.keys.first);
    }
  }

  Future<bool> isCached({
    required String providerId,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) {
    final key = _buildKey(providerId, url, category);
    if (_recentBytesBuffer.containsKey(key)) return Future.value(true);
    return cacheManager.isCached(providerId, url, category: category);
  }

  Future<Uint8List?> getCachedBytes({
    required String providerId,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) {
    final key = _buildKey(providerId, url, category);
    final memBytes = _recentBytesBuffer[key];
    if (memBytes != null) return Future.value(memBytes);
    return cacheManager.getCachedBytes(providerId, url, category: category);
  }

  bool isInFlight({
    required String providerId,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) {
    return _inFlightDownloads.containsKey(_buildKey(providerId, url, category));
  }

  Future<Uint8List> getImageBytes({
    required IComicProvider provider,
    required String url,
    CancelToken? cancelToken,
    bool forceNetwork = false,
    CacheCategory category = CacheCategory.page,
  }) async {
    final key = _buildKey(provider.providerId, url, category);

    if (!forceNetwork) {
      final memBytes = _recentBytesBuffer[key];
      if (memBytes != null && memBytes.length >= 100) {
        return memBytes;
      }

      final cached = await cacheManager.getCachedBytes(
        provider.providerId,
        url,
        category: category,
      );
      if (cached != null && cached.length >= 100) {
        return cached;
      }
    }

    var inFlight = _inFlightDownloads[key];
    if (inFlight != null) {
      debugPrint('[ComicImagePipeline] Reusing in-flight request for $url');
      inFlight.registerSubscriber(cancelToken);
      return _awaitInFlight(inFlight, cancelToken, url);
    }

    final internalToken = CancelToken();
    final future = _executeFetch(
      provider: provider,
      url: url,
      cancelToken: internalToken,
      category: category,
    );

    inFlight =
        _InFlightDownload(future: future, internalCancelToken: internalToken);
    inFlight.registerSubscriber(cancelToken);
    _inFlightDownloads[key] = inFlight;

    future.then(
      (_) => _inFlightDownloads.remove(key),
      onError: (_) => _inFlightDownloads.remove(key),
    );

    return _awaitInFlight(inFlight, cancelToken, url);
  }

  Future<Uint8List> _awaitInFlight(
    _InFlightDownload inFlight,
    CancelToken? cancelToken,
    String url,
  ) async {
    if (cancelToken == null) {
      return await inFlight.future;
    }

    if (cancelToken.isCancelled) {
      throw DioException(
        requestOptions: RequestOptions(path: url),
        type: DioExceptionType.cancel,
        error: cancelToken.cancelError,
      );
    }

    final completer = Completer<Uint8List>();
    void onCancel() {
      if (!completer.isCompleted) {
        completer.completeError(
          DioException(
            requestOptions: RequestOptions(path: url),
            type: DioExceptionType.cancel,
            error: cancelToken.cancelError,
          ),
        );
      }
    }

    cancelToken.whenCancel.then((_) => onCancel());

    inFlight.future.then((bytes) {
      if (!completer.isCompleted) completer.complete(bytes);
    }).catchError((Object e, StackTrace st) {
      if (!completer.isCompleted) completer.completeError(e, st);
    });

    return await completer.future;
  }

  Future<Uint8List> _executeFetch({
    required IComicProvider provider,
    required String url,
    CancelToken? cancelToken,
    CacheCategory category = CacheCategory.page,
  }) async {
    final sw = Stopwatch()..start();
    final bytes = await provider.fetchImageBytes(url, cancelToken: cancelToken);
    sw.stop();
    debugPrint(
        '[ComicImagePipeline] Downloaded ${bytes.length} bytes in ${sw.elapsedMilliseconds}ms for $url');

    if (bytes.length >= 100) {
      final key = _buildKey(provider.providerId, url, category);
      _putRecentBytes(key, bytes);
      // 下載與磁碟落盤解耦：不阻塞 UI 立即顯示
      cacheManager
          .putBytes(provider.providerId, url, bytes, category: category)
          .then((_) {}, onError: (Object e) {
        debugPrint('[ComicImagePipeline] Failed to write cache for $url: $e');
      });
    }

    return bytes;
  }

  Future<Uint8List> purgeAndRefetch({
    required IComicProvider provider,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) async {
    debugPrint(
        '[ComicImagePipeline] Purging corrupted cache and refetching fresh bytes for $url');
    _recentBytesBuffer.remove(_buildKey(provider.providerId, url, category));
    try {
      await cacheManager.remove(provider.providerId, url, category: category);
    } catch (e) {
      debugPrint('[ComicImagePipeline] Failed to remove cache for $url: $e');
    }

    return getImageBytes(
      provider: provider,
      url: url,
      forceNetwork: true,
      category: category,
    );
  }

  Future<void> preloadImage({
    required IComicProvider provider,
    required String url,
    CancelToken? cancelToken,
    bool primeMemory = false,
    int? targetWidth,
    int? pageIndex,
    CacheCategory category = CacheCategory.page,
  }) async {
    final bytes = await getImageBytes(
      provider: provider,
      url: url,
      cancelToken: cancelToken,
      category: category,
    );

    if (primeMemory && bytes.isNotEmpty) {
      primeMemoryCache(
        provider: provider,
        url: url,
        targetWidth: targetWidth,
        pageIndex: pageIndex,
        category: category,
      );
    }
  }

  void primeMemoryCache({
    required IComicProvider provider,
    required String url,
    int? targetWidth,
    int? pageIndex,
    CacheCategory category = CacheCategory.page,
  }) {
    final key = _buildKey(provider.providerId, url, category);
    final existing = _pinnedMemoryHandles[key];
    if (existing != null) {
      if (pageIndex != null) existing.pageIndex = pageIndex;
      return;
    }

    try {
      final imageProvider = ProviderImageProvider(
        url,
        provider,
        targetWidth: targetWidth,
        category: category,
        pipeline: this,
      );
      final stream = imageProvider.resolve(ImageConfiguration.empty);

      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (image, synchronousCall) {
          try {
            if (stream.completer != null) {
              final handle = stream.completer!.keepAlive();
              _pinnedMemoryHandles[key] = _PinnedMemoryEntry(
                handle: handle,
                pageIndex: pageIndex,
              );
              if (_pinnedMemoryHandles.length > maxPinnedHandles) {
                evictPinnedHandlesOutside(pageIndex ?? 0);
              }
            }
          } catch (_) {}
          stream.removeListener(listener);
        },
        onError: (dynamic exception, StackTrace? stackTrace) {
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
    } catch (e) {
      debugPrint('[ComicImagePipeline] Memory prime error: $e');
    }
  }

  /// 依目前閱讀頁碼進行視窗感知淘汰：優先釋放「已滑過的遠方舊頁」，保護前方即將閱讀的頁面。
  void evictPinnedHandlesOutside(int currentIndex,
      {int maxPinned = maxPinnedHandles}) {
    if (_pinnedMemoryHandles.length <= maxPinned) return;

    final entries = _pinnedMemoryHandles.entries.toList();
    entries.sort((a, b) {
      final idxA = a.value.pageIndex;
      final idxB = b.value.pageIndex;

      // 無頁碼資訊的優先淘汰
      if (idxA == null && idxB == null) return 0;
      if (idxA == null) return -1;
      if (idxB == null) return 1;

      final behindA = idxA < currentIndex;
      final behindB = idxB < currentIndex;
      // 已滑過的舊頁優先於前方頁面淘汰
      if (behindA != behindB) return behindA ? -1 : 1;

      // 同側則距離越遠越先淘汰
      final distA = (idxA - currentIndex).abs();
      final distB = (idxB - currentIndex).abs();
      return distB.compareTo(distA);
    });

    final toRemoveCount = _pinnedMemoryHandles.length - maxPinned;
    for (int i = 0; i < toRemoveCount; i++) {
      final key = entries[i].key;
      final entry = _pinnedMemoryHandles.remove(key);
      try {
        entry?.handle.dispose();
      } catch (_) {}
    }
  }

  void resetSession() {
    for (final entry in _pinnedMemoryHandles.values) {
      try {
        entry.handle.dispose();
      } catch (_) {}
    }
    _pinnedMemoryHandles.clear();
    _recentBytesBuffer.clear();
    debugPrint(
        '[ComicImagePipeline] Session reset: released all pinned memory handles.');
  }

  void clear() {
    _inFlightDownloads.clear();
    resetSession();
  }
}

class _PinnedMemoryEntry {
  final ImageStreamCompleterHandle handle;
  int? pageIndex;

  _PinnedMemoryEntry({required this.handle, this.pageIndex});
}

class _InFlightDownload {
  final Future<Uint8List> future;
  final CancelToken internalCancelToken;
  int _uncancellableSubscribers = 0;
  final Set<CancelToken> _cancellableSubscribers = {};

  _InFlightDownload({
    required this.future,
    required this.internalCancelToken,
  });

  void registerSubscriber(CancelToken? token) {
    if (token == null) {
      _uncancellableSubscribers++;
    } else {
      _cancellableSubscribers.add(token);
      token.whenCancel.then((_) => _onSubscriberCancelled(token));
    }
  }

  void _onSubscriberCancelled(CancelToken token) {
    _cancellableSubscribers.remove(token);
    if (_uncancellableSubscribers == 0 && _cancellableSubscribers.isEmpty) {
      if (!internalCancelToken.isCancelled) {
        internalCancelToken.cancel('All subscribers cancelled');
      }
    }
  }
}

final comicImagePipelineProvider = Provider<ComicImagePipeline>((ref) {
  final cacheManager = ref.watch(comicCacheManagerProvider);
  return ComicImagePipeline(cacheManager: cacheManager);
});
