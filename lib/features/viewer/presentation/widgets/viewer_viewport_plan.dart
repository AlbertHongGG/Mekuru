import 'package:mekuru/features/viewer/domain/models/reading_position.dart';

/// 閱讀器 CustomScrollView 的視窗錨點模式
enum ViewportAnchorMode {
  /// 標準單向清單（從第 0 頁頂部開始，無 center sliver）
  standard,

  /// 雙向清單：以 [anchorIndex] 的頂端對齊視窗頂端 (anchor = 0.0)
  topAnchored,

  /// 雙向清單：以最後一頁的底端貼齊視窗底端 (anchor = 1.0)
  bottomAnchored,
}

/// 負責將 [ReadingPosition] 與總頁數轉換為無死角的 Viewport 幾何佈局計畫
class ViewerViewportPlan {
  final ViewportAnchorMode mode;
  final int totalPages;
  final int anchorIndex;
  final double targetOffsetRatio;

  const ViewerViewportPlan({
    required this.mode,
    required this.totalPages,
    required this.anchorIndex,
    required this.targetOffsetRatio,
  });

  double get viewportAnchor =>
      mode == ViewportAnchorMode.bottomAnchored ? 1.0 : 0.0;

  bool get usesCenterSliver => mode != ViewportAnchorMode.standard;

  bool get needsDeferredOffsetJump =>
      mode == ViewportAnchorMode.topAnchored && targetOffsetRatio > 0.0;

  int get reverseItemCount {
    switch (mode) {
      case ViewportAnchorMode.standard:
        return 0;
      case ViewportAnchorMode.topAnchored:
        return anchorIndex;
      case ViewportAnchorMode.bottomAnchored:
        return totalPages;
    }
  }

  int get forwardItemCount {
    switch (mode) {
      case ViewportAnchorMode.standard:
        return totalPages;
      case ViewportAnchorMode.topAnchored:
        return totalPages - anchorIndex;
      case ViewportAnchorMode.bottomAnchored:
        return 0;
    }
  }

  /// 將 Reverse Sliver 的列表索引轉換為實際漫畫頁碼
  int reverseItemToPageIndex(int listIndex) {
    switch (mode) {
      case ViewportAnchorMode.standard:
        throw StateError('standard mode does not have a reverse sliver');
      case ViewportAnchorMode.topAnchored:
        return anchorIndex - 1 - listIndex;
      case ViewportAnchorMode.bottomAnchored:
        return totalPages - 1 - listIndex;
    }
  }

  /// 將 Forward Sliver 的列表索引轉換為實際漫畫頁碼
  int forwardItemToPageIndex(int listIndex) {
    switch (mode) {
      case ViewportAnchorMode.standard:
        return listIndex;
      case ViewportAnchorMode.topAnchored:
        return anchorIndex + listIndex;
      case ViewportAnchorMode.bottomAnchored:
        throw StateError('bottomAnchored mode does not have forward items');
    }
  }

  factory ViewerViewportPlan.resolve({
    required int totalPages,
    required ReadingPosition initialPosition,
  }) {
    if (totalPages <= 0) {
      return const ViewerViewportPlan(
        mode: ViewportAnchorMode.standard,
        totalPages: 0,
        anchorIndex: 0,
        targetOffsetRatio: 0.0,
      );
    }

    final clamped = initialPosition.clampedTo(totalPages);

    if (clamped.anchorEdge == ReadingAnchorEdge.bottom && totalPages > 1) {
      return ViewerViewportPlan(
        mode: ViewportAnchorMode.bottomAnchored,
        totalPages: totalPages,
        anchorIndex: totalPages - 1,
        targetOffsetRatio: 0.0,
      );
    }

    if (clamped.pageIndex == 0 && clamped.pageOffsetRatio <= 0.0) {
      return ViewerViewportPlan(
        mode: ViewportAnchorMode.standard,
        totalPages: totalPages,
        anchorIndex: 0,
        targetOffsetRatio: 0.0,
      );
    }

    return ViewerViewportPlan(
      mode: ViewportAnchorMode.topAnchored,
      totalPages: totalPages,
      anchorIndex: clamped.pageIndex,
      targetOffsetRatio: clamped.pageOffsetRatio,
    );
  }

  ViewerViewportPlan copyWithMode(ViewportAnchorMode newMode) {
    return ViewerViewportPlan(
      mode: newMode,
      totalPages: totalPages,
      anchorIndex: newMode == ViewportAnchorMode.standard ? 0 : anchorIndex,
      targetOffsetRatio: newMode == ViewportAnchorMode.topAnchored
          ? targetOffsetRatio
          : 0.0,
    );
  }
}
