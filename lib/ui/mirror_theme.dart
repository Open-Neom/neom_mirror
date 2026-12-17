import 'package:flutter/material.dart';

/// Broadcast-grade dark slate & cyan/amber telemetry palette for `neom_mirror`.
class MirrorTheme {
  MirrorTheme._();

  static const Color background = Color(0xFF060E12);
  static const Color surface = Color(0xFF0A171D);
  static const Color surfaceElevated = Color(0xFF0F222B);
  static const Color border = Color(0xFF1A3A47);
  static const Color borderBright = Color(0xFF28586B);

  static const Color cyan = Color(0xFF5EE7EC);
  static const Color cyanSoft = Color(0xFF2E9EA6);
  static const Color amber = Color(0xFFE6AC45);
  static const Color amberSoft = Color(0x55E6AC45);
  static const Color sage = Color(0xFFA7E39D);
  static const Color coral = Color(0xFFE86A5A);

  static const Color textPrimary = Color(0xFFF1F7F9);
  static const Color textSecondary = Color(0xFF8EA9B5);
  static const Color textMuted = Color(0xFF5D7A87);

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle labelStyle({Color color = textSecondary, double size = 11}) =>
      TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.15,
      );

  static TextStyle metricStyle({
    Color color = textPrimary,
    double size = 28,
    FontWeight weight = FontWeight.w700,
  }) =>
      TextStyle(
        color: color,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: -0.3,
        fontFeatures: tabularFigures,
      );

  static TextStyle monoStyle({
    Color color = textSecondary,
    double size = 12,
    FontWeight weight = FontWeight.w500,
  }) =>
      TextStyle(
        color: color,
        fontSize: size,
        fontWeight: weight,
        fontFeatures: tabularFigures,
      );
}
