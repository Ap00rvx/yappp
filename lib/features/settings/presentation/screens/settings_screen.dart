import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';

/// Calm privacy & preference settings screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _readReceipts = true;
  bool _typingIndicators = true;
  bool _onlineStatus = true;
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.createAmbientGlow),
            ),
          ),
          ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(
                'Privacy',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              GlassSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  children: [
                    _ToggleRow(
                      title: 'Read receipts',
                      subtitle: 'Let friends know when you saw a note',
                      value: _readReceipts,
                      onChanged: (v) => setState(() => _readReceipts = v),
                    ),
                    const Divider(),
                    _ToggleRow(
                      title: 'Typing indicators',
                      subtitle: 'Share subtle typing state in active chats',
                      value: _typingIndicators,
                      onChanged: (v) => setState(() => _typingIndicators = v),
                    ),
                    const Divider(),
                    _ToggleRow(
                      title: 'Online presence',
                      subtitle: 'Show when you are around in your circle',
                      value: _onlineStatus,
                      onChanged: (v) => setState(() => _onlineStatus = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Notifications',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              GlassSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: _ToggleRow(
                  title: 'Push notifications',
                  subtitle: 'Quiet alerts when new notes arrive (FCM in prod)',
                  value: _notifications,
                  onChanged: (v) => setState(() => _notifications = v),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              GlassSurface(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('yappp', style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Version 0.1.0 · Private by design',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Sign out',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () =>
                    context.read<AuthBloc>().add(const AuthSignOutRequested()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      activeTrackColor: AppColors.primary,
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
