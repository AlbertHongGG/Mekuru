import 'package:flutter/foundation.dart';

/// 視口預載判斷所需的純幾何與內容快照（嚴格排除頁尾 Footer 高度）。
@immutable
class ViewportPrefetchMetrics {
  /// 目前可視區域高度（px）
  final double viewportHeight;

  /// 目前捲動位置（px）
  final double scrollOffset;

  /// 真實內容區域總高度（px），不包含 Footer 高度
  final double contentExtent;

  /// 單列卡片步距（卡片高度 + 垂直間距，px）
  final double rowStride;

  /// 目前已呈現的真實項目總數
  final int itemCount;

  const ViewportPrefetchMetrics({
    required this.viewportHeight,
    required this.scrollOffset,
    required this.contentExtent,
    required this.rowStride,
    required this.itemCount,
  });
}

/// 觸發預載的原因分類。
enum PrefetchTriggerReason {
  /// 目前緩衝充足，無需觸發
  none,

  /// 內容總高不足以填滿可視區＋預載緩衝區（例如篩選後剩餘過少或寬螢幕首頁不足）
  underflow,

  /// 捲動位置已進入真實內容尾端前的提前緩衝區
  lookahead,
}

/// 預載策略評估結果。
@immutable
class PrefetchDecision {
  final bool shouldPrefetch;
  final PrefetchTriggerReason reason;
  final double remainingContentExtent;
  final double triggerThreshold;

  const PrefetchDecision({
    required this.shouldPrefetch,
    required this.reason,
    required this.remainingContentExtent,
    required this.triggerThreshold,
  });

  const PrefetchDecision.none({
    this.remainingContentExtent = 0.0,
    this.triggerThreshold = 0.0,
  })  : shouldPrefetch = false,
        reason = PrefetchTriggerReason.none;
}

/// 無副作用純領域預載策略：依可視區高度與列步距決定是否提前預載下一頁。
///
/// 特色：
/// 1. 僅基於「真實內容高度」判斷，徹底杜絕頁尾元件高度干擾觸發時機。
/// 2. 同時覆蓋「視窗未填滿自動補頁（Underflow）」與「捲動提前預載（Lookahead）」。
@immutable
class PrefetchPolicy {
  /// 在視窗下方需永遠保持的預載緩衝屏數（預設 1.5 屏）。
  final double prefetchViewportRatio;

  /// 至少提前預載的列數下限（預設 3 列）。
  final int minPrefetchRows;

  const PrefetchPolicy({
    this.prefetchViewportRatio = 1.5,
    this.minPrefetchRows = 3,
  })  : assert(prefetchViewportRatio >= 0),
        assert(minPrefetchRows >= 0);

  /// 計算當前條件下的觸發距離門檻（px）。
  double computeTriggerThreshold({
    required double viewportHeight,
    required double rowStride,
  }) {
    final viewportBuffer = viewportHeight * prefetchViewportRatio;
    final rowBuffer = rowStride > 0 ? rowStride * minPrefetchRows : 0.0;
    return viewportBuffer > rowBuffer ? viewportBuffer : rowBuffer;
  }

  /// 根據目前視口指標決定是否應立即觸發下一頁背景預載。
  PrefetchDecision evaluate(ViewportPrefetchMetrics metrics) {
    if (metrics.viewportHeight <= 0) {
      return const PrefetchDecision.none();
    }

    final safeScrollOffset =
        metrics.scrollOffset < 0 ? 0.0 : metrics.scrollOffset;
    final safeContentExtent =
        metrics.contentExtent < 0 ? 0.0 : metrics.contentExtent;
    final threshold = computeTriggerThreshold(
      viewportHeight: metrics.viewportHeight,
      rowStride: metrics.rowStride,
    );
    final remaining =
        safeContentExtent - (safeScrollOffset + metrics.viewportHeight);

    // 1. Underflow 保護：真實內容尚未填滿「一屏可視區 + 預載緩衝區」
    if (metrics.itemCount <= 0 ||
        safeContentExtent <= metrics.viewportHeight + threshold) {
      return PrefetchDecision(
        shouldPrefetch: true,
        reason: PrefetchTriggerReason.underflow,
        remainingContentExtent: remaining,
        triggerThreshold: threshold,
      );
    }

    // 2. Lookahead 提前觸發：真實內容底部進入視窗下方緩衝距離內
    if (remaining <= threshold) {
      return PrefetchDecision(
        shouldPrefetch: true,
        reason: PrefetchTriggerReason.lookahead,
        remainingContentExtent: remaining,
        triggerThreshold: threshold,
      );
    }

    return PrefetchDecision(
      shouldPrefetch: false,
      reason: PrefetchTriggerReason.none,
      remainingContentExtent: remaining,
      triggerThreshold: threshold,
    );
  }
}
