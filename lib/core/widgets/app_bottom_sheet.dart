import 'package:flutter/material.dart';
import 'package:mekuru/core/theme/app_colors.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor = isDark ? Colors.white54 : Colors.black54;

    return AppSheetContainer(
      title: title,
      headerStyle: AppSheetHeaderStyle.compact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...items.map((item) {
            final isSelected = selectedValue == item.value;
            return InkWell(
              onTap: () => onItemSelected(item.value),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: item.subtitle != null ? 16 : 10,
                  horizontal: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(item.leadingIcon,
                          color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          if (item.subtitle != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.subtitle!,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryTextColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_circle,
                          color: AppColors.primary, size: 24),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
