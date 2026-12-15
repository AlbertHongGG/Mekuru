/// 單頁漫畫影像的就緒階段（嚴格遞增）。
enum PageReadyStage {
  /// 尚未下載
  none,

  /// 原始位元組已落盤（磁碟快取就緒），尚未解碼進 GPU
  diskCached,

  /// 已解碼並常駐於章節級 GPU 記憶體池，可於首幀同步渲染
  memoryPrimed,
}

/// 預載排程優先級（數值越小優先度越高）。
enum PreloadPriority {
  /// UI 當下掛載中且急需顯示的頁面（最高優先插隊）
  critical,

  /// 緊鄰當前頁前方的核心頁（立即下載並 GPU 預熱）
  immediate,

  /// 前方預熱視窗內的頁面（高優先下載並 GPU 預熱）
  high,

  /// 中距磁碟預載（推測性下載）
  medium,

  /// 遠距磁碟預載與後方保留頁（推測性下載）
  low;

  bool get isSpeculative =>
      this == PreloadPriority.medium || this == PreloadPriority.low;
}

/// 單一頁面的預載目標規格。
class PagePreloadTarget {
  final int index;
  final PageReadyStage targetStage;
  final PreloadPriority priority;

  const PagePreloadTarget({
    required this.index,
    required this.targetStage,
    required this.priority,
  });

  bool get requiresMemoryPrime => targetStage == PageReadyStage.memoryPrimed;
  bool get isSpeculative => priority.isSpeculative;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PagePreloadTarget &&
        other.index == index &&
        other.targetStage == targetStage &&
        other.priority == priority;
  }

  @override
  int get hashCode => Object.hash(index, targetStage, priority);
}

/// 根據當前閱讀狀態算出的完整滑動視窗預載計畫。
class PreloadWindowPlan {
  final int currentIndex;
  final Map<int, PagePreloadTarget> targets;
  final int primeAheadCount;
  final int diskAheadCount;
  final int behindPrimeCount;

  const PreloadWindowPlan({
    required this.currentIndex,
    required this.targets,
    required this.primeAheadCount,
    required this.diskAheadCount,
    required this.behindPrimeCount,
  });

  /// 建議的章節 GPU 記憶體池容量（涵蓋後方保留 + 當前頁 + 前方預熱區）。
  int get recommendedMemoryPoolCapacity =>
      (behindPrimeCount + 1 + primeAheadCount).clamp(12, 18);
}

/// 無副作用的純領域策略：依視窗高度與實測平均頁高動態決定預熱與預載視窗。
class PreloadWindowPolicy {
  final int defaultPrimeAhead;
  final int minPrimeAhead;
  final int maxPrimeAhead;
  final double primeAheadViewports;

  final int defaultDiskAhead;
  final int minDiskAhead;
  final int maxDiskAhead;
  final double diskAheadViewports;

  final int behindPrimeCount;
  final int behindDiskCount;

  const PreloadWindowPolicy({
    this.defaultPrimeAhead = 6,
    this.minPrimeAhead = 4,
    this.maxPrimeAhead = 12,
    this.primeAheadViewports = 3.5,
    this.defaultDiskAhead = 15,
    this.minDiskAhead = 10,
    this.maxDiskAhead = 24,
    this.diskAheadViewports = 8.0,
    this.behindPrimeCount = 2,
    this.behindDiskCount = 2,
  });

  /// 計算前方 GPU 預熱張數（預設覆蓋前方約 3.5 屏）。
  int computePrimeAheadCount({
    required double viewportHeight,
    double? averagePageHeight,
  }) {
    if (viewportHeight <= 0 ||
        averagePageHeight == null ||
        averagePageHeight <= 0) {
      return defaultPrimeAhead;
    }
    return ((viewportHeight * primeAheadViewports) / averagePageHeight)
        .ceil()
        .clamp(minPrimeAhead, maxPrimeAhead);
  }

  /// 計算前方磁碟預載張數（預設覆蓋前方約 8 屏）。
  int computeDiskAheadCount({
    required double viewportHeight,
    double? averagePageHeight,
  }) {
    if (viewportHeight <= 0 ||
        averagePageHeight == null ||
        averagePageHeight <= 0) {
      return defaultDiskAhead;
    }
    return ((viewportHeight * diskAheadViewports) / averagePageHeight)
        .ceil()
        .clamp(minDiskAhead, maxDiskAhead);
  }

  /// 建立指定頁碼與視窗條件下的預載目標計畫。
  PreloadWindowPlan buildPlan({
    required int currentIndex,
    required int totalPages,
    required double viewportHeight,
    double? averagePageHeight,
  }) {
    final primeAhead = computePrimeAheadCount(
      viewportHeight: viewportHeight,
      averagePageHeight: averagePageHeight,
    );
    final rawDiskAhead = computeDiskAheadCount(
      viewportHeight: viewportHeight,
      averagePageHeight: averagePageHeight,
    );
    final diskAhead = rawDiskAhead < primeAhead ? primeAhead : rawDiskAhead;

    if (totalPages <= 0) {
      return PreloadWindowPlan(
        currentIndex: 0,
        targets: const {},
        primeAheadCount: primeAhead,
        diskAheadCount: diskAhead,
        behindPrimeCount: behindPrimeCount,
      );
    }

    final clampedIndex = currentIndex.clamp(0, totalPages - 1);
    final immediateEnd = (primeAhead / 2).ceil().clamp(2, 6);
    final mediumEnd = primeAhead + ((diskAhead - primeAhead) ~/ 2);
    final targets = <int, PagePreloadTarget>{};

    // 當前頁本身：確保已就緒於記憶體池
    targets[clampedIndex] = PagePreloadTarget(
      index: clampedIndex,
      targetStage: PageReadyStage.memoryPrimed,
      priority: PreloadPriority.critical,
    );

    // 前方立即預熱區
    for (int i = 1; i <= immediateEnd; i++) {
      final idx = clampedIndex + i;
      if (idx >= totalPages) break;
      targets[idx] = PagePreloadTarget(
        index: idx,
        targetStage: PageReadyStage.memoryPrimed,
        priority: PreloadPriority.immediate,
      );
    }

    // 前方高優先預熱區
    for (int i = immediateEnd + 1; i <= primeAhead; i++) {
      final idx = clampedIndex + i;
      if (idx >= totalPages) break;
      targets[idx] = PagePreloadTarget(
        index: idx,
        targetStage: PageReadyStage.memoryPrimed,
        priority: PreloadPriority.high,
      );
    }

    // 前方中距磁碟預載區
    for (int i = primeAhead + 1; i <= mediumEnd; i++) {
      final idx = clampedIndex + i;
      if (idx >= totalPages) break;
      targets[idx] = PagePreloadTarget(
        index: idx,
        targetStage: PageReadyStage.diskCached,
        priority: PreloadPriority.medium,
      );
    }

    // 前方遠距磁碟預載區
    for (int i = mediumEnd + 1; i <= diskAhead; i++) {
      final idx = clampedIndex + i;
      if (idx >= totalPages) break;
      targets[idx] = PagePreloadTarget(
        index: idx,
        targetStage: PageReadyStage.diskCached,
        priority: PreloadPriority.low,
      );
    }

    // 後方保留區（低優先度不搶前方頻寬，近處保留記憶體預熱方便微幅回滑）
    final maxBehind =
        behindDiskCount > behindPrimeCount ? behindDiskCount : behindPrimeCount;
    for (int i = 1; i <= maxBehind; i++) {
      final idx = clampedIndex - i;
      if (idx < 0) break;
      targets[idx] = PagePreloadTarget(
        index: idx,
        targetStage: i <= behindPrimeCount
            ? PageReadyStage.memoryPrimed
            : PageReadyStage.diskCached,
        priority: PreloadPriority.low,
      );
    }

    return PreloadWindowPlan(
      currentIndex: clampedIndex,
      targets: targets,
      primeAheadCount: primeAhead,
      diskAheadCount: diskAhead,
      behindPrimeCount: behindPrimeCount,
    );
  }
}
