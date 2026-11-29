import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color background = Color(0xFF05070D);
  static const Color backgroundAlt = Color(0xFF070C16);
  static const Color surface = Color(0xFF0B1120);
  static const Color surfaceHigh = Color(0xFF111B2E);
  static const Color surfaceHighest = Color(0xFF17243C);
  static const Color border = Color(0xFF1C2C47);
  static const Color borderSoft = Color(0xFF142139);

  static const Color primary = Color(0xFF2F6BFF);
  static const Color primaryDark = Color(0xFF1B45B8);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color cyanSoft = Color(0xFF6FF3FF);
  static const Color textPrimary = Color(0xFFF2F6FF);
  static const Color textSecondary = Color(0xFF8FA3C4);
  static const Color textMuted = Color(0xFF5B6C88);

  static const Color success = Color(0xFF00E676);
  static const Color warning = Color(0xFFFFB020);
  static const Color danger = Color(0xFFFF3D5A);
  static const Color info = Color(0xFF7C9CFF);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, cyan],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF10204A), Color(0xFF0A1222), Color(0xFF0B1B33)],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF081020), background],
  );

  static Color signalColor(int? rssi) {
    if (rssi == null) return textMuted;
    if (rssi >= -55) return success;
    if (rssi >= -67) return cyan;
    if (rssi >= -75) return warning;
    return danger;
  }

  static Color riskColor(String severity) {
    switch (severity) {
      case 'critical':
        return danger;
      case 'high':
        return const Color(0xFFFF7043);
      case 'medium':
        return warning;
      case 'low':
        return info;
      default:
        return textSecondary;
    }
  }
}
