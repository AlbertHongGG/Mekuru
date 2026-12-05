import 'package:flutter/widgets.dart';

/// 擴充 [ScrollPositionWithSingleContext]，在 `hold()` 切換活動前偵測是否正在煞停慣性捲動。
class ViewerScrollPosition extends ScrollPositionWithSingleContext {
  final VoidCallback? onScrollBraked;

  ViewerScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
    this.onScrollBraked,
  });

  @override
  ScrollHoldController hold(VoidCallback holdCancelCallback) {
    if (activity?.shouldIgnorePointer ?? false) {
      onScrollBraked?.call();
    }
    return super.hold(holdCancelCallback);
  }
}

/// 漫畫閱讀器專用捲動控制器，提供精確的慣性煞停偵測回呼。
class ViewerScrollController extends ScrollController {
  final VoidCallback? onScrollBraked;

  ViewerScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
    this.onScrollBraked,
  });

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return ViewerScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
      onScrollBraked: onScrollBraked,
    );
  }
}
