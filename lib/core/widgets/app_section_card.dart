import 'package:material_ui/material_ui.dart';

/// 全 App 共用的分組卡片容器（單一真相來源）。
///
/// 統一管理卡片背景色、圓角裁切、柔霧陰影、分組標頭（含可選右側動作）
/// 與子項目之間的縮排分隔線，避免跨模組耦合與樣式漂移。
class AppSectionCard extends StatelessWidget {
  final String? title;
  final Widget? headerTrailing;
  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry headerPadding;

  const AppSectionCard({
    super.key,
    this.title,
    this.headerTrailing,
    required this.children,
    this.dividerIndent = 56,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.headerPadding = const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 24),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null || headerTrailing != null)
          Padding(
            padding: headerPadding,
            child: Row(
              children: [
                if (title != null)
                  Expanded(
                    child: Text(
                      title!,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white54 : Colors.grey.shade600,
                        letterSpacing: 1.2,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                ?headerTrailing,
              ],
            ),
          ),
        Container(
          margin: margin,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    Divider(
                      height: 1,
                      indent: dividerIndent,
                      endIndent: 16,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.grey.withValues(alpha: 0.1),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
