import 'package:material_ui/material_ui.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_gesture_coordinator.dart';

/// 閱讀器全域手勢互動層，統一承接點擊事件並委派給 [ViewerGestureCoordinator] 判定意圖。
class ViewerGestureLayer extends StatelessWidget {
  final ViewerGestureCoordinator coordinator;
  final Widget child;

  const ViewerGestureLayer({
    super.key,
    required this.coordinator,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: coordinator.handleTap,
      onTapCancel: coordinator.handleTapCancel,
      child: child,
    );
  }
}
