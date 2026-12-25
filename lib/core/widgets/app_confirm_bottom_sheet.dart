import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/swipe_to_obliterate_button.dart';

/// 標準滑動確認抽屜，統一包裝 [AppSheetContainer] 與 [SwipeToObliterateButton]。
class AppConfirmBottomSheet extends StatelessWidget {
  final String title;
  final String confirmText;
  final Color activeColor;
  final VoidCallback onConfirmed;

  const AppConfirmBottomSheet({
    super.key,
    required this.title,
    this.confirmText = 'Slide to confirm',
    this.activeColor = Colors.redAccent,
    required this.onConfirmed,
  });

  static Future<void> show({
    required BuildContext context,
    required String title,
    String confirmText = 'Slide to confirm',
    Color activeColor = Colors.redAccent,
    required Future<void> Function(BuildContext sheetContext) onConfirmed,
  }) {
    return AppSheetContainer.show(
      context: context,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      builder: (ctx) => AppConfirmBottomSheet(
        title: title,
        confirmText: confirmText,
        activeColor: activeColor,
        onConfirmed: () => onConfirmed(ctx),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContainer(
      title: title,
      headerStyle: AppSheetHeaderStyle.compact,
      headerBottomSpacing: 28,
      child: SwipeToObliterateButton(
        title: confirmText,
        isLoading: false,
        activeColor: activeColor,
        onConfirmed: onConfirmed,
      ),
    );
  }
}
