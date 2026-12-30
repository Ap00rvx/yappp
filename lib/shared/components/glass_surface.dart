import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Soft translucent surface with airy 24px corners and delicate hairline border.
/// Avoids stacked `BackdropFilter` blurs for smooth mid-range Android FPS.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.borderRadius = AppRadii.borderXl,
    this.backgroundColor = AppColors.surfaceGlass,
    this.borderColor = AppColors.borderSubtle,
    this.glowColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color backgroundColor;
  final Color borderColor;
  final Color? glowColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor),
        boxShadow: glowColor == null
            ? null
            : [
                BoxShadow(
                  color: glowColor!.withValues(alpha: 0.16),
                  blurRadius: 34,
                  spreadRadius: -10,
                  offset: const Offset(0, 12),
                ),
              ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
