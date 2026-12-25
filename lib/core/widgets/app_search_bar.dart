import 'package:flutter/material.dart';
import 'package:mekuru/core/theme/app_colors.dart';

/// 全 App 唯一共用的懸浮可編輯搜尋輸入框。
///
/// 純粹呈現元件（無 Riverpod 或業務耦合），工具按鈕一律置於本元件右側外部，
/// 確保書庫、探索與全域搜尋三頁在搜尋態具有完全一致的視覺與互動體驗。
class AppSearchBar extends StatelessWidget {
  static const double compactHeight = 44.0;
  static const double compactRadius = 14.0;
  static const double compactFontSize = 15.0;

  static const double expandedHeight = 52.0;
  static const double expandedRadius = 18.0;
  static const double expandedFontSize = 16.0;

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback onClear;
  final String hintText;
  final bool compact;
  final bool alwaysShowClear;
  final Key? inputKey;
  final Key? clearButtonKey;

  const AppSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    this.onChanged,
    required this.onClear,
    this.hintText = '搜尋漫畫...',
    this.compact = true,
    this.alwaysShowClear = false,
    this.inputKey,
    this.clearButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.04);
    final iconColor = isDark ? Colors.white60 : Colors.black54;
    final hintColor = isDark ? Colors.white38 : Colors.black38;

    final double height = compact ? 44 : 52;
    final double radius = compact ? 14 : 18;
    final double fontSize = compact ? 15 : 16;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      height: height,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: compact ? 12 : 16,
              offset: Offset(0, compact ? 4 : 6),
            ),
        ],
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 8),
            child: Icon(
              Icons.search_rounded,
              color: iconColor,
              size: compact ? 20 : 21,
            ),
          ),
          Expanded(
            child: TextField(
              key: inputKey,
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.primary,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : AppColors.textPrimaryLight,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hintText,
                hintStyle: TextStyle(
                  fontFamily: 'Outfit',
                  color: hintColor,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w400,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final showClear = alwaysShowClear || value.text.isNotEmpty;
              if (!showClear) return const SizedBox(width: 12);
              return IconButton(
                key: clearButtonKey,
                tooltip: '清除',
                splashRadius: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: 38,
                ),
                icon: Icon(
                  Icons.close_rounded,
                  color: iconColor,
                  size: 19,
                ),
                onPressed: onClear,
              );
            },
          ),
        ],
      ),
    );
  }
}
