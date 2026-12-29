import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// Primary reusable button with subtle press scale and glow treatment.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.effective(context, AppMotion.fast);

    final decoration = switch (widget.variant) {
      AppButtonVariant.primary => BoxDecoration(
        gradient: _enabled ? AppColors.brandGradient : null,
        color: _enabled ? null : AppColors.surfaceOverlay,
        borderRadius: AppRadii.borderMd,
        boxShadow: _enabled
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: 20,
                  spreadRadius: -6,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      AppButtonVariant.secondary => BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.borderStrong),
      ),
      AppButtonVariant.ghost => const BoxDecoration(
        borderRadius: AppRadii.borderMd,
      ),
    };

    final foreground = switch (widget.variant) {
      AppButtonVariant.primary =>
        _enabled ? AppColors.textPrimary : AppColors.textMuted,
      AppButtonVariant.secondary => AppColors.textPrimary,
      AppButtonVariant.ghost => AppColors.primaryBright,
    };

    final child = widget.isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        : Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: foreground),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                widget.label,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: foreground),
              ),
            ],
          );

    return GestureDetector(
      onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: duration,
        curve: AppMotion.standard,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: decoration,
            child: InkWell(
              onTap: _enabled ? widget.onPressed : null,
              borderRadius: AppRadii.borderMd,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                width: widget.expand ? double.infinity : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                alignment: Alignment.center,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
