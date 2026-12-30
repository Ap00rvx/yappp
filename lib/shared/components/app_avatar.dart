import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Expressive social avatar supporting gradient story/activity rings and
/// live online status dots.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.initials,
    this.imageProvider,
    this.size = 48,
    this.showRing = false,
    this.isOnline = false,
  });

  final String initials;
  final ImageProvider<Object>? imageProvider;
  final double size;
  final bool showRing;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final ringPadding = showRing ? 3.0 : 0.0;
    final innerSize = size - ringPadding * 2;
    final dotSize = (size * 0.25).clamp(10.0, 16.0);

    return Semantics(
      image: true,
      label: isOnline ? '$initials avatar, online' : '$initials avatar',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              padding: EdgeInsets.all(ringPadding),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: showRing ? AppColors.avatarRingGradient : null,
                boxShadow: showRing
                    ? [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 16,
                          spreadRadius: -4,
                        ),
                      ]
                    : null,
              ),
              child: Container(
                width: innerSize,
                height: innerSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceOverlay,
                  border: showRing
                      ? Border.all(color: AppColors.surfaceVoid, width: 2)
                      : Border.all(color: AppColors.borderSubtle),
                  image: imageProvider == null
                      ? null
                      : DecorationImage(
                          image: imageProvider!,
                          fit: BoxFit.cover,
                        ),
                ),
                alignment: Alignment.center,
                child: imageProvider != null
                    ? null
                    : Text(
                        initials.toUpperCase(),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: innerSize * 0.34,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            if (isOnline)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: AppColors.online,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surfaceVoid, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
