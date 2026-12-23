// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../models/task.dart';
import 'design/tokens.dart';
import 'design/app_colors.dart';
import 'design/typography.dart';

class BrainTheme {
  static Brightness _brightness = Brightness.dark;
  static Color _accentColor = const Color(0xFF9D4EDD);
  static bool _compactMode = false;
  static bool _reduceMotion = false;
  static double _animationSpeed = 1.0;
  static bool _oledBlack = false;
  static bool _reduceTransparency = false;
  static ThemeData? _cachedLightTheme;
  static ThemeData? _cachedDarkTheme;

  static const double cornerRadiusMin = 0.0;
  static const double cornerRadiusMax = 8.0;
  static const double animationSpeedMin = 0.25;
  static const double animationSpeedMax = 4.0;

  static void updateBrightness(Brightness brightness) {
    _brightness = brightness;
    _invalidateThemeCache();
  }

  static void updateAccentColor(Color color) {
    _accentColor = color;
    _invalidateThemeCache();
  }

  static void updateCompactMode(bool value) {
    _compactMode = value;
    _invalidateThemeCache();
  }

  static void updateReduceMotion(bool value) {
    _reduceMotion = value;
    _invalidateThemeCache();
  }

  static void updateCornerRadius(double value) {
    BrainRadius.scaleFactor = value.isNaN || value.isInfinite
        ? 1.0
        : value.clamp(cornerRadiusMin, cornerRadiusMax);
    _invalidateThemeCache();
  }

  static void updateAnimationSpeed(double value) {
    _animationSpeed = value.isNaN || value.isInfinite
        ? 1.0
        : value.clamp(animationSpeedMin, animationSpeedMax);
    _invalidateThemeCache();
  }

  static void updateOledBlack(bool value) {
    _oledBlack = value;
    _invalidateThemeCache();
  }

  static void updateReduceTransparency(bool value) {
    _reduceTransparency = value;
    _invalidateThemeCache();
  }

  /// Changes the bundled font family used by every [TextTheme].
  ///
  /// `BrainTypography.updateFontFamily` alone only moved a static: the cached
  /// `ThemeData` kept the old family, so choosing a font in Settings changed
  /// nothing on screen until the process restarted with a cold cache.
  static void updateFontFamily(String family) {
    BrainTypography.updateFontFamily(family);
    _invalidateThemeCache();
  }

  static void _invalidateThemeCache() {
    _cachedLightTheme = null;
    _cachedDarkTheme = null;
  }

  static double get cornerRadius => BrainRadius.scaleFactor;

  static double get animationSpeed => _animationSpeed;

  static bool get oledBlack => _oledBlack;

  static bool get reduceTransparency => _reduceTransparency;

  static Duration scaleDuration(Duration base) =>
      Duration(microseconds: (base.inMicroseconds / _animationSpeed).round());

  static double effectiveAlpha(double alpha) =>
      _reduceTransparency ? 1.0 : alpha.clamp(0.0, 1.0);

  static Color get currentAccent => _accentColor;

  static void tryUseDynamicColor(bool useDynamic) {
    if (useDynamic) {
      try {
        final scheme = ColorScheme.fromSeed(
          seedColor: _accentColor,
          brightness: _brightness,
        );
        _accentColor = scheme.primary;
        _invalidateThemeCache();
      } catch (_) {
        // Best-effort: if the seed cannot produce a scheme the previous
        // theme stays in place. A colour failure must not take the app down.
      }
    }
  }

  static bool get _isLight => _brightness == Brightness.light;

  // ─── TOKENS (re-exportados de design/tokens.dart) ─────────

  static const double radiusXs = BrainRadius.xs;
  static const double radiusSm = BrainRadius.sm;
  static const double radiusMd = BrainRadius.md;
  static const double radiusLg = BrainRadius.lg;
  static const double radiusXl = BrainRadius.xl;
  static const double radiusXxl = BrainRadius.xxl;
  static const double radiusFull = BrainRadius.full;

  static const double spaceXs = BrainSpacing.xs;
  static const double spaceSm = BrainSpacing.sm;
  static const double spaceMd = BrainSpacing.md;
  static const double spaceLg = BrainSpacing.lg;
  static const double spaceXl = BrainSpacing.xl;
  static const double spaceXxl = BrainSpacing.xxl;

  static const double elevationNone = BrainElevation.none;
  static const double elevationLow = BrainElevation.low;
  static const double elevationMed = BrainElevation.medium;
  static const double elevationHigh = BrainElevation.high;

  // ─── COLORS (delegan a tokens) ─────────────────────────────

  static Color get scaffoldBackground {
    if (!_isLight && _oledBlack) return const Color(0xFF000000);
    return _isLight ? const Color(0xFFF8F9FA) : const Color(0xFF09090B);
  }

  @Deprecated('Use scaffoldBackground instead')
  static Color get primaryDark => scaffoldBackground;
  static Color get surfaceDark =>
      _isLight ? const Color(0xFFF4F4F5) : const Color(0xFF141416);
  static Color get cardDark =>
      _isLight ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C20);
  static Color get borderDark =>
      _isLight ? const Color(0xFFE4E4E7) : const Color(0xFF27272A);

  static Color get accentPurple => const Color(0xFF9D4EDD);
  static Color accentOf(BuildContext context) => BrainColors.of(context).accent;
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color accentGreen = Color(0xFF10B981);
  static const Color accentOrange = Color(0xFFF59E0B);
  static const Color accentRed = Color(0xFFEF4444);
  static const Color accentPink = Color(0xFFEC4899);
  static const Color accentCyan = Color(0xFF06B6D4);

  // Read from BrainColors so a palette change cannot leave these getters (or
  // the ThemeData built below) on the old value. They used to repeat the hex
  // literals: two sources of truth for the same colour.
  static Color get textPrimary => _isLight
      ? BrainColors.light().textPrimary
      : BrainColors.dark().textPrimary;
  static Color get textSecondary => _isLight
      ? BrainColors.light().textSecondary
      : BrainColors.dark().textSecondary;
  static Color get textTertiary => _isLight
      ? BrainColors.light().textTertiary
      : BrainColors.dark().textTertiary;

  // ─── TYPOGRAPHY ────────────────────────────────────────────

  static TextTheme _buildTextTheme(TextTheme base) {
    return BrainTypography.build(baseTextTheme: base, isLight: _isLight);
  }

  // ─── THEME DATA ────────────────────────────────────────────

  static ThemeData get darkTheme =>
      _cachedDarkTheme ??= _buildTheme(Brightness.dark);

  static ThemeData get lightTheme =>
      _cachedLightTheme ??= _buildTheme(Brightness.light);

  static ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final colors = isLight
        ? BrainColors.light(accent: _accentColor)
        : BrainColors.dark(accent: _accentColor, oledBlack: _oledBlack);

    if (isLight) {
      return _createThemeData(
        brightness: Brightness.light,
        scaffoldBg: const Color(0xFFF8F9FA),
        surfaceBg: const Color(0xFFFFFFFF),
        appBarBg: const Color(0xFFFFFFFF).withValues(alpha: 0.8),
        cardBg: const Color(0xFFFFFFFF),
        borderColor: const Color(0xFFE4E4E7),
        textPrimary: colors.textPrimary,
        textSecondary: colors.textSecondary,
        textTertiary: colors.textTertiary,
        dialogBg: const Color(0xFFFFFFFF),
        bottomSheetBg: const Color(0xFFFFFFFF),
        navBarBg: const Color(0xFFFFFFFF),
        dividerColor: const Color(0xFFE4E4E7),
        inputFill: const Color(0xFFF8F9FA),
        chipBg: const Color(0xFFF8F9FA),
        otherBorderAlpha: 0.08,
        colors: colors,
      );
    }

    return _createThemeData(
      brightness: Brightness.dark,
      scaffoldBg: _oledBlack
          ? const Color(0xFF000000)
          : const Color(0xFF09090B),
      surfaceBg: const Color(0xFF141416),
      appBarBg: const Color(0xFF09090B).withValues(alpha: 0.8),
      cardBg: const Color(0xFF1C1C20),
      borderColor: const Color(0xFF27272A),
      textPrimary: colors.textPrimary,
      textSecondary: colors.textSecondary,
      textTertiary: colors.textTertiary,
      dialogBg: const Color(0xFF141416),
      bottomSheetBg: const Color(0xFF141416),
      navBarBg: const Color(0xFF09090B),
      dividerColor: const Color(0xFF27272A),
      inputFill: const Color(0xFF141416),
      chipBg: const Color(0xFF141416),
      otherBorderAlpha: 0.05,
      colors: colors,
    );
  }

  static ThemeData _createThemeData({
    required Brightness brightness,
    required Color scaffoldBg,
    required Color surfaceBg,
    required Color appBarBg,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color textTertiary,
    required Color dialogBg,
    required Color bottomSheetBg,
    required Color navBarBg,
    required Color dividerColor,
    required Color inputFill,
    required Color chipBg,
    required double otherBorderAlpha,
    required BrainColors colors,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: _compactMode
          ? VisualDensity.compact
          : VisualDensity.standard,
      splashFactory: _reduceMotion
          ? NoSplash.splashFactory
          : InkSplash.splashFactory,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: _buildTextTheme(
        brightness == Brightness.light
            ? ThemeData.light().textTheme
            : ThemeData.dark().textTheme,
      ),
      colorScheme: brightness == Brightness.light
          ? ColorScheme.light(
              primary: _accentColor,
              secondary: accentBlue,
              surface: surfaceBg,
              error: accentRed,
              onPrimary: colors.onAccent,
              onSecondary: Colors.white,
              onSurface: textPrimary,
            )
          : ColorScheme.dark(
              primary: _accentColor,
              secondary: accentBlue,
              surface: const Color(0xFF141416),
              error: accentRed,
              onPrimary: colors.onAccent,
              onSecondary: Colors.white,
              onSurface: const Color(0xFFFAFAFA),
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: BrainTypography.currentFontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
          side: BorderSide(
            color: brightness == Brightness.light
                ? Colors.black.withValues(alpha: otherBorderAlpha)
                : Colors.white.withValues(alpha: otherBorderAlpha),
            width: 1,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: _accentColor,
        foregroundColor: colors.onAccent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(BrainRadius.scale(14)),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          foregroundColor: colors.onAccent,
          backgroundColor: _accentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              BrainRadius.scale(BrainRadius.md),
            ),
          ),
          textStyle: TextStyle(
            fontFamily: BrainTypography.currentFontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              BrainRadius.scale(BrainRadius.md),
            ),
          ),
          side: BorderSide(color: _accentColor.withValues(alpha: 0.45)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.all(10),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          borderSide: BorderSide(
            color: brightness == Brightness.light
                ? Colors.black.withValues(alpha: otherBorderAlpha)
                : Colors.white.withValues(alpha: otherBorderAlpha),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          borderSide: BorderSide(
            color: brightness == Brightness.light
                ? Colors.black.withValues(alpha: otherBorderAlpha)
                : Colors.white.withValues(alpha: otherBorderAlpha),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          borderSide: BorderSide(color: _accentColor, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: textTertiary, fontWeight: FontWeight.w400),
        errorStyle: const TextStyle(
          color: BrainColors.validationError,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: chipBg,
        selectedColor: _accentColor.withValues(alpha: 0.16),
        secondarySelectedColor: _accentColor.withValues(alpha: 0.16),
        checkmarkColor: _accentColor,
        labelStyle: TextStyle(
          fontFamily: BrainTypography.currentFontFamily,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
          side: BorderSide(
            color: brightness == Brightness.light
                ? Colors.black.withValues(alpha: otherBorderAlpha)
                : Colors.white.withValues(alpha: otherBorderAlpha),
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: navBarBg,
        selectedItemColor: _accentColor,
        unselectedItemColor: textTertiary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBarBg,
        indicatorColor: _accentColor.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _accentColor,
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textTertiary,
          );
        }),
      ),
      dividerColor: dividerColor,
      dialogTheme: DialogThemeData(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        // One inset and one text hierarchy for every dialog, so they fit a
        // narrow phone and read the same across modules.
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        titleTextStyle: TextStyle(
          fontFamily: BrainTypography.currentFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: BrainTypography.currentFontFamily,
          fontSize: 14,
          height: 1.4,
          color: textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(28)),
          side: BorderSide(
            color: brightness == Brightness.light
                ? Colors.black.withValues(alpha: otherBorderAlpha)
                : Colors.white.withValues(alpha: otherBorderAlpha),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: bottomSheetBg,
        elevation: 24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(BrainRadius.scale(32)),
          ),
        ),
      ),
      extensions: [colors],
    );
  }

  // ─── PRIORITY & STATUS COLORS ──────────────────────────────

  static Color priorityColor(int index) {
    switch (index) {
      case 0:
        return _isLight ? const Color(0xFF6B7280) : const Color(0xFF8B929A);
      case 1:
        return _isLight ? const Color(0xFF5B8DEF) : const Color(0xFF6BA3F6);
      case 2:
        return _isLight ? const Color(0xFFD48C10) : const Color(0xFFE2A617);
      case 3:
        return _isLight ? const Color(0xFFDC3636) : const Color(0xFFE55555);
      default:
        return _isLight ? const Color(0xFF5B8DEF) : const Color(0xFF6BA3F6);
    }
  }

  static Color statusColor(TaskStatus status) {
    switch (status) {
      case TaskStatus.pending:
        return _isLight ? const Color(0xFF6B7280) : const Color(0xFF8B929A);
      case TaskStatus.inProgress:
        return _isLight ? const Color(0xFF5B8DEF) : const Color(0xFF6BA3F6);
      case TaskStatus.completed:
        return _isLight ? const Color(0xFF34B97D) : const Color(0xFF45C68B);
      case TaskStatus.cancelled:
        return _isLight ? const Color(0xFFDC3636) : const Color(0xFFE55555);
    }
  }

  // ─── PROJECT COLORS ────────────────────────────────────────

  static const List<int> projectColors = [
    0xFF9D4EDD,
    0xFF7C3AED,
    0xFF3B82F6,
    0xFF06B6D4,
    0xFF10B981,
    0xFF22C55E,
    0xFF84CC16,
    0xFFF59E0B,
    0xFFF97316,
    0xFFEF4444,
    0xFFEC4899,
    0xFFE11D48,
    0xFFa78bfa,
    0xFF34d399,
    0xFFfbbf24,
  ];

  static const List<String> projectEmojis = [
    '📁',
    '🚀',
    '💡',
    '🎯',
    '📚',
    '💻',
    '🎨',
    '🏗️',
    '📊',
    '🔬',
    '✍️',
    '🎮',
    '🎵',
    '📸',
    '🌍',
    '🧪',
  ];

  // ─── SHADOWS ───────────────────────────────────────────────

  static List<BoxShadow> get glowShadow => BrainShadows.glow(_accentColor);
}

// ─── SHORTCUT ACCESSORS ──────────────────────────────────────

extension BrainThemeContext on BuildContext {
  BrainColors get brainColors => BrainColors.of(this);
}
