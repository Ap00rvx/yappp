import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/components/glass_surface.dart';

/// Calm, tactile 3-slide onboarding inspired by *Chat, Connect, Create*.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  static const _slides = [
    _OnboardingSlideData(
      eyebrow: 'Chat',
      title: 'Slow down the noise,\nkeep the real talks.',
      description:
          'Thoughtful messages and quick voice notes in a calm space built for people who matter.',
      accent: AppColors.primary,
      glow: AppColors.chatAmbientGlow,
    ),
    _OnboardingSlideData(
      eyebrow: 'Connect',
      title: 'Small circles,\ncloser energy.',
      description:
          'Share everyday moments without chasing likes, feeds, or loud metrics.',
      accent: AppColors.secondary,
      glow: AppColors.connectAmbientGlow,
    ),
    _OnboardingSlideData(
      eyebrow: 'Create',
      title: 'Turn fleeting thoughts\ninto shared memories.',
      description:
          'Drop a note, a voice memo, or a snapshot and build memories together.',
      accent: AppColors.tertiary,
      glow: AppColors.createAmbientGlow,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToAuth() {
    context.go(AppRoutes.authPath);
  }

  void _next() {
    if (_index < _slides.length - 1) {
      _pageController.nextPage(
        duration: AppMotion.effective(context, AppMotion.slow),
        curve: AppMotion.emphasized,
      );
    } else {
      _goToAuth();
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _slides[_index];
    final textTheme = Theme.of(context).textTheme;
    final isLast = _index == _slides.length - 1;

    return Scaffold(
      body: Stack(
        children: [
          AnimatedContainer(
            duration: AppMotion.effective(context, AppMotion.slow),
            curve: AppMotion.standard,
            decoration: BoxDecoration(gradient: active.glow),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'yappp',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (!isLast)
                        TextButton(
                          onPressed: _goToAuth,
                          child: Text(
                            'Skip',
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 48),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (value) => setState(() => _index = value),
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        return _SlideBody(
                          data: slide,
                          illustration: switch (index) {
                            0 => const _ChatPreviewCard(),
                            1 => const _ConnectPreviewCard(),
                            _ => const _CreatePreviewCard(),
                          },
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: AppMotion.effective(
                            context,
                            AppMotion.normal,
                          ),
                          curve: AppMotion.standard,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _index ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? active.accent
                                : AppColors.borderStrong,
                            borderRadius: AppRadii.borderPill,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: isLast ? 'Get started' : 'Next',
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onPressed: _next,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextButton(
                    onPressed: _goToAuth,
                    child: Text(
                      'I already have an account',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.accent,
    required this.glow,
  });

  final String eyebrow;
  final String title;
  final String description;
  final Color accent;
  final RadialGradient glow;
}

class _SlideBody extends StatelessWidget {
  const _SlideBody({required this.data, required this.illustration});

  final _OnboardingSlideData data;
  final Widget illustration;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: illustration),
            const SizedBox(height: AppSpacing.xl),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: data.accent.withValues(alpha: 0.16),
                borderRadius: AppRadii.borderPill,
                border: Border.all(color: data.accent.withValues(alpha: 0.35)),
              ),
              child: Text(
                data.eyebrow,
                style: textTheme.labelSmall?.copyWith(
                  color: data.accent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(data.title, style: textTheme.displaySmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              data.description,
              style: textTheme.bodyLarge?.copyWith(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatPreviewCard extends StatelessWidget {
  const _ChatPreviewCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: GlassSurface(
        glowColor: AppColors.primary,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                AppAvatar(
                  initials: 'MI',
                  size: 36,
                  showRing: true,
                  isOnline: true,
                ),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mira',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'just now · quiet circle',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: AppColors.incomingBubble,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                  bottomLeft: Radius.circular(6),
                ),
              ),
              child: Text(
                'Coffee walk after rain?',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.24),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(6),
                  ),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.graphic_eq_rounded,
                      size: 18,
                      color: AppColors.primaryBright,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '0:14 voice note',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectPreviewCard extends StatelessWidget {
  const _ConnectPreviewCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: GlassSurface(
        glowColor: AppColors.secondary,
        child: Column(
          children: [
            const SizedBox(
              height: 70,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: 48,
                    child: AppAvatar(initials: 'AR', size: 54, isOnline: true),
                  ),
                  Positioned(
                    right: 48,
                    child: AppAvatar(initials: 'KT', size: 54),
                  ),
                  AppAvatar(
                    initials: 'SA',
                    size: 66,
                    showRing: true,
                    isOnline: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Sunday Film Club', style: textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '5 close friends · no public metrics',
              style: textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              children: [
                for (final label in const ['Cozy', 'Music', 'Late night'])
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.14),
                      borderRadius: AppRadii.borderPill,
                    ),
                    child: Text(
                      label,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatePreviewCard extends StatelessWidget {
  const _CreatePreviewCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: GlassSurface(
        glowColor: AppColors.tertiary,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 92,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: AppRadii.borderLg,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.tertiary.withValues(alpha: 0.35),
                    AppColors.primary.withValues(alpha: 0.28),
                    AppColors.sky.withValues(alpha: 0.22),
                  ],
                ),
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              alignment: Alignment.bottomLeft,
              child: Text(
                '“Saved a golden-hour frame for the group.”',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (final emoji in const ['🤍 3', '✨ 2', '🌿 1'])
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceOverlay,
                      borderRadius: AppRadii.borderPill,
                    ),
                    child: Text(
                      emoji,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
