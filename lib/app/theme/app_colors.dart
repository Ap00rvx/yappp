import 'package:flutter/material.dart';

/// Semantic color palette matching the uploaded *Your Journey With Friends*
/// concept: airy blush-pink gradient canvas, pure white rounded cards,
/// crisp charcoal ink, and dusty-rose accents.
final class AppColors {
  const AppColors._();

  // Light airy blush-to-cream canvas & surfaces
  static const Color surfaceVoid = Color(0xFFF6F2F4);
  static const Color surfaceBase = Color(0xFFF8F4F6);
  static const Color surfaceElevated = Color(0xFFFFFFFF);
  static const Color surfaceOverlay = Color(0xFFF3E6EC);
  static const Color surfaceGlass = Color(0xF5FFFFFF);

  // Subtle borders & dividers
  static const Color borderSubtle = Color(0x141A181B);
  static const Color borderStrong = Color(0x241A181B);

  // Crisp charcoal typography
  static const Color textPrimary = Color(0xFF1A181B);
  static const Color textSecondary = Color(0xFF6B656B);
  static const Color textMuted = Color(0xFF989098);

  // Signature blush / dusty-rose & charcoal accents
  static const Color primary = Color(0xFFC86B8E); // Dusty rose
  static const Color primaryBright = Color(0xFFE089AA);
  static const Color primarySoft = Color(0xFFF7E1EA);
  static const Color primaryInk = Color(0xFFFFFFFF);

  static const Color charcoal = Color(0xFF1A181B);
  static const Color secondary = Color(0xFF9BB2C4); // Calm dusty blue
  static const Color tertiary = Color(0xFFA7B5A5); // Soft muted sage
  static const Color sky = Color(0xFFB8CAD8);

  // Semantic status
  static const Color online = Color(0xFF39B582);
  static const Color warning = Color(0xFFE59B3E);
  static const Color danger = Color(0xFFD95367);

  // Message bubbles
  static const Color outgoingBubbleStart = Color(0xFF1A181B);
  static const Color outgoingBubbleEnd = Color(0xFF2D2A30);
  static const Color incomingBubble = Color(0xFFFFFFFF);

  // Gradients matching the soft blush header fade
  static const LinearGradient canvasGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.34, 1.0],
    colors: [Color(0xFFF7DAE6), Color(0xFFF7ECF1), Color(0xFFF5F3F4)],
  );

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1A181B), Color(0xFF332E36)],
  );

  static const LinearGradient outgoingBubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [outgoingBubbleStart, outgoingBubbleEnd],
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8A4BF), Color(0xFFC86B8E), Color(0xFF9BB2C4)],
  );

  // Soft blush ambient glows (for onboarding/auth/empty sections)
  static const RadialGradient heroAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x88F7CFE0), Color(0x33E9D8F2), Color(0x00F6F2F4)],
  );

  static const RadialGradient chatAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x80F6D4E3), Color(0x28D4E2EE), Color(0x00F6F2F4)],
  );

  static const RadialGradient connectAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x66C7DDE8), Color(0x33F6D8E5), Color(0x00F6F2F4)],
  );

  static const RadialGradient createAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x70F7DCE6), Color(0x28DFE6DC), Color(0x00F6F2F4)],
  );

  // Moment grid card colors
  static const List<Color> postCardPalette = [
    Color(0xFF6B8196),
    Color(0xFF9EB4C4),
    Color(0xFF7D8C85),
    Color(0xFF8C7B88),
  ];
}
