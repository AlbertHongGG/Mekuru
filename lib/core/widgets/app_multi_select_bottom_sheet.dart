import 'package:flutter/material.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';

class AppMultiSelectBottomSheet extends StatelessWidget {
  final String title;
  final Set<String> items;
  final Set<String> selectedItems;
  final bool isExcludeMode;
  final ValueChanged<String> onToggleItem;
  final VoidCallback onToggleMode;
  final VoidCallback onClearAll;

  const AppMultiSelectBottomSheet({
    super.key,
    required this.title,
    required this.items,
    required this.selectedItems,
    required this.isExcludeMode,
    required this.onToggleItem,
    required this.onToggleMode,
    required this.onClearAll,
  });

  static void show({
    required BuildContext context,
    required String title,
    required Set<String> items,
    required Set<String> selectedItems,
    required bool isExcludeMode,
    required ValueChanged<String> onToggleItem,
    required VoidCallback onToggleMode,
    required VoidCallback onClearAll,
  }) {
    AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.8,
      builder: (ctx) => AppMultiSelectBottomSheet(
        title: title,
        items: items,
        selectedItems: selectedItems,
        isExcludeMode: isExcludeMode,
        onToggleItem: onToggleItem,
        onToggleMode: onToggleMode,
        onClearAll: onClearAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor = isDark ? Colors.white54 : Colors.black54;
    final activeColor = isExcludeMode ? Colors.redAccent : AppColors.primary;

    return AppSheetContainer(
      title: title,
      headerStyle: AppSheetHeaderStyle.toolbar,
      headerBottomSpacing: 24,
      leading: IconButton(
        onPressed: onToggleMode,
        icon: Icon(
          isExcludeMode
              ? Icons.remove_circle_outline
              : Icons.add_circle_outline,
          color: activeColor,
        ),
        tooltip: isExcludeMode ? '切換至包含' : '切換至排除',
      ),
      trailing: IconButton(
        onPressed: onClearAll,
        icon: Icon(Icons.delete_sweep_rounded, color: secondaryTextColor),
        tooltip: '清除全部',
      ),
      child: items.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  '尚無標籤資料',
                  style: TextStyle(color: secondaryTextColor),
                ),
              ),
            )
          : Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: items.map((tag) {
                    final isSelected = selectedItems.contains(tag);
                    return GestureDetector(
                      onTap: () => onToggleItem(tag),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? activeColor
                              : (isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isSelected
                                ? Colors.transparent
                                : (isDark ? Colors.white24 : Colors.black12),
                            width: 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: activeColor.withValues(alpha: 0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  )
                                ]
                              : [],
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
    );
  }
}
