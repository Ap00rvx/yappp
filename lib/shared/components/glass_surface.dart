import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Frosted dark glassmorphic surface with backdrop blur, subtle pink-tinted
/// specular border, and soft ambient glow.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.borderRadius = AppRadii.borderXl,
    this.backgroundColor = AppColors.surfaceGlass,
    this.borderColor = AppColors.borderSubtle,
    this.glowColor,
    this.blurSigma = 18,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color backgroundColor;
  final Color borderColor;
  final Color? glowColor;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final effectiveGlow = glowColor ?? AppColors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: effectiveGlow.withValues(alpha: 0.10),
            blurRadius: 24,
            spreadRadius: -10,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  backgroundColor.withValues(alpha: 0.14),
                  backgroundColor.withValues(alpha: 0.06),
                ],
              ),
              borderRadius: borderRadius,
              border: Border.all(
                color: borderColor == AppColors.borderSubtle
                    ? Colors.white.withValues(alpha: 0.14)
                    : borderColor,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
