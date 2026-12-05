import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';

enum PreloadPriority {
  immediate, // 立即預載並預熱 GPU
  high,      // 高優先預載並預熱 GPU
  medium,    // 磁碟預載
  low,       // 遠距磁碟預載與後方保留
}

class PreloadTask {
  final int index;
  final String url;
  PreloadPriority priority;
  final CancelToken cancelToken;

  bool isExecuting = false;
  bool isExecutingSpeculative = false;
  bool isCompleted = false;
  bool isCancelled = false;
  int retryCount = 0;
  DateTime? retryAfter;

  bool get isSpeculative =>
      priority == PreloadPriority.medium || priority == PreloadPriority.low;

  PreloadTask({
    required this.index,
    required this.url,
    required this.priority,
  }) : cancelToken = CancelToken();

  void cancel() {
    if (!isCompleted && !isCancelled) {
      isCancelled = true;
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('Preload task cancelled because it moved far out of window');
      }
    }
  }
}

/// 自適應滑動視窗預載排程器：
/// 1. 雙軌併發通道（立即頁不受推測下載阻塞）。
/// 2. 依實測頁高與視窗高度動態計算預熱 / 預載張數，同時適配短切片與超長圖。
/// 3. 失敗自動指數退避重試（最多 2 次）。
/// 4. 接近章節尾端自動觸發一次下一話背景預載。
class ViewerPreloadScheduler {
  final ComicImagePipeline pipeline;
  final int maxConcurrent;
  final int maxSpeculativeConcurrent;
  final int aheadCount;
  final int behindCount;
  final int graceDistance;
  final int maxRetries;
  final List<Duration> retryDelays;

  IComicProvider? _provider;
  List<ComicPage> _pages = const [];
  int _currentIndex = 0;
  double _viewportHeight = 800.0;
  int? _targetDecodeWidth;
  Future<void> Function()? _onApproachChapterEnd;
  bool _nextChapterPreloaded = false;

  final Map<int, PreloadTask> _activeTasks = {};
  final Set<int> _completedIndices = {};
  final Map<int, double> _measuredHeights = {};
  final List<Timer> _retryTimers = [];

  int _runningCount = 0;
  int _runningSpeculativeCount = 0;
  bool _isDisposed = false;

  ViewerPreloadScheduler({
    ComicImagePipeline? pipeline,
    this.maxConcurrent = 6,
    this.maxSpeculativeConcurrent = 3,
    this.aheadCount = 15,
    this.behindCount = 2,
    this.graceDistance = 4,
    this.maxRetries = 2,
    this.retryDelays = const [
      Duration(milliseconds: 600),
      Duration(milliseconds: 1500),
    ],
  }) : pipeline = pipeline ?? ComicImagePipeline.instance;

  /// 目前依實測頁高計算出的 GPU 預熱張數（覆蓋前方約 3.5 屏，範圍 4～12 張）
  int get currentPrimeAheadCount {
    if (_measuredHeights.isEmpty || _viewportHeight <= 0) return 6;
    final avgHeight = _averageMeasuredHeight;
    if (avgHeight <= 0) return 6;
    return ((_viewportHeight * 3.5) / avgHeight).ceil().clamp(4, 12);
  }

  /// 目前依實測頁高計算出的磁碟預載張數（覆蓋前方約 8 屏，範圍 10～24 張）
  int get currentDiskAheadCount {
    if (_measuredHeights.isEmpty || _viewportHeight <= 0) return aheadCount;
    final avgHeight = _averageMeasuredHeight;
    if (avgHeight <= 0) return aheadCount;
    return ((_viewportHeight * 8.0) / avgHeight).ceil().clamp(10, 24);
  }

  double get _averageMeasuredHeight {
    if (_measuredHeights.isEmpty) return 0;
    double sum = 0;
    for (final h in _measuredHeights.values) {
      sum += h;
    }
    return sum / _measuredHeights.length;
  }

  /// 啟動或重新初始化章節預載排程器
  void start({
    required IComicProvider provider,
    required List<ComicPage> pages,
    required int initialIndex,
    double viewportHeight = 800.0,
    int? targetDecodeWidth,
    Future<void> Function()? onApproachChapterEnd,
  }) {
    if (_isDisposed) return;
    _provider = provider;
    _pages = pages;
    _currentIndex = initialIndex;
    _viewportHeight = viewportHeight > 0 ? viewportHeight : 800.0;
    _targetDecodeWidth = targetDecodeWidth;
    _onApproachChapterEnd = onApproachChapterEnd;
    _nextChapterPreloaded = false;

    debugPrint(
        '[ViewerPreloadScheduler] Starting scheduler at index $initialIndex (total ${pages.length} pages, maxConcurrent: $maxConcurrent)');
    updateWindow(currentIndex: initialIndex);
  }

  /// 回報已量測的頁面高度，供動態計算預熱與預載視窗大小
  void reportPageHeight(int index, double height) {
    if (_isDisposed || height <= 0) return;
    final prevPrime = currentPrimeAheadCount;
    _measuredHeights[index] = height;
    if (currentPrimeAheadCount != prevPrime && _provider != null) {
      updateWindow(currentIndex: _currentIndex);
    }
  }

  /// 更新閱讀滑動視窗
  void updateWindow({required int currentIndex}) {
    if (_isDisposed || _provider == null || _pages.isEmpty) return;
    _currentIndex = currentIndex;

    pipeline.evictPinnedHandlesOutside(currentIndex);

    // 接近章節尾端（距離最後一頁 <= 4 頁）時，背景預載下一話
    if (!_nextChapterPreloaded &&
        _onApproachChapterEnd != null &&
        currentIndex >= _pages.length - 5) {
      _nextChapterPreloaded = true;
      _onApproachChapterEnd!().catchError((Object e) {
        debugPrint('[ViewerPreloadScheduler] Next chapter preload error: $e');
      });
    }

    final primeAhead = currentPrimeAheadCount;
    final diskAhead = currentDiskAheadCount;
    final immediateEnd = (primeAhead / 2).ceil().clamp(2, 6);

    final targetIndices = <int, PreloadPriority>{};

    for (int i = 1; i <= immediateEnd; i++) {
      final idx = currentIndex + i;
      if (idx < _pages.length) {
        targetIndices[idx] = PreloadPriority.immediate;
      }
    }

    for (int i = immediateEnd + 1; i <= primeAhead; i++) {
      final idx = currentIndex + i;
      if (idx < _pages.length) {
        targetIndices[idx] = PreloadPriority.high;
      }
    }

    final mediumEnd = (primeAhead + ((diskAhead - primeAhead) ~/ 2));
    for (int i = primeAhead + 1; i <= mediumEnd; i++) {
      final idx = currentIndex + i;
      if (idx < _pages.length) {
        targetIndices[idx] = PreloadPriority.medium;
      }
    }

    for (int i = mediumEnd + 1; i <= diskAhead; i++) {
      final idx = currentIndex + i;
      if (idx < _pages.length) {
        targetIndices[idx] = PreloadPriority.low;
      }
    }

    for (int i = 1; i <= behindCount; i++) {
      final idx = currentIndex - i;
      if (idx >= 0) {
        targetIndices[idx] = PreloadPriority.low;
      }
    }

    // 軟性取消超出視窗且超過寬限距離的任務
    final keysToRemove = <int>[];
    for (final entry in _activeTasks.entries) {
      final idx = entry.key;
      final task = entry.value;

      if (!targetIndices.containsKey(idx)) {
        final distance = (idx - currentIndex).abs();
        if (task.isExecuting) {
          if (distance > graceDistance) {
            task.cancel();
            keysToRemove.add(idx);
          }
        } else {
          task.cancel();
          keysToRemove.add(idx);
        }
      } else {
        final oldPriority = task.priority;
        final newPriority = targetIndices[idx]!;
        if (oldPriority != newPriority) {
          task.priority = newPriority;
          if (task.isExecutingSpeculative && !task.isSpeculative) {
            task.isExecutingSpeculative = false;
            _runningSpeculativeCount--;
          }
        }
      }
    }

    for (final key in keysToRemove) {
      _activeTasks.remove(key);
    }

    for (final entry in targetIndices.entries) {
      final idx = entry.key;
      final priority = entry.value;

      if (_completedIndices.contains(idx)) continue;
      if (_activeTasks.containsKey(idx)) continue;

      _activeTasks[idx] = PreloadTask(
        index: idx,
        url: _pages[idx].imageUrl,
        priority: priority,
      );
    }

    _pump();
  }

  void _pump() {
    if (_isDisposed) return;

    while (_runningCount < maxConcurrent) {
      final nextTask = _getNextPendingTask();
      if (nextTask == null) break;

      if (nextTask.isSpeculative &&
          _runningSpeculativeCount >= maxSpeculativeConcurrent) {
        break;
      }

      _executeTask(nextTask);
    }
  }

  PreloadTask? _getNextPendingTask() {
    final now = DateTime.now();
    final pending = _activeTasks.values
        .where((t) =>
            !t.isExecuting &&
            !t.isCompleted &&
            !t.isCancelled &&
            (t.retryAfter == null || !now.isBefore(t.retryAfter!)))
        .toList();

    if (pending.isEmpty) return null;

    pending.sort((a, b) {
      final pDiff = a.priority.index.compareTo(b.priority.index);
      if (pDiff != 0) return pDiff;

      final distA = (a.index - _currentIndex).abs();
      final distB = (b.index - _currentIndex).abs();
      final dDiff = distA.compareTo(distB);
      if (dDiff != 0) return dDiff;

      final dirA = a.index >= _currentIndex ? 0 : 1;
      final dirB = b.index >= _currentIndex ? 0 : 1;
      return dirA.compareTo(dirB);
    });

    return pending.first;
  }

  Future<void> _executeTask(PreloadTask task) async {
    task.isExecuting = true;
    _runningCount++;
    if (task.isSpeculative) {
      task.isExecutingSpeculative = true;
      _runningSpeculativeCount++;
    }

    final provider = _provider;
    if (provider == null || _isDisposed) {
      _releaseSlot(task);
      return;
    }

    bool scheduledRetry = false;
    try {
      final shouldPrime = task.priority == PreloadPriority.immediate ||
          task.priority == PreloadPriority.high;

      final isCached =
          await pipeline.isCached(providerId: provider.providerId, url: task.url);
      if (isCached) {
        if (shouldPrime) {
          pipeline.primeMemoryCache(
            provider: provider,
            url: task.url,
            targetWidth: _targetDecodeWidth,
            pageIndex: task.index,
          );
        }
        task.isCompleted = true;
        _completedIndices.add(task.index);
        return;
      }

      final sw = Stopwatch()..start();
      await pipeline.preloadImage(
        provider: provider,
        url: task.url,
        cancelToken: task.cancelToken,
        primeMemory: shouldPrime,
        targetWidth: _targetDecodeWidth,
        pageIndex: task.index,
      );
      sw.stop();

      task.isCompleted = true;
      _completedIndices.add(task.index);
      debugPrint(
          '[ViewerPreloadScheduler] Page ${task.index} preloaded in ${sw.elapsedMilliseconds}ms (${task.priority})');
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) {
        // 預期內的取消
      } else if (!_isDisposed &&
          !task.isCancelled &&
          task.retryCount < maxRetries) {
        final delayIndex =
            task.retryCount.clamp(0, retryDelays.length - 1);
        final delay = retryDelays[delayIndex];
        task.retryCount++;
        task.retryAfter = DateTime.now().add(delay);
        scheduledRetry = true;
        debugPrint(
            '[ViewerPreloadScheduler] Page ${task.index} failed ($e), scheduling retry #${task.retryCount} in ${delay.inMilliseconds}ms');
        final timer = Timer(delay, () {
          if (!_isDisposed) _pump();
        });
        _retryTimers.add(timer);
      } else {
        debugPrint(
            '[ViewerPreloadScheduler] Error preloading page ${task.index}: $e');
      }
    } finally {
      _releaseSlot(task);
      if (!scheduledRetry) {
        _activeTasks.remove(task.index);
      }
      _pump();
    }
  }

  void _releaseSlot(PreloadTask task) {
    task.isExecuting = false;
    if (task.isExecutingSpeculative) {
      task.isExecutingSpeculative = false;
      _runningSpeculativeCount--;
    }
    _runningCount--;
  }

  void clear() {
    for (final timer in _retryTimers) {
      timer.cancel();
    }
    _retryTimers.clear();
    for (final task in _activeTasks.values) {
      task.cancel();
    }
    _activeTasks.clear();
    _completedIndices.clear();
    _measuredHeights.clear();
    _runningCount = 0;
    _runningSpeculativeCount = 0;
  }

  void dispose() {
    _isDisposed = true;
    clear();
  }
}
