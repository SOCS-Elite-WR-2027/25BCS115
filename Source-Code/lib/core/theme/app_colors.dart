import 'package:flutter/material.dart';

/// Brand and WCAG-checked semantic colors for AccessAudit.
class AppColors {
  AppColors._();

  static const Color deepNavy = Color(0xFF0B1F3A);
  static const Color actionBlue = Color(0xFF2563EB);
  static const Color skyAccent = Color(0xFF60A5FA);

  // Light surfaces
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightMutedText = Color(0xFF475569);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkSurfaceElevated = Color(0xFF273449);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkMutedText = Color(0xFF94A3B8);

  // Status & severity (WCAG AA legible)
  static const Color passGreen = Color(0xFF15803D);
  static const Color passGreenDark = Color(0xFF4ADE80);
  static const Color critical = Color(0xFFB91C1C);
  static const Color criticalBg = Color(0xFFFEE2E2);
  static const Color serious = Color(0xFFC2410C);
  static const Color seriousBg = Color(0xFFFFEDD5);
  static const Color moderate = Color(0xFFA16207);
  static const Color moderateBg = Color(0xFFFEF3C7);
  static const Color minor = Color(0xFF1D4ED8);
  static const Color minorBg = Color(0xFFDBEAFE);

  static Color severityColor(String severity, {bool dark = false}) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return dark ? const Color(0xFFF87171) : critical;
      case 'serious':
        return dark ? const Color(0xFFFB923C) : serious;
      case 'moderate':
        return dark ? const Color(0xFFFACC15) : moderate;
      case 'minor':
        return dark ? skyAccent : minor;
      default:
        return dark ? darkMutedText : lightMutedText;
    }
  }

  static Color severityBackground(String severity, {bool dark = false}) {
    final c = severityColor(severity, dark: dark);
    if (dark) return c.withValues(alpha: 0.16);
    switch (severity.toLowerCase()) {
      case 'critical':
        return criticalBg;
      case 'serious':
        return seriousBg;
      case 'moderate':
        return moderateBg;
      case 'minor':
        return minorBg;
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  static Color scoreColor(int? score, {bool dark = false}) {
    if (score == null) return dark ? darkMutedText : lightMutedText;
    if (score >= 85) return dark ? passGreenDark : passGreen;
    if (score >= 65) return dark ? const Color(0xFFFACC15) : moderate;
    if (score >= 45) return dark ? const Color(0xFFFB923C) : serious;
    return dark ? const Color(0xFFF87171) : critical;
  }
}
