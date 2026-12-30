import 'package:flutter/material.dart';

/// Semantic color palette for `yappp` — calm, intimate twilight-dark canvas
/// paired with soft pastel accents inspired by *Chat, Connect, Create*.
final class AppColors {
  const AppColors._();

  // Calm twilight-slate surface stack
  static const Color surfaceVoid = Color(0xFF0E0F16);
  static const Color surfaceBase = Color(0xFF13151F);
  static const Color surfaceElevated = Color(0xFF1A1D2B);
  static const Color surfaceOverlay = Color(0xFF232738);
  static const Color surfaceGlass = Color(0xA61C1F2E);

  // Soft hairline borders
  static const Color borderSubtle = Color(0x1CFFFFFF);
  static const Color borderStrong = Color(0x2EFFFFFF);

  // Warm readable typography
  static const Color textPrimary = Color(0xFFF7F5F2);
  static const Color textSecondary = Color(0xFFB5B7C7);
  static const Color textMuted = Color(0xFF7D8198);

  // Calm pastel accents (Chat / Connect / Create)
  static const Color primary = Color(0xFFC4B5FD); // Soft lavender (Chat)
  static const Color primaryBright = Color(0xFFD8CEFF);
  static const Color primaryInk = Color(0xFF1B1530);

  static const Color secondary = Color(0xFFA7E8D8); // Misty mint (Connect)
  static const Color tertiary = Color(0xFFF9C6C9); // Blush peach (Create)
  static const Color sky = Color(0xFFB8DAFF); // Soft sky

  // Semantic status
  static const Color online = Color(0xFF8CE2BD);
  static const Color warning = Color(0xFFF8D09B);
  static const Color danger = Color(0xFFF5A3AC);

  // Message bubbles
  static const Color outgoingBubbleStart = Color(0xFF9F8CE8);
  static const Color outgoingBubbleEnd = Color(0xFFC4B5FD);
  static const Color incomingBubble = Color(0xFF1E2232);

  // Soft tactile gradients
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFC4B5FD), Color(0xFFA7E8D8)],
  );

  static const LinearGradient outgoingBubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [outgoingBubbleStart, outgoingBubbleEnd],
  );

  static const LinearGradient avatarRingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, tertiary, secondary],
  );

  // Calm ambient glows per section
  static const RadialGradient heroAmbientGlow = RadialGradient(
    radius: 0.95,
    colors: [Color(0x33C4B5FD), Color(0x18F9C6C9), Color(0x000E0F16)],
  );

  static const RadialGradient chatAmbientGlow = RadialGradient(
    radius: 0.9,
    colors: [Color(0x3BC4B5FD), Color(0x1AB8DAFF), Color(0x000E0F16)],
  );

  static const RadialGradient connectAmbientGlow = RadialGradient(
    radius: 0.9,
    colors: [Color(0x38A7E8D8), Color(0x1AB8DAFF), Color(0x000E0F16)],
  );

  static const RadialGradient createAmbientGlow = RadialGradient(
    radius: 0.9,
    colors: [Color(0x3BF9C6C9), Color(0x1AC4B5FD), Color(0x000E0F16)],
  );
}
