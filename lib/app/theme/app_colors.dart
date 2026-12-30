import 'package:flutter/material.dart';

/// Semantic color palette for `yappp`:
/// **Obsidian black & luminous pink glassmorphism** with subtle ambient glows.
final class AppColors {
  const AppColors._();

  // Deep obsidian surfaces
  static const Color surfaceVoid = Color(0xFF070609);
  static const Color surfaceBase = Color(0xFF0D0A11);
  static const Color surfaceElevated = Color(0xFF17121D);
  static const Color surfaceOverlay = Color(0xFF22192A);
  static const Color surfaceGlass = Color(0x14FFFFFF);

  // Subtle glass & pink-tinted borders
  static const Color borderSubtle = Color(0x1FFFFFFF);
  static const Color borderStrong = Color(0x40FF5FA2);

  // High-contrast crisp typography on dark glass
  static const Color textPrimary = Color(0xFFF9F3F7);
  static const Color textSecondary = Color(0xFFC2B1BC);
  static const Color textMuted = Color(0xFF8A7A85);

  // Luminous pink & obsidian accents
  static const Color primary = Color(0xFFFF5FA2); // Vivid glass pink
  static const Color primaryBright = Color(0xFFFF8CC2);
  static const Color primarySoft = Color(0xFF2B1522); // Deep rose glass tint
  static const Color primaryInk = Color(0xFF0B070C);

  static const Color charcoal = Color(0xFF141018);
  static const Color secondary = Color(0xFFD28CFF); // Soft orchid accent
  static const Color tertiary = Color(0xFFFF9DBB); // Warm blush pink
  static const Color sky = Color(0xFF89B4F8);

  // Semantic status
  static const Color online = Color(0xFF39E09C);
  static const Color warning = Color(0xFFFFB454);
  static const Color danger = Color(0xFFFF5C77);

  // Message bubbles
  static const Color outgoingBubbleStart = Color(0xFFFF4D97);
  static const Color outgoingBubbleEnd = Color(0xFFB3377B);
  static const Color incomingBubble = Color(0x1FFFFFFF);

  // Ambient black-to-deep-rose canvas gradient
  static const LinearGradient canvasGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.42, 0.78, 1.0],
    colors: [
      Color(0xFF1D0D18),
      Color(0xFF0D0810),
      Color(0xFF08060A),
      Color(0xFF170B14),
    ],
  );

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5FA2), Color(0xFFB3377B)],
  );

  static const LinearGradient outgoingBubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [outgoingBubbleStart, outgoingBubbleEnd],
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8CC2), Color(0xFFFF5FA2), Color(0xFFD28CFF)],
  );

  // Ambient pink glows (for hero sections, onboarding, auth, empty states)
  static const RadialGradient heroAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x55FF5FA2), Color(0x22B3377B), Color(0x00070609)],
  );

  static const RadialGradient chatAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x44FF5FA2), Color(0x1ED28CFF), Color(0x00070609)],
  );

  static const RadialGradient connectAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x3CD28CFF), Color(0x22FF5FA2), Color(0x00070609)],
  );

  static const RadialGradient createAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x48FF5FA2), Color(0x1C7C2858), Color(0x00070609)],
  );

  // Dark rose-tinted bento card palette
  static const List<Color> postCardPalette = [
    Color(0xFF281623),
    Color(0xFF1F172B),
    Color(0xFF2D1924),
    Color(0xFF181C28),
  ];
}
