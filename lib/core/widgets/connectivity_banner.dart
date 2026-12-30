import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';
import '../networking/connectivity/connectivity_monitor.dart';

/// Subtle Flutter-native banner shown whenever backend reachability is lost.
class ConnectivityBanner extends StatefulWidget {
  const ConnectivityBanner({super.key, required this.monitor});

  final ConnectivityMonitor monitor;

  @override
  State<ConnectivityBanner> createState() => _ConnectivityBannerState();
}

class _ConnectivityBannerState extends State<ConnectivityBanner> {
  late AppConnectivityStatus _status = widget.monitor.currentStatus;
  StreamSubscription<AppConnectivityStatus>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.monitor.statusStream.listen((next) {
      if (mounted) {
        setState(() => _status = next);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVisible = _status != AppConnectivityStatus.online;
    final label = _status == AppConnectivityStatus.offline
        ? 'Offline — messages will send when back online'
        : 'Trying to reach yappp…';
    final color = _status == AppConnectivityStatus.offline
        ? AppColors.warning
        : AppColors.tertiary;

    return AnimatedSize(
      duration: AppMotion.effective(context, AppMotion.normal),
      curve: AppMotion.standard,
      child: !isVisible
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              label: label,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  0,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: AppRadii.borderPill,
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _status == AppConnectivityStatus.offline
                          ? Icons.wifi_off_rounded
                          : Icons.cloud_off_rounded,
                      size: 16,
                      color: color,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
