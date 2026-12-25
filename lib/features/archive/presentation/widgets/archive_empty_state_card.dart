import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';

/// 無封存任務時的圓角空狀態卡片，規格與 [SearchEmptyStateCard] 一致。
class ArchiveEmptyStateCard extends StatelessWidget {
  const ArchiveEmptyStateCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final iconBgColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.primary.withValues(alpha: 0.08);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.download_done_rounded,
              size: 26,
              color: isDark ? Colors.white70 : AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '目前沒有封存任務',
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '在漫畫詳情頁點擊下載即可開始離線封存',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 13,
              color: isDark ? Colors.white54 : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }
}
