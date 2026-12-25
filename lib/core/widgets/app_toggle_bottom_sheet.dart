import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/app_switch.dart';

/// 全 App 統一的開關切換型底部抽屜，與 [AppBottomSheet] 維持完全一致的視覺結構，
/// 僅將右側選取標記替換為 [AppSwitch] 開關按鈕。
class AppToggleBottomSheet<T> extends StatelessWidget {
  final String title;
  final List<AppBottomSheetItemData<T>> items;
  final Set<T> enabledValues;
  final ValueChanged<T> onToggle;

  const AppToggleBottomSheet({
    super.key,
    required this.title,
    required this.items,
    required this.enabledValues,
    required this.onToggle,
  });

  static Future<void> show<T>({
    required BuildContext context,
    required String title,
    required List<AppBottomSheetItemData<T>> items,
    required Set<T> enabledValues,
    required ValueChanged<T> onToggle,
  }) {
    return AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.75,
      builder: (_) => AppToggleBottomSheet<T>(
        title: title,
        items: items,
        enabledValues: enabledValues,
        onToggle: onToggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContainer(
      title: title,
      headerStyle: AppSheetHeaderStyle.compact,
      child: Flexible(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: items.map((item) {
              final isEnabled = enabledValues.contains(item.value);
              return AppSheetActionTile(
                icon: item.leadingIcon,
                title: item.title,
                subtitle: item.subtitle,
                trailing: AppSwitch(
                  value: isEnabled,
                  onChanged: (_) => onToggle(item.value),
                ),
                onTap: () => onToggle(item.value),
              );
            }).toList(growable: false),
          ),
        ),
      ),
    );
  }
}
