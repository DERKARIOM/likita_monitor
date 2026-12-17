import 'package:flutter/material.dart';

/// Palette inspired by the Figma mockups. Status colors are always paired
/// with a text label in the UI, never used alone.
abstract final class AppColors {
  static const primary = Color(0xFF1558D6);
  static const navy = Color(0xFF0F1E3C);
  static const background = Color(0xFFF3F5F9);
  static const surface = Colors.white;
  static const border = Color(0xFFE2E6EE);
  static const textPrimary = Color(0xFF14213D);
  static const textSecondary = Color(0xFF5B6478);

  static const critical = Color(0xFFD32F2F);
  static const criticalSurface = Color(0xFFFDECEC);
  static const technical = Color(0xFFB45F06);
  static const technicalSurface = Color(0xFFFFF4E0);
  static const stable = Color(0xFF1E8E4E);
  static const stableSurface = Color(0xFFE6F6EC);
  static const neutral = Color(0xFF6B7385);
  static const neutralSurface = Color(0xFFEEF0F4);

  static const spo2 = Color(0xFF1A8FB8);
  static const temperature = Color(0xFF5A54D6);
}
