import 'package:flutter/material.dart';
import 'package:mekuru/core/theme/app_colors.dart';

/// 純白／深色懸浮一體化搜尋卡片。
///
/// 整合輸入欄、清除鈕、極細垂直分隔線與來源抽屜按鈕，
/// 並支援透過 [compact] 平滑收合尺寸而不重建內部 [TextField]。
class SearchBarCard extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onOpenSourceFilter;
  final bool compact;
  final bool hasSourceBadge;
  final bool hasSourceAlert;
  final String hintText;

  const SearchBarCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.onChanged,
    required this.onClear,
    required this.onOpenSourceFilter,
    this.compact = false,
    this.hasSourceBadge = false,
    this.hasSourceAlert = false,
    this.hintText = '搜尋漫畫名稱、作者...',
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
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.08);
    final badgeColor = hasSourceAlert ? Colors.redAccent : AppColors.primary;

    final double height = compact ? 46 : 54;
    final double radius = compact ? 14 : 18;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: height,
      margin: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: compact ? 8 : 4,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Icon(Icons.search_rounded, color: iconColor, size: 21),
          ),
          Expanded(
            child: TextField(
              key: const Key('global_search_input'),
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.primary,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: compact ? 15 : 16,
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
                  fontSize: compact ? 15 : 16,
                  fontWeight: FontWeight.w400,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              key: const Key('global_search_clear_button'),
              tooltip: '清除',
              splashRadius: 18,
              icon: Icon(Icons.close_rounded, color: iconColor, size: 19),
              onPressed: onClear,
            ),
          Container(
            width: 1,
            height: 20,
            color: dividerColor,
          ),
          IconButton(
            key: const Key('global_search_source_button'),
            tooltip: '搜尋來源',
            splashRadius: 20,
            onPressed: onOpenSourceFilter,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.filter_list_rounded, color: iconColor, size: 21),
                if (hasSourceBadge)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}
