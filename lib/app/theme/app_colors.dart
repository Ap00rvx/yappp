import 'package:flutter/material.dart';

/// Semantic color palette for `yappp` — dark-first, obsidian layered surfaces
/// with expressive electric violet, cyan, and coral accents.
final class AppColors {
  const AppColors._();

  // Core obsidian surface stack
  static const Color surfaceVoid = Color(0xFF07070B);
  static const Color surfaceBase = Color(0xFF0D0E14);
  static const Color surfaceElevated = Color(0xFF151722);
  static const Color surfaceOverlay = Color(0xFF1D2030);
  static const Color surfaceGlass = Color(0xCC151722);

  // Subtle borders & dividers
  static const Color borderSubtle = Color(0x1AFFFFFF);
  static const Color borderStrong = Color(0x33FFFFFF);

  // Typography
  static const Color textPrimary = Color(0xFFF6F7FB);
  static const Color textSecondary = Color(0xFFA4A8BD);
  static const Color textMuted = Color(0xFF6C718A);

  // Expressive brand accents
  static const Color primary = Color(0xFF7C5CFF);
  static const Color primaryBright = Color(0xFF9F87FF);
  static const Color secondary = Color(0xFF22D3EE);
  static const Color tertiary = Color(0xFFFF5C8A);

  // Semantic status
  static const Color online = Color(0xFF2EE59D);
  static const Color warning = Color(0xFFFFB547);
  static const Color danger = Color(0xFFFF5A6A);

  // Message bubbles
  static const Color outgoingBubbleStart = Color(0xFF6D4AFF);
  static const Color outgoingBubbleEnd = Color(0xFF9048FF);
  static const Color incomingBubble = Color(0xFF191B28);

  // Expressive gradients
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, secondary],
  );

  static const LinearGradient outgoingBubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [outgoingBubbleStart, outgoingBubbleEnd],
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBright, tertiary, secondary],
  );

  static const RadialGradient heroAmbientGlow = RadialGradient(
    radius: 0.9,
    colors: [Color(0x407C5CFF), Color(0x1A22D3EE), Color(0x0007070B)],
  );
}
