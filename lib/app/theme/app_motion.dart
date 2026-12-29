import 'package:flutter/material.dart';

/// Standard Flutter-native animation durations and curves.
final class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration pulse = Duration(milliseconds: 1600);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuart;
  static const Curve snappy = Curves.easeOutBack;

  /// Returns [Duration.zero] when the platform requests reduced motion.
  static Duration effective(BuildContext context, Duration base) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
  }
}
