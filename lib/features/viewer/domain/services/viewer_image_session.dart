import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/viewer/domain/services/preload_window_policy.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_memory_pool.dart';

/// 閱讀器 UI 元件依賴的窄介面，解耦 Tile 渲染與底層排程細節。
abstract class ViewerPageImageLoader {
  /// 訂閱指定頁面的 [ImageStreamCompleter]；若已預熱完成則同步出圖。
  ImageStreamCompleter watchPage(int index);

  /// 清除失敗狀態並立即重新下載解碼指定頁面。
  ImageStreamCompleter retryPage(int index);

  /// 若該頁已提前解碼，回傳真實高寬比（`height / width`），供捲動容器提前估算頁高。
  double? getKnownAspectRatio(int index);
}

/// 單一章節的影像預載與渲染協調 Session。
///
/// 特色：
/// 1. 嚴格區分兩階段就緒狀態（`none -> diskCached -> memoryPrimed`），
///    遠距磁碟下載完畢後，進入前方預熱視窗仍會確實觸發 GPU 解碼。
/// 2. 網路下載（雙軌併發）與 GPU 解碼（獨立併發上限）分離排程，避免滑動掉幀。
/// 3. 持有章節獨立 [ViewerMemoryPool]，銷毀時零跨章節副作用。
class ViewerImageSession implements ViewerPageImageLoader {
  final ComicImagePipeline pipeline;
  final IComicProvider provider;
  final List<ComicPage> pages;
  final PreloadWindowPolicy policy;
  final int maxNetworkConcurrent;
  final int maxSpeculativeConcurrent;
  final int maxDecodeConcurrent;
  final int graceDistance;
  final int maxRetries;
  final List<Duration> retryDelays;
  final Future<void> Function()? onApproachChapterEnd;

  late final ViewerMemoryPool _memoryPool;

  final Map<int, PageReadyStage> _pageStages = {};
  final Map<int, _DownloadTask> _downloadTasks = {};
  final Map<int, _PrimeTask> _primeTasks = {};
  final Map<int, double> _measuredHeights = {};
  final Set<Timer> _retryTimers = {};

  int _currentIndex;
  double _viewportHeight;
  int _runningNetworkCount = 0;
  int _runningSpeculativeCount = 0;
  int _runningDecodeCount = 0;
  bool _nextChapterPreloaded = false;
  bool _isDisposed = false;

  ViewerImageSession({
    required this.pipeline,
    required this.provider,
    required this.pages,
    required int initialIndex,
    double viewportHeight = 800.0,
    int? targetDecodeWidth,
    this.policy = const PreloadWindowPolicy(),
    this.maxNetworkConcurrent = 6,
    this.maxSpeculativeConcurrent = 3,
    this.maxDecodeConcurrent = 3,
    this.graceDistance = 4,
    this.maxRetries = 2,
    this.retryDelays = const [
      Duration(milliseconds: 600),
      Duration(milliseconds: 1500),
    ],
    this.onApproachChapterEnd,
    ImageCodecDecoder? decodeBytes,
  })  : _currentIndex = pages.isEmpty ? 0 : initialIndex.clamp(0, pages.length - 1),
        _viewportHeight = viewportHeight > 0 ? viewportHeight : 800.0 {
    final initialPlan = _buildCurrentPlan();
    _memoryPool = ViewerMemoryPool(
      pipeline: pipeline,
      provider: provider,
      initialIndex: _currentIndex,
      maxEntries: initialPlan.recommendedMemoryPoolCapacity,
      targetDecodeWidth: targetDecodeWidth,
      decodeBytes: decodeBytes,
      onPrimed: _handlePagePrimed,
      onEvicted: _handlePageEvicted,
    );

    if (pages.isNotEmpty) {
      debugPrint(
          '[ViewerImageSession] Started at index $_currentIndex (total ${pages.length} pages)');
      updateWindow(currentIndex: _currentIndex);
    }
  }

  int get currentIndex => _currentIndex;
  bool get isDisposed => _isDisposed;
  ViewerMemoryPool get memoryPool => _memoryPool;

  PageReadyStage stageOf(int index) => _pageStages[index] ?? PageReadyStage.none;

  int get currentPrimeAheadCount => policy.computePrimeAheadCount(
        viewportHeight: _viewportHeight,
        averagePageHeight: _averageMeasuredHeight,
      );

  int get currentDiskAheadCount => policy.computeDiskAheadCount(
        viewportHeight: _viewportHeight,
        averagePageHeight: _averageMeasuredHeight,
      );

  double? get _averageMeasuredHeight {
    if (_measuredHeights.isEmpty) return null;
    double sum = 0;
    for (final h in _measuredHeights.values) {
      sum += h;
    }
    return sum / _measuredHeights.length;
  }

  PreloadWindowPlan _buildCurrentPlan() {
    return policy.buildPlan(
      currentIndex: _currentIndex,
      totalPages: pages.length,
      viewportHeight: _viewportHeight,
      averagePageHeight: _averageMeasuredHeight,
    );
  }

  void _handlePagePrimed(int pageIndex) {
    if (_isDisposed) return;
    _pageStages[pageIndex] = PageReadyStage.memoryPrimed;
  }

  void _handlePageEvicted(int pageIndex) {
    if (_isDisposed) return;
    if (_pageStages[pageIndex] == PageReadyStage.memoryPrimed) {
      _pageStages[pageIndex] = PageReadyStage.diskCached;
    }
  }

  /// 回報已量測的頁面高度，供動態視窗調整預熱與磁碟預載範圍。
  void reportPageHeight(int index, double height) {
    if (_isDisposed || height <= 0) return;
    final prevPrime = currentPrimeAheadCount;
    final prevDisk = currentDiskAheadCount;
    _measuredHeights[index] = height;
    if (currentPrimeAheadCount != prevPrime ||
        currentDiskAheadCount != prevDisk) {
      updateWindow(currentIndex: _currentIndex);
    }
  }

  /// 同步視窗尺寸或裝置解碼寬度變更（例如旋轉螢幕、分割視窗）。
  void updateViewportMetrics({
    required double viewportHeight,
    int? targetDecodeWidth,
  }) {
    if (_isDisposed) return;
    bool changed = false;
    if (viewportHeight > 0 && (viewportHeight - _viewportHeight).abs() > 1.0) {
      _viewportHeight = viewportHeight;
      changed = true;
    }
    if (_memoryPool.updateTargetDecodeWidth(targetDecodeWidth)) {
      changed = true;
    }
    if (changed) {
      updateWindow(currentIndex: _currentIndex);
    }
  }

  /// 隨閱讀頁碼推進更新滑動視窗。
  void updateWindow({required int currentIndex}) {
    if (_isDisposed || pages.isEmpty) return;
    _currentIndex = currentIndex.clamp(0, pages.length - 1);

    final plan = _buildCurrentPlan();
    _memoryPool.updateWindow(
      currentIndex: _currentIndex,
      maxEntries: plan.recommendedMemoryPoolCapacity,
    );

    // 接近章節尾端（距離最後一頁 <= 4 頁）時，背景預載下一話
    if (!_nextChapterPreloaded &&
        onApproachChapterEnd != null &&
        _currentIndex >= pages.length - 5) {
      _nextChapterPreloaded = true;
      onApproachChapterEnd!().catchError((Object e) {
        debugPrint('[ViewerImageSession] Next chapter preload error: $e');
      });
    }

    _reconcileDownloadTasks(plan);
    _reconcilePrimeTasks(plan);
    _pumpDownloads();
    _pumpPrimes();
  }

  void _reconcileDownloadTasks(PreloadWindowPlan plan) {
    final keysToRemove = <int>[];
    for (final entry in _downloadTasks.entries) {
      final idx = entry.key;
      final task = entry.value;
      final target = plan.targets[idx];

      if (target == null) {
        final distance = (idx - _currentIndex).abs();
        if (!task.isExecuting || distance > graceDistance) {
          task.cancel();
          keysToRemove.add(idx);
        }
      } else {
        final wasSpeculative = task.isExecutingSpeculative;
        task.priority = target.priority;
        task.targetStage = target.targetStage;
        if (wasSpeculative && !task.isSpeculative) {
          task.isExecutingSpeculative = false;
          _runningSpeculativeCount--;
        }
      }
    }
    for (final key in keysToRemove) {
      _downloadTasks.remove(key);
    }

    for (final target in plan.targets.values) {
      final idx = target.index;
      if (stageOf(idx) != PageReadyStage.none) continue;
      if (_downloadTasks.containsKey(idx)) continue;

      _downloadTasks[idx] = _DownloadTask(
        index: idx,
        url: pages[idx].imageUrl,
        priority: target.priority,
        targetStage: target.targetStage,
      );
    }
  }

  void _reconcilePrimeTasks(PreloadWindowPlan plan) {
    final keysToRemove = <int>[];
    for (final entry in _primeTasks.entries) {
      final idx = entry.key;
      final task = entry.value;
      final target = plan.targets[idx];

      if (target == null || !target.requiresMemoryPrime) {
        if (!task.isExecuting) {
          keysToRemove.add(idx);
        }
      } else {
        task.priority = target.priority;
      }
    }
    for (final key in keysToRemove) {
      _primeTasks.remove(key);
    }

    for (final target in plan.targets.values) {
      if (!target.requiresMemoryPrime) continue;
      final idx = target.index;
      if (stageOf(idx) == PageReadyStage.diskCached &&
          !_memoryPool.isReady(idx) &&
          !_primeTasks.containsKey(idx)) {
        _primeTasks[idx] = _PrimeTask(
          index: idx,
          url: pages[idx].imageUrl,
          priority: target.priority,
        );
      }
    }
  }

  void _pumpDownloads() {
    if (_isDisposed) return;

    while (_runningNetworkCount < maxNetworkConcurrent) {
      final nextTask = _getNextPendingDownload();
      if (nextTask == null) break;

      if (nextTask.isSpeculative &&
          _runningSpeculativeCount >= maxSpeculativeConcurrent) {
        break;
      }

      _executeDownloadTask(nextTask);
    }
  }

  _DownloadTask? _getNextPendingDownload() {
    final now = DateTime.now();
    final pending = _downloadTasks.values
        .where((t) =>
            !t.isExecuting &&
            !t.isCompleted &&
            !t.isCancelled &&
            (t.retryAfter == null || !now.isBefore(t.retryAfter!)))
        .toList();

    if (pending.isEmpty) return null;

    pending.sort((a, b) => _compareTaskOrder(
          a.priority,
          a.index,
          b.priority,
          b.index,
        ));
    return pending.first;
  }

  Future<void> _executeDownloadTask(_DownloadTask task) async {
    task.isExecuting = true;
    _runningNetworkCount++;
    if (task.isSpeculative) {
      task.isExecutingSpeculative = true;
      _runningSpeculativeCount++;
    }

    bool scheduledRetry = false;
    try {
      final isCached = await pipeline.isCached(
        providerId: provider.providerId,
        url: task.url,
      );
      if (_isDisposed || task.isCancelled) return;

      if (isCached) {
        if (stageOf(task.index) == PageReadyStage.none) {
          _pageStages[task.index] = PageReadyStage.diskCached;
        }
        task.isCompleted = true;
        if (task.targetStage == PageReadyStage.memoryPrimed &&
            !_memoryPool.isReady(task.index)) {
          _enqueuePrimeTask(
            index: task.index,
            url: task.url,
            priority: task.priority,
          );
        }
        return;
      }

      final sw = Stopwatch()..start();
      final bytes = await pipeline.getImageBytes(
        provider: provider,
        url: task.url,
        cancelToken: task.cancelToken,
      );
      sw.stop();

      if (_isDisposed || task.isCancelled) return;

      if (stageOf(task.index) == PageReadyStage.none) {
        _pageStages[task.index] = PageReadyStage.diskCached;
      }
      task.isCompleted = true;

      debugPrint(
          '[ViewerImageSession] Page ${task.index} downloaded in ${sw.elapsedMilliseconds}ms (${task.priority}, target=${task.targetStage.name})');

      // 下載完成時重新檢查最新的 targetStage（完美支援下載中途被升權為 memoryPrimed）
      if (task.targetStage == PageReadyStage.memoryPrimed &&
          !_memoryPool.isReady(task.index)) {
        _enqueuePrimeTask(
          index: task.index,
          url: task.url,
          priority: task.priority,
          preloadedBytes: bytes,
        );
      }
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) {
        // 預期內的取消
      } else if (!_isDisposed &&
          !task.isCancelled &&
          task.retryCount < maxRetries) {
        final delayIndex = task.retryCount.clamp(0, retryDelays.length - 1);
        final delay = retryDelays[delayIndex];
        task.retryCount++;
        task.retryAfter = DateTime.now().add(delay);
        scheduledRetry = true;
        debugPrint(
            '[ViewerImageSession] Page ${task.index} failed ($e), retry #${task.retryCount} in ${delay.inMilliseconds}ms');
        late final Timer timer;
        timer = Timer(delay, () {
          _retryTimers.remove(timer);
          if (!_isDisposed) _pumpDownloads();
        });
        _retryTimers.add(timer);
      } else {
        debugPrint(
            '[ViewerImageSession] Error downloading page ${task.index}: $e');
      }
    } finally {
      _releaseNetworkSlot(task);
      if (!scheduledRetry && identical(_downloadTasks[task.index], task)) {
        _downloadTasks.remove(task.index);
      }
      _pumpDownloads();
      _pumpPrimes();
    }
  }

  void _releaseNetworkSlot(_DownloadTask task) {
    task.isExecuting = false;
    if (task.isExecutingSpeculative) {
      task.isExecutingSpeculative = false;
      _runningSpeculativeCount--;
    }
    _runningNetworkCount--;
  }

  void _enqueuePrimeTask({
    required int index,
    required String url,
    required PreloadPriority priority,
    Uint8List? preloadedBytes,
  }) {
    if (_isDisposed) return;
    final existing = _primeTasks[index];
    if (existing != null) {
      if (priority.index < existing.priority.index) {
        existing.priority = priority;
      }
      existing.preloadedBytes ??= preloadedBytes;
      return;
    }
    _primeTasks[index] = _PrimeTask(
      index: index,
      url: url,
      priority: priority,
      preloadedBytes: preloadedBytes,
    );
  }

  void _pumpPrimes() {
    if (_isDisposed) return;

    while (_runningDecodeCount < maxDecodeConcurrent) {
      final nextTask = _getNextPendingPrime();
      if (nextTask == null) break;
      _executePrimeTask(nextTask);
    }
  }

  _PrimeTask? _getNextPendingPrime() {
    final pending = _primeTasks.values.where((t) => !t.isExecuting).toList();
    if (pending.isEmpty) return null;

    pending.sort((a, b) => _compareTaskOrder(
          a.priority,
          a.index,
          b.priority,
          b.index,
        ));
    return pending.first;
  }

  Future<void> _executePrimeTask(_PrimeTask task) async {
    task.isExecuting = true;
    _runningDecodeCount++;
    try {
      await _memoryPool.primePage(
        pageIndex: task.index,
        url: task.url,
        preloadedBytes: task.preloadedBytes,
      );
    } catch (e) {
      debugPrint(
          '[ViewerImageSession] Error priming page ${task.index}: $e');
    } finally {
      task.isExecuting = false;
      _runningDecodeCount--;
      if (identical(_primeTasks[task.index], task)) {
        _primeTasks.remove(task.index);
      }
      _pumpPrimes();
    }
  }

  int _compareTaskOrder(
    PreloadPriority priorityA,
    int indexA,
    PreloadPriority priorityB,
    int indexB,
  ) {
    final pDiff = priorityA.index.compareTo(priorityB.index);
    if (pDiff != 0) return pDiff;

    final distA = (indexA - _currentIndex).abs();
    final distB = (indexB - _currentIndex).abs();
    final dDiff = distA.compareTo(distB);
    if (dDiff != 0) return dDiff;

    final dirA = indexA >= _currentIndex ? 0 : 1;
    final dirB = indexB >= _currentIndex ? 0 : 1;
    return dirA.compareTo(dirB);
  }

  @override
  ImageStreamCompleter watchPage(int index) {
    final url = pages[index].imageUrl;
    if (_memoryPool.hasEntry(index)) {
      return _memoryPool.acquireCompleter(pageIndex: index, url: url);
    }

    // 若背景下載佇列裡已有此頁，立即升權為最高優先
    final downloadTask = _downloadTasks[index];
    if (downloadTask != null) {
      downloadTask.priority = PreloadPriority.critical;
      downloadTask.targetStage = PageReadyStage.memoryPrimed;
      if (downloadTask.isExecutingSpeculative) {
        downloadTask.isExecutingSpeculative = false;
        _runningSpeculativeCount--;
      }
    }

    return _memoryPool.acquireCompleter(pageIndex: index, url: url);
  }

  @override
  ImageStreamCompleter retryPage(int index) {
    final url = pages[index].imageUrl;
    _pageStages[index] = PageReadyStage.none;
    _downloadTasks.remove(index)?.cancel();
    _primeTasks.remove(index);
    return _memoryPool.retryPage(pageIndex: index, url: url);
  }

  @override
  double? getKnownAspectRatio(int index) =>
      _memoryPool.getKnownAspectRatio(index);

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    for (final timer in _retryTimers) {
      timer.cancel();
    }
    _retryTimers.clear();
    for (final task in _downloadTasks.values) {
      task.cancel();
    }
    _downloadTasks.clear();
    _primeTasks.clear();
    _memoryPool.dispose();
  }
}

class _DownloadTask {
  final int index;
  final String url;
  PreloadPriority priority;
  PageReadyStage targetStage;
  final CancelToken cancelToken;

  bool isExecuting = false;
  bool isExecutingSpeculative = false;
  bool isCompleted = false;
  bool isCancelled = false;
  int retryCount = 0;
  DateTime? retryAfter;

  bool get isSpeculative => priority.isSpeculative;

  _DownloadTask({
    required this.index,
    required this.url,
    required this.priority,
    required this.targetStage,
  }) : cancelToken = CancelToken();

  void cancel() {
    if (!isCompleted && !isCancelled) {
      isCancelled = true;
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('Download task cancelled out of sliding window');
      }
    }
  }
}

class _PrimeTask {
  final int index;
  final String url;
  PreloadPriority priority;
  Uint8List? preloadedBytes;
  bool isExecuting = false;

  _PrimeTask({
    required this.index,
    required this.url,
    required this.priority,
    this.preloadedBytes,
  });
}
