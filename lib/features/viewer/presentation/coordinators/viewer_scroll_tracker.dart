import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';

class _TileScanResult {
  int bestVisibleIndex = -1;
  double maxVisibleArea = -1.0;

  int? anchorIndex;
  double anchorTop = 0.0;
  double anchorHeight = 0.0;

  int? fallbackTopIndex;
  double? fallbackTop;
  double fallbackTopHeight = 0.0;
}

/// 無死鎖的視窗捲動與閱讀進度追蹤器。
///
/// 1. 雙階段幾何搜尋：優先掃描局部鄰近頁碼，若快速捲動跳出範圍則自動退回全域掃描。
/// 2. 雙軌輸出：
///    - 即時通知預載視窗更新（無防抖）
///    - 防抖（預設 800ms）寫入強型別 [ReadingPosition] 至資料庫
class ViewerScrollTracker {
  final ScrollController scrollController;
  final Map<int, GlobalKey> activeKeys;
  final int Function() getTotalPages;
  final void Function(int visibleIndex) onVisibleIndexChanged;
  final void Function(ReadingPosition position) onSaveProgress;
  final Duration saveDebounceDuration;

  Timer? _saveDebounceTimer;
  int _currentVisibleIndex;
  ReadingPosition _pendingPosition;
  ReadingPosition? _lastSavedPosition;
  bool _trackingEnabled = true;
  bool _isDisposed = false;

  ViewerScrollTracker({
    required this.scrollController,
    required this.activeKeys,
    required this.getTotalPages,
    required this.onVisibleIndexChanged,
    required this.onSaveProgress,
    this.saveDebounceDuration = const Duration(milliseconds: 800),
    ReadingPosition? initialPosition,
  })  : _currentVisibleIndex = initialPosition?.pageIndex ?? 0,
        _pendingPosition = initialPosition ?? ReadingPosition.start();

  int get currentVisibleIndex => _currentVisibleIndex;
  ReadingPosition get currentPosition => _pendingPosition;

  void setTrackingEnabled(bool enabled) {
    _trackingEnabled = enabled;
  }

  /// 捲動位置變更時呼叫
  void onScroll() {
    if (_isDisposed || !_trackingEnabled || !scrollController.hasClients) return;

    final totalPages = getTotalPages();
    if (totalPages == 0 || activeKeys.isEmpty) return;

    final position = scrollController.position;
    final context = position.context.notificationContext;
    if (context == null) return;
    final viewportBox = context.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) return;

    final viewportHeight = viewportBox.size.height;
    final totalExtent = position.maxScrollExtent - position.minScrollExtent;

    // 1. 頂端邊界鎖定（若整話不足一屏，totalExtent <= 2，亦優先停留在起始位置）
    if (position.pixels <= position.minScrollExtent + 2) {
      _updateVisibleIndex(0);
      _scheduleSave(ReadingPosition.start());
      return;
    }

    // 2. 底端邊界鎖定：明確標記為底端貼齊，避免下次開啟將最後一頁頂置造成黑塊
    if (totalExtent > 2 && position.pixels >= position.maxScrollExtent - 2) {
      final lastIdx = totalPages - 1;
      _updateVisibleIndex(lastIdx);
      _scheduleSave(ReadingPosition.bottom(lastIdx));
      return;
    }

    // 3. Pass 1: 局部鄰近頁碼掃描
    final scan = _TileScanResult();
    final localStart = (_currentVisibleIndex - 2).clamp(0, totalPages - 1);
    final localEnd = (_currentVisibleIndex + 4).clamp(0, totalPages - 1);

    for (int i = localStart; i <= localEnd; i++) {
      _inspectTile(i, activeKeys[i], viewportBox, viewportHeight, scan);
    }

    // 4. Pass 2: 若局部掃描未命中（快速甩動），退回全域掃描防止追蹤卡死
    if (scan.bestVisibleIndex == -1) {
      for (final entry in activeKeys.entries) {
        _inspectTile(
            entry.key, entry.value, viewportBox, viewportHeight, scan);
      }
    }

    // 5. 極端縫隙保底：找距離視窗中心最近的一頁
    if (scan.bestVisibleIndex == -1) {
      scan.bestVisibleIndex =
          _findClosestToCenter(viewportBox, viewportHeight);
    }

    if (scan.bestVisibleIndex != -1) {
      _updateVisibleIndex(scan.bestVisibleIndex);
    }

    if (scan.anchorIndex != null) {
      final ratio = scan.anchorHeight > 0
          ? (-scan.anchorTop / scan.anchorHeight).clamp(0.0, 1.0)
          : 0.0;
      _scheduleSave(ReadingPosition(
        pageIndex: scan.anchorIndex!,
        pageOffsetRatio: ratio,
        anchorEdge: ReadingAnchorEdge.top,
      ));
    } else if (scan.fallbackTopIndex != null) {
      _scheduleSave(ReadingPosition(
        pageIndex: scan.fallbackTopIndex!,
        pageOffsetRatio: 0.0,
        anchorEdge: ReadingAnchorEdge.top,
      ));
    } else if (scan.bestVisibleIndex != -1) {
      _scheduleSave(ReadingPosition(
        pageIndex: scan.bestVisibleIndex,
        pageOffsetRatio: 0.0,
        anchorEdge: ReadingAnchorEdge.top,
      ));
    }
  }

  void _inspectTile(
    int index,
    GlobalKey? key,
    RenderBox viewportBox,
    double viewportHeight,
    _TileScanResult scan,
  ) {
    if (key?.currentContext == null) return;
    final renderBox = key!.currentContext!.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final pos = renderBox.localToGlobal(Offset.zero, ancestor: viewportBox);
    final top = pos.dy;
    final height = renderBox.size.height;
    final bottom = top + height;

    // 計算視窗內可見高度
    if (bottom > 0 && top < viewportHeight) {
      final visibleTop = top < 0 ? 0.0 : top;
      final visibleBottom = bottom > viewportHeight ? viewportHeight : bottom;
      final visibleArea = visibleBottom - visibleTop;
      if (visibleArea > scan.maxVisibleArea) {
        scan.maxVisibleArea = visibleArea;
        scan.bestVisibleIndex = index;
      }
    }

    // 計算頂部錨點（橫跨視窗頂緣的頁面，或最接近頂緣的下方頁面）
    if (bottom > 0) {
      if (top <= 0) {
        if (scan.anchorIndex == null || top > scan.anchorTop) {
          scan.anchorIndex = index;
          scan.anchorTop = top;
          scan.anchorHeight = height;
        }
      } else if (scan.fallbackTop == null || top < scan.fallbackTop!) {
        scan.fallbackTop = top;
        scan.fallbackTopIndex = index;
        scan.fallbackTopHeight = height;
      }
    }
  }

  int _findClosestToCenter(RenderBox viewportBox, double viewportHeight) {
    int closestIndex = -1;
    double minCenterDist = double.infinity;
    final viewportCenter = viewportHeight / 2;

    for (final entry in activeKeys.entries) {
      final key = entry.value;
      if (key.currentContext == null) continue;
      final renderBox = key.currentContext!.findRenderObject() as RenderBox?;
      if (renderBox == null || !renderBox.hasSize) continue;

      final pos = renderBox.localToGlobal(Offset.zero, ancestor: viewportBox);
      final itemCenter = pos.dy + (renderBox.size.height / 2);
      final dist = (itemCenter - viewportCenter).abs();
      if (dist < minCenterDist) {
        minCenterDist = dist;
        closestIndex = entry.key;
      }
    }
    return closestIndex;
  }

  void _updateVisibleIndex(int newIndex) {
    if (_currentVisibleIndex != newIndex) {
      debugPrint(
          '[ViewerScrollTracker] Visible page changed: $_currentVisibleIndex -> $newIndex');
      _currentVisibleIndex = newIndex;
      onVisibleIndexChanged(newIndex);
    }
  }

  void _scheduleSave(ReadingPosition position) {
    _pendingPosition = position;

    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(saveDebounceDuration, _flushSave);
  }

  void _flushSave() {
    if (_isDisposed) return;
    if (_pendingPosition != _lastSavedPosition) {
      _lastSavedPosition = _pendingPosition;
      onSaveProgress(_pendingPosition);
    }
  }

  /// 立即寫入目前進度（例如切換章節或退出頁面時）
  void saveNow() {
    _saveDebounceTimer?.cancel();
    _flushSave();
  }

  /// 釋放資源並寫入最終進度
  void dispose() {
    if (_isDisposed) return;
    saveNow();
    _isDisposed = true;
  }
}
