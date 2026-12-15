import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';

typedef ImageCodecDecoder = Future<ui.Codec> Function(
  Uint8List bytes,
  int? targetWidth,
);

/// 單一章節專屬的 GPU 影像解碼池。
///
/// 職責：
/// 1. 獨立於 Flutter 全域 `ImageCache`，管理本章節所有已解碼的 [ImageStreamCompleter] 與 `keepAlive` 句柄。
/// 2. 依「真實閱讀頁碼 `_currentIndex`」進行視窗感知淘汰（先淘汰失敗項，再淘汰已滑過的後方遠頁，嚴格保護前方頁面）。
/// 3. 解碼失敗自動委派 [ComicImagePipeline.purgeAndRefetch] 自癒重試一次。
/// 4. 記錄已解碼頁面的真實長寬比（`height / width`），供捲動容器提前消除佔位跳動。
/// 5. 隨章節銷毀完整釋放本實例資源，徹底消除跨章節單例競態。
class ViewerMemoryPool {
  final ComicImagePipeline pipeline;
  final IComicProvider provider;
  final ImageCodecDecoder _decodeBytes;
  final void Function(int pageIndex)? onPrimed;
  final void Function(int pageIndex)? onEvicted;
  final void Function(int pageIndex, double aspectRatio)? onAspectRatioKnown;

  final Map<int, _MemoryPoolEntry> _entries = {};
  final Map<int, double> _knownAspectRatios = {};

  int _currentIndex;
  int _maxEntries;
  int? _targetDecodeWidth;
  bool _isDisposed = false;

  ViewerMemoryPool({
    required this.pipeline,
    required this.provider,
    int initialIndex = 0,
    int maxEntries = 12,
    int? targetDecodeWidth,
    ImageCodecDecoder? decodeBytes,
    this.onPrimed,
    this.onEvicted,
    this.onAspectRatioKnown,
  })  : _currentIndex = initialIndex,
        _maxEntries = maxEntries < 1 ? 1 : maxEntries,
        _targetDecodeWidth =
            (targetDecodeWidth != null && targetDecodeWidth > 0)
                ? targetDecodeWidth
                : null,
        _decodeBytes = decodeBytes ?? _defaultDecodeBytes;

  int get currentIndex => _currentIndex;
  int get maxEntries => _maxEntries;
  int? get targetDecodeWidth => _targetDecodeWidth;
  int get entryCount => _entries.length;
  bool get isDisposed => _isDisposed;

  bool hasEntry(int pageIndex) {
    final entry = _entries[pageIndex];
    return entry != null && !entry.hasFailed;
  }

  bool isReady(int pageIndex) {
    final entry = _entries[pageIndex];
    return entry != null && entry.isReady && !entry.hasFailed;
  }

  /// 回傳已解碼頁面的 `height / width` 比例（尚未解碼則為 `null`）。
  double? getKnownAspectRatio(int pageIndex) => _knownAspectRatios[pageIndex];

  /// 更新目前閱讀頁碼與建議池容量，並立即執行視窗感知淘汰。
  void updateWindow({
    required int currentIndex,
    int? maxEntries,
  }) {
    if (_isDisposed) return;
    _currentIndex = currentIndex;
    if (maxEntries != null && maxEntries >= 1) {
      _maxEntries = maxEntries;
    }
    _evictIfNeeded();
  }

  /// 裝置旋轉或視窗縮放導致解碼寬度變更時，淘汰舊寬度的解碼結果。
  /// 若寬度確實變更則回傳 `true`。
  bool updateTargetDecodeWidth(int? newWidth) {
    if (_isDisposed || _targetDecodeWidth == newWidth) return false;
    _targetDecodeWidth = newWidth;

    final staleKeys = _entries.entries
        .where((e) => e.value.targetWidth != newWidth)
        .map((e) => e.key)
        .toList();

    for (final pageIndex in staleKeys) {
      final removed = _entries.remove(pageIndex);
      removed?.disposeHandle();
      onEvicted?.call(pageIndex);
    }
    return true;
  }

  /// 取得或建立指定頁面的 [ImageStreamCompleter]（供 UI 直接訂閱渲染）。
  /// 若該頁已預熱完成，訂閱者會在 `addListener` 當下同步收到首幀。
  ImageStreamCompleter acquireCompleter({
    required int pageIndex,
    required String url,
    Uint8List? preloadedBytes,
  }) {
    final existing = _entries[pageIndex];
    if (existing != null &&
        !existing.hasFailed &&
        existing.targetWidth == _targetDecodeWidth) {
      return existing.completer;
    }

    return _createEntry(
      pageIndex: pageIndex,
      url: url,
      preloadedBytes: preloadedBytes,
    ).completer;
  }

  /// 預熱指定頁面並等待首幀解碼完成（若已就緒或解碼中則複用同一任務）。
  Future<void> primePage({
    required int pageIndex,
    required String url,
    Uint8List? preloadedBytes,
  }) {
    if (_isDisposed) return Future.value();

    final existing = _entries[pageIndex];
    if (existing != null &&
        !existing.hasFailed &&
        existing.targetWidth == _targetDecodeWidth) {
      return existing.readyFuture;
    }

    final entry = _createEntry(
      pageIndex: pageIndex,
      url: url,
      preloadedBytes: preloadedBytes,
    );
    return entry.readyFuture;
  }

  /// 清除失敗或過舊的快取項目並重新建立 [ImageStreamCompleter]。
  ImageStreamCompleter retryPage({
    required int pageIndex,
    required String url,
  }) {
    final old = _entries.remove(pageIndex);
    old?.disposeHandle();
    return _createEntry(
      pageIndex: pageIndex,
      url: url,
      forceNetwork: true,
    ).completer;
  }

  _MemoryPoolEntry _createEntry({
    required int pageIndex,
    required String url,
    Uint8List? preloadedBytes,
    bool forceNetwork = false,
  }) {
    final old = _entries.remove(pageIndex);
    old?.disposeHandle();

    final widthSnapshot = _targetDecodeWidth;
    final completer = MultiFrameImageStreamCompleter(
      codec: _decodeWithRecovery(
        url: url,
        targetWidth: widthSnapshot,
        preloadedBytes: preloadedBytes,
        forceNetwork: forceNetwork,
      ),
      scale: 1.0,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<int>('Page index', pageIndex),
        DiagnosticsProperty<String>('Image url', url),
      ],
    );

    final handle = completer.keepAlive();
    final entry = _MemoryPoolEntry(
      pageIndex: pageIndex,
      url: url,
      targetWidth: widthSnapshot,
      completer: completer,
      keepAliveHandle: handle,
    );

    late final ImageStreamListener internalListener;
    internalListener = ImageStreamListener(
      (ImageInfo imageInfo, bool synchronousCall) {
        try {
          final img = imageInfo.image;
          if (img.width > 0 && img.height > 0) {
            final ratio = img.height / img.width;
            _knownAspectRatios[pageIndex] = ratio;
            if (!_isDisposed) {
              onAspectRatioKnown?.call(pageIndex, ratio);
            }
          }
        } finally {
          imageInfo.dispose();
        }
        entry.markReady();
        if (!_isDisposed && identical(_entries[pageIndex], entry)) {
          onPrimed?.call(pageIndex);
        }
        completer.removeListener(internalListener);
      },
      onError: (Object error, StackTrace? stackTrace) {
        entry.markFailed(error, stackTrace);
        completer.removeListener(internalListener);
      },
    );
    completer.addListener(internalListener);

    _entries[pageIndex] = entry;
    _evictIfNeeded(protectedIndex: pageIndex);
    return entry;
  }

  Future<ui.Codec> _decodeWithRecovery({
    required String url,
    required int? targetWidth,
    Uint8List? preloadedBytes,
    bool forceNetwork = false,
  }) async {
    final bytes = preloadedBytes ??
        await pipeline.getImageBytes(
          provider: provider,
          url: url,
          forceNetwork: forceNetwork,
          category: CacheCategory.page,
        );

    try {
      return await _decodeBytes(bytes, targetWidth);
    } catch (_) {
      if (_isDisposed) rethrow;
      final freshBytes = await pipeline.purgeAndRefetch(
        provider: provider,
        url: url,
        category: CacheCategory.page,
      );
      return await _decodeBytes(freshBytes, targetWidth);
    }
  }

  void _evictIfNeeded({int? protectedIndex}) {
    if (_entries.length <= _maxEntries) return;

    final candidates = _entries.values
        .where((e) =>
            e.pageIndex != protectedIndex && e.pageIndex != _currentIndex)
        .toList();

    candidates.sort((a, b) {
      // 1. 失敗項目最優先淘汰
      if (a.hasFailed != b.hasFailed) return a.hasFailed ? -1 : 1;

      // 2. 已滑過的舊頁優先於前方頁面淘汰
      final behindA = a.pageIndex < _currentIndex;
      final behindB = b.pageIndex < _currentIndex;
      if (behindA != behindB) return behindA ? -1 : 1;

      // 3. 同側則距離 _currentIndex 越遠越先淘汰
      final distA = (a.pageIndex - _currentIndex).abs();
      final distB = (b.pageIndex - _currentIndex).abs();
      return distB.compareTo(distA);
    });

    final toRemoveCount = _entries.length - _maxEntries;
    for (int i = 0; i < toRemoveCount && i < candidates.length; i++) {
      final victim = candidates[i];
      final removed = _entries.remove(victim.pageIndex);
      if (removed != null) {
        removed.disposeHandle();
        onEvicted?.call(victim.pageIndex);
      }
    }
  }

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    for (final entry in _entries.values) {
      entry.disposeHandle();
    }
    _entries.clear();
  }

  static Future<ui.Codec> _defaultDecodeBytes(
    Uint8List bytes,
    int? targetWidth,
  ) async {
    final ui.TargetImageSizeCallback? targetSizeCallback = targetWidth != null
        ? (int intrinsicWidth, int intrinsicHeight) {
            if (intrinsicWidth <= targetWidth || targetWidth <= 0) {
              return ui.TargetImageSize(
                width: intrinsicWidth,
                height: intrinsicHeight,
              );
            }
            return ui.TargetImageSize(width: targetWidth);
          }
        : null;

    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return PaintingBinding.instance.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: targetSizeCallback,
    );
  }
}

class _MemoryPoolEntry {
  final int pageIndex;
  final String url;
  final int? targetWidth;
  final ImageStreamCompleter completer;
  final ImageStreamCompleterHandle keepAliveHandle;
  final Completer<void> _readyCompleter = Completer<void>();

  bool isReady = false;
  bool hasFailed = false;
  bool _handleDisposed = false;

  _MemoryPoolEntry({
    required this.pageIndex,
    required this.url,
    required this.targetWidth,
    required this.completer,
    required this.keepAliveHandle,
  });

  Future<void> get readyFuture => _readyCompleter.future;

  void markReady() {
    isReady = true;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
    }
  }

  void markFailed(Object error, StackTrace? stackTrace) {
    hasFailed = true;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.completeError(error, stackTrace);
    }
  }

  void disposeHandle() {
    if (_handleDisposed) return;
    _handleDisposed = true;
    try {
      keepAliveHandle.dispose();
    } catch (_) {}
  }
}
