import 'package:flutter/foundation.dart';

/// 閱讀器點擊手勢的使用者意圖分類
enum ViewerTapIntent {
  /// 慣性捲動中的煞停點擊（不應切換功能列）
  brakeScroll,

  /// 靜止狀態下的閱讀器點擊（切換上下功能列）
  toggleOverlay,
}

/// 純 Dart 閱讀器手勢意圖狀態機，負責區分「慣性煞停」與「切換功能列」。
class ViewerGestureCoordinator {
  final VoidCallback onToggleUI;
  bool _suppressNextTap = false;

  ViewerGestureCoordinator({required this.onToggleUI});

  bool get isNextTapSuppressed => _suppressNextTap;

  /// 當 [ViewerScrollPosition.hold] 偵測到慣性捲動被按下煞停時呼叫
  void onScrollBraked() {
    _suppressNextTap = true;
  }

  /// 處理單擊事件，回傳實際判定的操作意圖
  ViewerTapIntent handleTap() {
    if (_suppressNextTap) {
      _suppressNextTap = false;
      return ViewerTapIntent.brakeScroll;
    }
    onToggleUI();
    return ViewerTapIntent.toggleOverlay;
  }

  /// 觸控轉為拖曳或被子元件攔截時清除抑制旗標
  void handleTapCancel() {
    _suppressNextTap = false;
  }

  /// 切換章節或重置閱讀狀態時重設手勢狀態
  void reset() {
    _suppressNextTap = false;
  }
}
