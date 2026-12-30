import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// Soft, tactile pill-rounded button matching the *Chat, Connect, Create* feel.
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
        borderRadius: AppRadii.borderPill,
        boxShadow: _enabled
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 24,
                  spreadRadius: -6,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      AppButtonVariant.secondary => BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.85),
        borderRadius: AppRadii.borderPill,
        border: Border.all(color: AppColors.borderStrong),
      ),
      AppButtonVariant.ghost => const BoxDecoration(
        borderRadius: AppRadii.borderPill,
      ),
    };

    final foreground = switch (widget.variant) {
      AppButtonVariant.primary =>
        _enabled ? AppColors.primaryInk : AppColors.textMuted,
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
              Text(
                widget.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.icon != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(widget.icon, size: 18, color: foreground),
              ],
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
              borderRadius: AppRadii.borderPill,
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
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
