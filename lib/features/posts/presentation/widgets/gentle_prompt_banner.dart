import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';

/// Calm rotating reflection prompt with a Flutter-native typewriter effect
/// and subtle breathing sparkle icon. Respects reduced-motion preferences.
class GentlePromptBanner extends StatefulWidget {
  const GentlePromptBanner({super.key, required this.onTapPrompt});

  final ValueChanged<String> onTapPrompt;

  static const List<String> prompts = [
    'What felt light today?',
    'A quiet thought before bed…',
    "Something you're glad you noticed?",
    'Save a small moment for your circle.',
    'What song feels like right now?',
    'A tiny win worth remembering?',
  ];

  @override
  State<GentlePromptBanner> createState() => _GentlePromptBannerState();
}

class _GentlePromptBannerState extends State<GentlePromptBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  Timer? _typeTimer;
  int _promptIndex = 0;
  int _charCount = 0;
  bool _deleting = false;
  bool _cursorVisible = true;
  Timer? _cursorTimer;

  String get _activePrompt => GentlePromptBanner.prompts[_promptIndex];

  @override
  void initState() {
    super.initState();
    _scheduleNextTick(const Duration(milliseconds: 120));
    _cursorTimer = Timer.periodic(const Duration(milliseconds: 520), (_) {
      if (mounted) setState(() => _cursorVisible = !_cursorVisible);
    });
  }

  void _scheduleNextTick(Duration delay) {
    _typeTimer?.cancel();
    _typeTimer = Timer(delay, _tick);
  }

  void _tick() {
    if (!mounted) return;
    final full = _activePrompt;

    if (!_deleting) {
      if (_charCount < full.length) {
        setState(() => _charCount++);
        _scheduleNextTick(const Duration(milliseconds: 48));
      } else {
        // Rest so the user can read the prompt calmly.
        _deleting = true;
        _scheduleNextTick(const Duration(milliseconds: 2600));
      }
    } else {
      if (_charCount > 0) {
        setState(() => _charCount--);
        _scheduleNextTick(const Duration(milliseconds: 24));
      } else {
        _deleting = false;
        _promptIndex = (_promptIndex + 1) % GentlePromptBanner.prompts.length;
        _scheduleNextTick(const Duration(milliseconds: 360));
      }
    }
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _cursorTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final displayed = reducedMotion
        ? _activePrompt
        : _activePrompt.substring(0, _charCount.clamp(0, _activePrompt.length));
    final textTheme = Theme.of(context).textTheme;

    return GestureDetector(
      onTap: () => widget.onTapPrompt(_activePrompt),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.72),
          borderRadius: AppRadii.borderPill,
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            ScaleTransition(
              scale: reducedMotion
                  ? const AlwaysStoppedAnimation<double>(1)
                  : Tween<double>(begin: 0.9, end: 1.12).animate(
                      CurvedAnimation(
                        parent: _pulseController,
                        curve: Curves.easeInOut,
                      ),
                    ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: displayed,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (!reducedMotion)
                      TextSpan(
                        text: '│',
                        style: TextStyle(
                          color: _cursorVisible
                              ? AppColors.primary
                              : Colors.transparent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Tap',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
