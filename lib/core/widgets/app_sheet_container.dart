import 'package:material_ui/material_ui.dart';

/// 下拉式面板標題的兩級語意規範。
enum AppSheetHeaderStyle {
  /// 輕量選單／確認抽屜層級（13px, w700, letterSpacing 2.0, 次要灰字）
  compact,

  /// 大型瀏覽／三欄工具列層級（15px, bold, letterSpacing 1.5, 主文字色）
  toolbar,
}

/// 全 App 唯一的 BottomSheet 外殼與標頭容器。
/// 統一管理圓角、背景色、SafeArea、頂部拖曳條與兩級標題排版。
class AppSheetContainer extends StatelessWidget {
  final String? title;
  final Widget? customHeader;
  final AppSheetHeaderStyle headerStyle;
  final Widget? leading;
  final Widget? trailing;
  final double headerBottomSpacing;
  final bool expandChild;
  final Widget child;

  const AppSheetContainer({
    super.key,
    this.title,
    this.customHeader,
    this.headerStyle = AppSheetHeaderStyle.compact,
    this.leading,
    this.trailing,
    this.headerBottomSpacing = 16.0,
    this.expandChild = false,
    required this.child,
  }) : assert(title != null || customHeader != null,
            'Either title or customHeader must be provided');

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    double? heightFactor,
    double? maxHeightFactor,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: maxHeightFactor != null
          ? BoxConstraints(maxHeight: screenHeight * maxHeightFactor)
          : null,
      builder: (ctx) {
        return Container(
          height: heightFactor != null ? screenHeight * heightFactor : null,
          padding: padding,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: builder(ctx),
          ),
        );
      },
    );
  }

  TextStyle _resolveTitleStyle(bool isDark) {
    switch (headerStyle) {
      case AppSheetHeaderStyle.compact:
        return TextStyle(
          fontFamily: 'Outfit',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
          color: isDark ? Colors.white54 : Colors.black54,
        );
      case AppSheetHeaderStyle.toolbar:
        return TextStyle(
          fontFamily: 'Outfit',
          fontSize: 15,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
          color: isDark ? Colors.white : Colors.black87,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSideControls = leading != null || trailing != null;

    return Column(
      mainAxisSize: expandChild ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 統一拖曳條
        Center(
          child: Container(
            width: 48,
            height: 5,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white24 : Colors.black12,
              borderRadius: BorderRadius.circular(2.5),
            ),
          ),
        ),
        // 統一標題列 / 自訂作品識別列
        if (customHeader != null)
          customHeader!
        else if (hasSideControls)
          SizedBox(
            width: double.infinity,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (leading != null) Positioned(left: 0, child: leading!),
                Text(title!, style: _resolveTitleStyle(isDark)),
                if (trailing != null) Positioned(right: 0, child: trailing!),
              ],
            ),
          )
        else
          Center(
            child: Text(title!, style: _resolveTitleStyle(isDark)),
          ),
        SizedBox(height: headerBottomSpacing),
        if (expandChild) Expanded(child: child) else child,
      ],
    );
  }
}
