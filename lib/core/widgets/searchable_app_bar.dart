import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/theme/app_theme.dart';
import 'package:mekuru/core/widgets/app_search_bar.dart';

/// 可平滑由右向左展開搜尋列的頂部 AppBar。
///
/// 核心設計不變量：
/// 1. 右側 [actions] 按鈕群全程固定座標，展開與收合過程絕對不移動、不閃爍。
/// 2. 搜尋圖示固定位於 [actions] 的**最左側**，搜尋框直接由該圖示位置向左平滑展開。
/// 3. [title] 與搜尋框同處固定 `Stack` 中，以單一 [AnimationController] 協調淡出／展開／淡入，
///    完全杜絕單幀抽換 Widget 造成的閃爍與跳動。
class SearchableAppBar extends StatefulWidget implements PreferredSizeWidget {
  final Widget title;
  final List<Widget> actions;
  final bool isExpanded;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final Key? searchOpenKey;
  final Key? inputKey;
  final Key? clearButtonKey;

  const SearchableAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    required this.isExpanded,
    required this.onOpen,
    required this.onClose,
    required this.onSubmitted,
    this.onChanged,
    required this.controller,
    required this.focusNode,
    this.hintText = '搜尋漫畫...',
    this.searchOpenKey,
    this.inputKey,
    this.clearButtonKey,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  State<SearchableAppBar> createState() => _SearchableAppBarState();
}

class _SearchableAppBarState extends State<SearchableAppBar>
    with SingleTickerProviderStateMixin {
  static const double _collapsedIconWidth = 44.0;
  static const Duration _duration = Duration(milliseconds: 260);

  late final AnimationController _animController;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: _duration,
      value: widget.isExpanded ? 1.0 : 0.0,
    );
    _progress = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant SearchableAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != oldWidget.isExpanded) {
      if (widget.isExpanded) {
        _animController.forward();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.isExpanded) {
            widget.focusNode.requestFocus();
          }
        });
      } else {
        widget.focusNode.unfocus();
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final overlayStyle =
        isDark ? AppTheme.darkOverlayStyle : AppTheme.lightOverlayStyle;
    final titleStyle = theme.textTheme.titleLarge?.copyWith(
          color: isDark ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w600,
        ) ??
        TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : Colors.black87,
        );
    final iconColor = isDark ? Colors.white : Colors.black87;
    final mutedIconColor = isDark ? Colors.white60 : Colors.black54;
    final hintColor = isDark ? Colors.white38 : Colors.black38;
    final surfaceColor = isDark ? AppColors.surfaceDark : Colors.white;
    final borderBaseColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.04);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: kToolbarHeight,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxWidth = constraints.maxWidth;
                        final minWidth = _collapsedIconWidth.clamp(0.0, maxWidth);

                        return AnimatedBuilder(
                          animation: _progress,
                          builder: (context, _) {
                            final t = _progress.value.clamp(0.0, 1.0);
                            final titleOpacity =
                                (1.0 - t / 0.35).clamp(0.0, 1.0);
                            final contentOpacity =
                                ((t - 0.3) / 0.7).clamp(0.0, 1.0);
                            final barWidth = lerpDouble(minWidth, maxWidth, t)!;
                            final barRadius = lerpDouble(
                              _collapsedIconWidth / 2,
                              AppSearchBar.compactRadius,
                              t,
                            )!;
                            final activeIconColor = Color.lerp(
                              iconColor,
                              mutedIconColor,
                              t,
                            )!;

                            return Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                // Left-aligned title: smoothly fades out as bar expands
                                IgnorePointer(
                                  ignoring: t > 0.25,
                                  child: Opacity(
                                    opacity: titleOpacity,
                                    child: DefaultTextStyle(
                                      style: titleStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: minWidth + 8,
                                        ),
                                        child: widget.title,
                                      ),
                                    ),
                                  ),
                                ),
                                // Right-anchored expanding search bar (expands from 🔍 slot leftward)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                    width: barWidth,
                                    height: AppSearchBar.compactHeight,
                                    decoration: BoxDecoration(
                                      color: surfaceColor.withValues(alpha: t),
                                      borderRadius:
                                          BorderRadius.circular(barRadius),
                                      border: t > 0.01
                                          ? Border.all(
                                              color: borderBaseColor.withValues(
                                                alpha: borderBaseColor.a * t,
                                              ),
                                              width: 1,
                                            )
                                          : null,
                                      boxShadow: (!isDark && t > 0.01)
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.05 * t,
                                                ),
                                                blurRadius: 12 * t,
                                                offset: Offset(0, 4 * t),
                                              ),
                                            ]
                                          : const [],
                                    ),
                                    child: ClipRRect(
                                      borderRadius:
                                          BorderRadius.circular(barRadius),
                                      child: Stack(
                                        alignment: Alignment.centerLeft,
                                        children: [
                                          // Search icon: anchored at bar's left edge, doubles as open trigger when collapsed
                                          SizedBox(
                                            width: minWidth,
                                            height: AppSearchBar.compactHeight,
                                            child: IconButton(
                                              key: widget.searchOpenKey,
                                              padding: EdgeInsets.zero,
                                              splashRadius: 20,
                                              onPressed: widget.isExpanded
                                                  ? () => widget.focusNode
                                                      .requestFocus()
                                                  : widget.onOpen,
                                              icon: Icon(
                                                Icons.search_rounded,
                                                color: activeIconColor,
                                                size: lerpDouble(23, 20, t)!,
                                              ),
                                            ),
                                          ),
                                          // TextField + Clear button: fade in cleanly once space is available
                                          if (t > 0.28)
                                            Positioned.fill(
                                              left: 42,
                                              child: IgnorePointer(
                                                ignoring: !widget.isExpanded,
                                                child: Opacity(
                                                  opacity: contentOpacity,
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: TextField(
                                                          key: widget.inputKey,
                                                          controller:
                                                              widget.controller,
                                                          focusNode:
                                                              widget.focusNode,
                                                          textInputAction:
                                                              TextInputAction
                                                                  .search,
                                                          cursorColor:
                                                              AppColors.primary,
                                                          onChanged:
                                                              widget.onChanged,
                                                          onSubmitted: widget
                                                              .onSubmitted,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Outfit',
                                                            fontSize: AppSearchBar
                                                                .compactFontSize,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isDark
                                                                ? Colors.white
                                                                : AppColors
                                                                    .textPrimaryLight,
                                                          ),
                                                          decoration:
                                                              InputDecoration(
                                                            isDense: true,
                                                            border:
                                                                InputBorder.none,
                                                            hintText:
                                                                widget.hintText,
                                                            hintStyle:
                                                                TextStyle(
                                                              fontFamily:
                                                                  'Outfit',
                                                              color: hintColor,
                                                              fontSize:
                                                                  AppSearchBar
                                                                      .compactFontSize,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w400,
                                                            ),
                                                            contentPadding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              vertical: 10,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      IconButton(
                                                        key: widget
                                                            .clearButtonKey,
                                                        tooltip: '關閉搜尋',
                                                        splashRadius: 18,
                                                        padding:
                                                            EdgeInsets.zero,
                                                        constraints:
                                                            const BoxConstraints(
                                                          minWidth: 38,
                                                          minHeight: 38,
                                                        ),
                                                        icon: Icon(
                                                          Icons.close_rounded,
                                                          color: mutedIconColor,
                                                          size: 19,
                                                        ),
                                                        onPressed:
                                                            widget.onClose,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                  // Permanently pinned non-search action icons (never move during animation)
                  ...widget.actions,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
