import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/theme/app_theme.dart';

/// A foundational screen container that provides a consistent immersive experience.
/// It encapsulates the Scaffold, standard background colors, system overlay contrast,
/// and top SafeArea.
class ImmersiveScaffold extends StatelessWidget {
  final Widget body;

  const ImmersiveScaffold({
    super.key,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle =
        isDark ? AppTheme.darkOverlayStyle : AppTheme.lightOverlayStyle;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
        body: SafeArea(
          bottom: false,
          child: body,
        ),
      ),
    );
  }
}
