import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';

class AppBottomSheetItemData<T> {
  final String title;
  final String? subtitle;
  final IconData leadingIcon;
  final T value;

  AppBottomSheetItemData({
    required this.title,
    this.subtitle,
    required this.leadingIcon,
    required this.value,
  });
}

class AppBottomSheet<T> extends StatelessWidget {
  final String title;
  final List<AppBottomSheetItemData<T>> items;
  final T selectedValue;
  final ValueChanged<T> onItemSelected;

  const AppBottomSheet({
    super.key,
    required this.title,
    required this.items,
    required this.selectedValue,
    required this.onItemSelected,
  });

  static void show<T>({
    required BuildContext context,
    required String title,
    required List<AppBottomSheetItemData<T>> items,
    required T selectedValue,
    required ValueChanged<T> onItemSelected,
  }) {
    AppSheetContainer.show(
      context: context,
      builder: (ctx) => AppBottomSheet<T>(
        title: title,
        items: items,
        selectedValue: selectedValue,
        onItemSelected: (val) {
          onItemSelected(val);
          Navigator.pop(ctx);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContainer(
      title: title,
      headerStyle: AppSheetHeaderStyle.compact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items.map((item) {
          final isSelected = selectedValue == item.value;
          return AppSheetActionTile(
            icon: item.leadingIcon,
            title: item.title,
            subtitle: item.subtitle,
            trailing: isSelected
                ? const Icon(Icons.check_circle,
                    color: AppColors.primary, size: 24)
                : null,
            onTap: () => onItemSelected(item.value),
          );
        }).toList(),
      ),
    );
  }
}
