// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

class BrainTypography {
  const BrainTypography._();

  static const String defaultFontFamily = 'Inter';

  static const List<String> availableFamilies = [
    'Inter',
    'Roboto',
    'Nunito',
    'Lora',
    'Poppins',
  ];

  static const List<String> emojiFallback = [
    'Apple Color Emoji',
    'Noto Color Emoji',
    'Segoe UI Emoji',
  ];

  static String _fontFamily = defaultFontFamily;

  static String get currentFontFamily => _fontFamily;

  static void updateFontFamily(String family) {
    _fontFamily = availableFamilies.contains(family)
        ? family
        : defaultFontFamily;
  }

  static TextTheme build({
    required TextTheme baseTextTheme,
    bool isLight = true,
    String? fontFamily,
  }) {
    return _withEmojiFallback(
      _applyFamily(baseTextTheme, fontFamily ?? _fontFamily),
      emojiFallback,
    );
  }

  static TextStyle of(BuildContext context) {
    final ambient = DefaultTextStyle.of(context).style;
    return ambient.copyWith(
      fontFamily: _fontFamily,
      fontFamilyFallback: [
        ...?ambient.fontFamilyFallback,
        ...emojiFallback,
      ],
    );
  }

  static TextStyle style(
    BuildContext context, {
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    FontStyle? fontStyle,
    TextDecoration? decoration,
  }) =>
      of(context).copyWith(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
        fontStyle: fontStyle,
        decoration: decoration,
      );

  static TextTheme _applyFamily(TextTheme theme, String fontFamily) {
    return TextTheme(
      displayLarge: theme.displayLarge?.copyWith(fontFamily: fontFamily),
      displayMedium: theme.displayMedium?.copyWith(fontFamily: fontFamily),
      displaySmall: theme.displaySmall?.copyWith(fontFamily: fontFamily),
      headlineLarge: theme.headlineLarge?.copyWith(fontFamily: fontFamily),
      headlineMedium: theme.headlineMedium?.copyWith(fontFamily: fontFamily),
      headlineSmall: theme.headlineSmall?.copyWith(fontFamily: fontFamily),
      titleLarge: theme.titleLarge?.copyWith(fontFamily: fontFamily),
      titleMedium: theme.titleMedium?.copyWith(fontFamily: fontFamily),
      titleSmall: theme.titleSmall?.copyWith(fontFamily: fontFamily),
      bodyLarge: theme.bodyLarge?.copyWith(fontFamily: fontFamily),
      bodyMedium: theme.bodyMedium?.copyWith(fontFamily: fontFamily),
      bodySmall: theme.bodySmall?.copyWith(fontFamily: fontFamily),
      labelLarge: theme.labelLarge?.copyWith(fontFamily: fontFamily),
      labelMedium: theme.labelMedium?.copyWith(fontFamily: fontFamily),
      labelSmall: theme.labelSmall?.copyWith(fontFamily: fontFamily),
    );
  }

  static TextTheme _withEmojiFallback(TextTheme theme, List<String> fallback) {
    return TextTheme(
      displayLarge: _addFallback(theme.displayLarge, fallback),
      displayMedium: _addFallback(theme.displayMedium, fallback),
      displaySmall: _addFallback(theme.displaySmall, fallback),
      headlineLarge: _addFallback(theme.headlineLarge, fallback),
      headlineMedium: _addFallback(theme.headlineMedium, fallback),
      headlineSmall: _addFallback(theme.headlineSmall, fallback),
      titleLarge: _addFallback(theme.titleLarge, fallback),
      titleMedium: _addFallback(theme.titleMedium, fallback),
      titleSmall: _addFallback(theme.titleSmall, fallback),
      bodyLarge: _addFallback(theme.bodyLarge, fallback),
      bodyMedium: _addFallback(theme.bodyMedium, fallback),
      bodySmall: _addFallback(theme.bodySmall, fallback),
      labelLarge: _addFallback(theme.labelLarge, fallback),
      labelMedium: _addFallback(theme.labelMedium, fallback),
      labelSmall: _addFallback(theme.labelSmall, fallback),
    );
  }

  static TextStyle _addFallback(TextStyle? style, List<String> fallback) {
    if (style == null) return const TextStyle();
    return style.copyWith(
      fontFamilyFallback: [
        ...?style.fontFamilyFallback,
        ...fallback,
      ],
    );
  }

  static TextStyle get sectionTitle => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        fontFamily: _fontFamily,
        fontFamilyFallback: emojiFallback,
      );
}

/// Single source of truth for the in-app text-scale preference.
///
/// The slider in Settings, the persisted value and the app-level
/// `MediaQuery` override all share these bounds, so the UI can never store a
/// scale it is unable to render.
class BrainFontScale {
  const BrainFontScale._();

  static const double min = 0.8;
  static const double max = 1.15;

  /// Upper bound once the OS accessibility scale is multiplied in.
  static const double maxWithPlatformScale = 1.5;

  static double clamp(double scale) => scale.clamp(min, max);
}
