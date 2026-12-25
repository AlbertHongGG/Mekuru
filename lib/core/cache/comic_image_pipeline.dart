import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/cache/comic_disk_cache_manager.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';

/// App 級漫畫影像原始資料管線。
///
/// 單一職責：
/// 1. 併發請求去重與取消保護（`_InFlightDownload`）。
/// 2. 磁碟快取讀寫協調，以及非同步寫盤期間的暫存一致性（`_pendingDiskWrites`）。
/// 3. 損毀快取清除與重新抓取（`purgeAndRefetch`）。
///
/// 不持有任何章節級 GPU 記憶體狀態（由各章節專屬 `ViewerMemoryPool` 管理）。
class ComicImagePipeline {
  static const int _minValidImageBytes = 100;

  /// 依裝置邏輯寬度與像素密度計算統一的解碼寬度上限。
  static int computeTargetDecodeWidth(
      double logicalWidth, double devicePixelRatio) {
    if (logicalWidth <= 0 || devicePixelRatio <= 0) return 1080;
    return (logicalWidth * devicePixelRatio).round().clamp(480, 1440);
  }

  final IComicCacheManager cacheManager;

  final Map<String, _InFlightDownload> _inFlightDownloads = {};

  /// 僅在非同步磁碟寫入尚未完成前暫存 bytes，寫盤完成即釋放。
  /// 確保下載後立即讀取不會遇到磁碟尚未落盤的競態，且不會因固定容量被遠距下載洗掉。
  final Map<String, Uint8List> _pendingDiskWrites = {};

  ComicImagePipeline({required this.cacheManager});

  String _buildKey(String providerId, String url, CacheCategory category) =>
      '${category.name}:$providerId:$url';

  @visibleForTesting
  int get pendingDiskWriteCount => _pendingDiskWrites.length;

  Future<bool> isCached({
    required String providerId,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) {
    final key = _buildKey(providerId, url, category);
    if (_pendingDiskWrites.containsKey(key)) return Future.value(true);
    return cacheManager.isCached(providerId, url, category: category);
  }

  Future<Uint8List?> getCachedBytes({
    required String providerId,
    required String url,
    CacheCategory category = CacheCategory.page,
  }) {
    final key = _buildKey(providerId, url, category);
    final pendingBytes = _pendingDiskWrites[key];
    if (pendingBytes != null) return Future.value(pendingBytes);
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
    final isLocalOrigin = provider.descriptor.origin == ProviderOrigin.local;

    if (!forceNetwork && !isLocalOrigin) {
      final pendingBytes = _pendingDiskWrites[key];
      if (pendingBytes != null && pendingBytes.length >= _minValidImageBytes) {
        return pendingBytes;
      }

      final cached = await cacheManager.getCachedBytes(
        provider.providerId,
        url,
        category: category,
      );
      if (cached != null && cached.length >= _minValidImageBytes) {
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

    if (provider.descriptor.origin != ProviderOrigin.local &&
        bytes.length >= _minValidImageBytes) {
      final key = _buildKey(provider.providerId, url, category);
      _pendingDiskWrites[key] = bytes;
      cacheManager
          .putBytes(provider.providerId, url, bytes, category: category)
          .then(
        (_) {
          if (identical(_pendingDiskWrites[key], bytes)) {
            _pendingDiskWrites.remove(key);
          }
        },
        onError: (Object e) {
          if (identical(_pendingDiskWrites[key], bytes)) {
            _pendingDiskWrites.remove(key);
          }
          debugPrint('[ComicImagePipeline] Failed to write cache for $url: $e');
        },
      );
    }

    return bytes;
  }

  Future<Uint8List> purgeAndRefetch({
    required IComicProvider provider,
    required String url,
    CancelToken? cancelToken,
    CacheCategory category = CacheCategory.page,
  }) async {
    if (provider.descriptor.origin != ProviderOrigin.local) {
      debugPrint(
          '[ComicImagePipeline] Purging corrupted cache and refetching fresh bytes for $url');
      _pendingDiskWrites.remove(_buildKey(provider.providerId, url, category));
      try {
        await cacheManager.remove(provider.providerId, url, category: category);
      } catch (e) {
        debugPrint('[ComicImagePipeline] Failed to remove cache for $url: $e');
      }
    }

    return getImageBytes(
      provider: provider,
      url: url,
      cancelToken: cancelToken,
      forceNetwork: true,
      category: category,
    );
  }

  void clear() {
    _inFlightDownloads.clear();
    _pendingDiskWrites.clear();
  }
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
