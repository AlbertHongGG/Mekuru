import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';

/// 多選膠囊面板的強型別不可變選項模型。
@immutable
class AppSelectOption<T> {
  final T value;
  final String label;
  final IconData? icon;
  final bool hasAlert;

  const AppSelectOption({
    required this.value,
    required this.label,
    this.icon,
    this.hasAlert = false,
  });
}

/// 全 App 統一的高密度多選膠囊抽屜面板。
///
/// 支援任意強型別鍵值 [T]，以緊湊 `Wrap` 膠囊排版兼顧大量選項擴展性與視覺一致性；
/// 可選提供包含／排除模式切換與重置動作。
class AppMultiSelectBottomSheet<T> extends StatelessWidget {
  final String title;
  final List<AppSelectOption<T>> options;
  final Set<T> selectedValues;
  final ValueChanged<T> onToggle;
  final bool isExcludeMode;
  final VoidCallback? onToggleMode;
  final VoidCallback? onReset;
  final IconData resetIcon;
  final String resetTooltip;
  final String emptyMessage;

  const AppMultiSelectBottomSheet({
    super.key,
    required this.title,
    required this.options,
    required this.selectedValues,
    required this.onToggle,
    this.isExcludeMode = false,
    this.onToggleMode,
    this.onReset,
    this.resetIcon = Icons.delete_sweep_rounded,
    this.resetTooltip = '清除全部',
    this.emptyMessage = '尚無資料',
  });

  static Future<void> show<T>({
    required BuildContext context,
    required String title,
    required List<AppSelectOption<T>> options,
    required Set<T> selectedValues,
    required ValueChanged<T> onToggle,
    bool isExcludeMode = false,
    VoidCallback? onToggleMode,
    VoidCallback? onReset,
    IconData resetIcon = Icons.delete_sweep_rounded,
    String resetTooltip = '清除全部',
    String emptyMessage = '尚無資料',
  }) {
    return AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.8,
      builder: (_) => AppMultiSelectBottomSheet<T>(
        title: title,
        options: options,
        selectedValues: selectedValues,
        onToggle: onToggle,
        isExcludeMode: isExcludeMode,
        onToggleMode: onToggleMode,
        onReset: onReset,
        resetIcon: resetIcon,
        resetTooltip: resetTooltip,
        emptyMessage: emptyMessage,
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
      headerBottomSpacing: 20,
      leading: onToggleMode != null
          ? IconButton(
              onPressed: onToggleMode,
              icon: Icon(
                isExcludeMode
                    ? Icons.remove_circle_outline
                    : Icons.add_circle_outline,
                color: activeColor,
              ),
              tooltip: isExcludeMode ? '切換至包含' : '切換至排除',
            )
          : null,
      trailing: onReset != null
          ? IconButton(
              onPressed: onReset,
              icon: Icon(resetIcon, color: secondaryTextColor),
              tooltip: resetTooltip,
            )
          : null,
      child: options.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  emptyMessage,
                  style: TextStyle(color: secondaryTextColor),
                ),
              ),
            )
          : Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: options.map((option) {
                    final isSelected = selectedValues.contains(option.value);
                    final fgColor = isSelected
                        ? Colors.white
                        : (isDark ? Colors.white70 : Colors.black87);

                    return GestureDetector(
                      onTap: () => onToggle(option.value),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? activeColor
                              : (isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? Colors.transparent
                                : (isDark ? Colors.white24 : Colors.black12),
                            width: 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: activeColor.withValues(alpha: 0.28),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : const [],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (option.icon != null) ...[
                              Icon(option.icon, size: 15, color: fgColor),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              option.label,
                              style: TextStyle(
                                color: fgColor,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                            if (option.hasAlert) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
              ),
            ),
    );
  }
}
