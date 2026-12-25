import 'package:material_ui/material_ui.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';

/// API 日誌詳情頂部隨動看板（1:1 對齊 EquityTracker `LogInspectorHeader`）。
///
/// - 無外圍邊框與卡片背景，隨外層 ScrollView 自然向上捲動
/// - 第一行：來源名稱（20sp bold）+ 狀態碼徽章 + 右側「複製完整日誌」按鈕
/// - 第二行：耗時（ms）+ 格式化時間戳記
class LogInspectorHeader extends StatelessWidget {
  final ApiLogEntry entry;
  final VoidCallback? onCopyLog;
  final int? statusCode;

  const LogInspectorHeader({
    super.key,
    required this.entry,
    this.onCopyLog,
    this.statusCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final isSuccess = !entry.isError;
    final code = statusCode ?? entry.statusCode;
    final badgeText = code != null ? '$code' : (isSuccess ? 'OK' : 'ERR');

    final badgeBg = isSuccess
        ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.20 : 0.14)
        : const Color(0xFFEF4444).withValues(alpha: isDark ? 0.22 : 0.14);
    final badgeFg = isSuccess
        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
        : const Color(0xFFEF4444);

    final metaIconColor = isDark
        ? Colors.white.withValues(alpha: 0.54)
        : Colors.black.withValues(alpha: 0.54);
    final metaTextColor = isDark
        ? Colors.white.withValues(alpha: 0.70)
        : Colors.black.withValues(alpha: 0.87);

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.sourceName,
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.timer_rounded,
                      size: 15,
                      color: metaIconColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${entry.durationMs} ms',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: metaTextColor,
                      ),
                    ),
                    if (entry.displayTime.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 14,
                        color: metaIconColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          entry.displayTime,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: metaTextColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCopyLog,
            tooltip: '複製完整日誌',
            splashRadius: 20,
            icon: Icon(
              Icons.copy_rounded,
              size: 20,
              color: isDark ? Colors.white70 : theme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
