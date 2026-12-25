import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_section_card.dart';

/// 編輯感條列式最近搜尋卡片（基於全 App 共用 [AppSectionCard]）。
///
/// 支援：
/// - 點擊整列立即搜尋
/// - 點擊右側 `↖` 按鈕將關鍵字帶入搜尋框以便微調
/// - 向左滑動刪除單筆紀錄
/// - 超過 5 筆時自動折疊並提供「顯示更多／收合」切換
class SearchHistorySection extends StatefulWidget {
  static const int collapsedLimit = 5;

  final List<String> history;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onFill;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAll;

  const SearchHistorySection({
    super.key,
    required this.history,
    required this.onSelect,
    required this.onFill,
    required this.onRemove,
    required this.onClearAll,
  });

  @override
  State<SearchHistorySection> createState() => _SearchHistorySectionState();
}

class _SearchHistorySectionState extends State<SearchHistorySection> {
  bool _isExpanded = false;

  @override
  void didUpdateWidget(covariant SearchHistorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.history.length <= SearchHistorySection.collapsedLimit &&
        _isExpanded) {
      _isExpanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasOverflow =
        widget.history.length > SearchHistorySection.collapsedLimit;
    final visibleItems = (!hasOverflow || _isExpanded)
        ? widget.history
        : widget.history
            .take(SearchHistorySection.collapsedLimit)
            .toList(growable: false);
    final hiddenCount = widget.history.length - visibleItems.length;

    return AppSectionCard(
      title: '最近搜尋',
      headerPadding:
          const EdgeInsets.only(left: 20, right: 12, bottom: 8, top: 20),
      headerTrailing: TextButton(
        key: const Key('search_history_clear_all'),
        onPressed: widget.onClearAll,
        style: TextButton.styleFrom(
          foregroundColor: isDark ? Colors.white54 : Colors.grey.shade600,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
        child: const Text(
          '清除',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      children: [
        for (final term in visibleItems)
          _SearchHistoryRow(
            key: ValueKey('history_$term'),
            term: term,
            onTap: () => widget.onSelect(term),
            onFill: () => widget.onFill(term),
            onDismissed: () => widget.onRemove(term),
          ),
        if (hasOverflow)
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('search_history_toggle_expand'),
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isExpanded ? '收合' : '顯示更多 ($hiddenCount)',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white60 : AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: isDark ? Colors.white60 : AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SearchHistoryRow extends StatelessWidget {
  final String term;
  final VoidCallback onTap;
  final VoidCallback onFill;
  final VoidCallback onDismissed;

  const _SearchHistoryRow({
    super.key,
    required this.term,
    required this.onTap,
    required this.onFill,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryColor = isDark ? Colors.white54 : Colors.black45;
    final iconBgColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.primary.withValues(alpha: 0.08);

    return Dismissible(
      key: ValueKey('dismiss_$term'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.redAccent.withValues(alpha: isDark ? 0.22 : 0.12),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.redAccent,
          size: 20,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 6, top: 8, bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: isDark ? Colors.white70 : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    term,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white : AppColors.textPrimaryLight,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('history_fill_$term'),
                  tooltip: '填入搜尋框',
                  splashRadius: 18,
                  onPressed: onFill,
                  icon: Icon(
                    Icons.north_west_rounded,
                    size: 17,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
