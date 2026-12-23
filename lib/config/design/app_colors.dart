// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

class BrainColors extends ThemeExtension<BrainColors> {
  final Color scaffoldBackground;
  final Color surface;
  final Color surfaceVariant;
  final Color card;
  final Color cardElevated;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  final Color border;
  final Color borderSubtle;

  final Color accent;

  /// The accent as *text* on a theme surface.
  ///
  /// [accent] is a fill colour: it is chosen to look good under a label, not
  /// to be read next to it. The twelve accents offered in Settings measure
  /// 1.80-4.27:1 against the light surfaces and 2.71-4.38:1 against the dark
  /// ones, so a plain `colors.accent` label fails AA for every one of them.
  /// This is the same hue, lightened (dark theme) or darkened (light theme)
  /// only as far as needed to reach 4.6:1 on the worst surface of the theme,
  /// and returned untouched when the accent already passes.
  final Color accentText;

  final Color accentContainer;
  final Color onAccent;

  final Color shimmerBase;
  final Color shimmerHighlight;

  final Color priorityNone;
  final Color priorityLow;
  final Color priorityMedium;
  final Color priorityHigh;

  final Color statusPending;
  final Color statusInProgress;
  final Color statusCompleted;
  final Color statusCancelled;

  final Color glassBackground;
  final Color glassBorder;
  final double glassBlur;

  final Color green;
  final Color blue;
  final Color orange;
  final Color red;
  final Color purple;
  final Color pink;
  final Color cyan;
  final Color yellow;

  const BrainColors({
    required this.scaffoldBackground,
    required this.surface,
    required this.surfaceVariant,
    required this.card,
    required this.cardElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.borderSubtle,
    required this.accent,
    required this.accentText,
    required this.accentContainer,
    required this.onAccent,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.priorityNone,
    required this.priorityLow,
    required this.priorityMedium,
    required this.priorityHigh,
    required this.statusPending,
    required this.statusInProgress,
    required this.statusCompleted,
    required this.statusCancelled,
    required this.glassBackground,
    required this.glassBorder,
    required this.glassBlur,
    required this.green,
    required this.blue,
    required this.orange,
    required this.red,
    required this.purple,
    required this.pink,
    required this.cyan,
    required this.yellow,
  });

  factory BrainColors.light({Color accent = const Color(0xFF9D4EDD)}) {
    return BrainColors(
      scaffoldBackground: const Color(0xFFF8F9FA),
      surface: const Color(0xFFF4F4F5),
      surfaceVariant: const Color(0xFFEEEEF0),
      card: const Color(0xFFFFFFFF),
      cardElevated: const Color(0xFFFFFFFF),
      textPrimary: const Color(0xFF18181B),
      textSecondary: const Color(0xFF52525B),
      // #A1A1AA measured 2.43:1 on the scaffold, 2.33:1 on surface and
      // 2.56:1 on card: every hint, caption and unselected nav label
      // was below AA. #6E6E78 keeps the tertiary step (lighter than
      // textSecondary) at 4.78/4.59/5.04.
      textTertiary: const Color(0xFF6E6E78),
      border: const Color(0xFFE4E4E7),
      borderSubtle: const Color(0xFFF0F0F2),
      accent: accent,
      accentText: _accentTextOn(accent, _lightSurface),
      accentContainer: accent.withValues(alpha: 0.12),
      // Text on top of a filled accent. See [_readableOn].
      onAccent: _readableOn(accent),
      shimmerBase: const Color(0xFFE4E4E7),
      shimmerHighlight: const Color(0xFFF4F4F5),
      priorityNone: const Color(0xFF6B7280),
      priorityLow: const Color(0xFF5B8DEF),
      priorityMedium: const Color(0xFFD48C10),
      priorityHigh: const Color(0xFFDC3636),
      statusPending: const Color(0xFF6B7280),
      statusInProgress: const Color(0xFF5B8DEF),
      statusCompleted: const Color(0xFF34B97D),
      statusCancelled: const Color(0xFFDC3636),
      glassBackground: const Color(0x0A000000),
      glassBorder: const Color(0x0D000000),
      glassBlur: 8,
      green: const Color(0xFF10B981),
      blue: const Color(0xFF3B82F6),
      orange: const Color(0xFFF59E0B),
      red: const Color(0xFFEF4444),
      purple: const Color(0xFF9D4EDD),
      pink: const Color(0xFFEC4899),
      cyan: const Color(0xFF06B6D4),
      yellow: const Color(0xFFEAB308),
    );
  }

  factory BrainColors.dark({
    Color accent = const Color(0xFF9D4EDD),
    bool oledBlack = false,
  }) {
    return BrainColors(
      // Settings > Appearance > OLED replaces the near-black background with
      // true black. The theme's own scaffoldBackgroundColor honoured it, but
      // this token did not, and 42 screens paint their AppBar or Scaffold with
      // `colors.scaffoldBackground`: with OLED on they were a shade lighter
      // than the page behind them.
      scaffoldBackground: oledBlack
          ? const Color(0xFF000000)
          : const Color(0xFF09090B),
      surface: const Color(0xFF141416),
      surfaceVariant: const Color(0xFF1A1A1E),
      card: const Color(0xFF1C1C20),
      cardElevated: const Color(0xFF242428),
      textPrimary: const Color(0xFFFAFAFA),
      textSecondary: const Color(0xFFA1A1AA),
      // #71717A measured 3.51:1 on card, below AA for 9-14 px labels.
      // #8A8A94 gives 4.97/5.38/5.82 and stays the dimmest of the three.
      textTertiary: const Color(0xFF8A8A94),
      border: const Color(0xFF27272A),
      borderSubtle: const Color(0xFF1F1F23),
      accent: accent,
      accentText: _accentTextOn(accent, _darkElevated),
      accentContainer: accent.withValues(alpha: 0.15),
      onAccent: _readableOn(accent),
      shimmerBase: const Color(0xFF1C1C20),
      shimmerHighlight: const Color(0xFF27272A),
      priorityNone: const Color(0xFF8B929A),
      priorityLow: const Color(0xFF6BA3F6),
      priorityMedium: const Color(0xFFE2A617),
      priorityHigh: const Color(0xFFE55555),
      statusPending: const Color(0xFF8B929A),
      statusInProgress: const Color(0xFF6BA3F6),
      statusCompleted: const Color(0xFF45C68B),
      statusCancelled: const Color(0xFFE55555),
      glassBackground: const Color(0x0AFFFFFF),
      glassBorder: const Color(0x0FFFFFFF),
      glassBlur: 8,
      green: const Color(0xFF10B981),
      blue: const Color(0xFF3B82F6),
      orange: const Color(0xFFF59E0B),
      red: const Color(0xFFEF4444),
      purple: const Color(0xFF9D4EDD),
      pink: const Color(0xFFEC4899),
      cyan: const Color(0xFF06B6D4),
      yellow: const Color(0xFFEAB308),
    );
  }

  /// Black or white, whichever reads better on [fill].
  ///
  /// The crossover is the luminance where both give the same WCAG contrast:
  /// `1.05 / (L + 0.05) = (L + 0.05) / 0.05`, i.e. `L == 0.1791`. At that point
  /// both ratios are 4.58:1, so every accent — including the amber and lime
  /// that the previous fixed "below 0.52 means white text" rule left at
  /// 1.98:1 — keeps its button labels above AA.
  static Color _readableOn(Color fill) =>
      fill.computeLuminance() > 0.1791 ? Colors.black : Colors.white;

  /// Public counterpart of [_readableOn] for buttons filled with a semantic
  /// colour instead of the accent (orange "add", cyan "park", green "tag").
  static Color readableOn(Color fill) => _readableOn(fill);

  /// Light surface and dark elevated card, the two worst backgrounds.
  static const Color _lightSurface = Color(0xFFF4F4F5);
  static const Color _darkElevated = Color(0xFF242428);

  /// The accents offered in Settings > Appearance, in the order they appear.
  ///
  /// One list, used by the picker and by the contrast test: a colour added
  /// here has to keep its label readable in both themes, and that is measured.
  static const List<Color> offeredAccents = [
    Color(0xFF9D4EDD), // Púrpura
    Color(0xFF7C3AED), // Violeta
    Color(0xFF3B82F6), // Azul
    Color(0xFF06B6D4), // Cian
    Color(0xFF10B981), // Esmeralda
    Color(0xFF22C55E), // Verde
    Color(0xFF84CC16), // Lima
    Color(0xFFF59E0B), // Ámbar
    Color(0xFFF97316), // Naranja
    Color(0xFFEF4444), // Rojo
    Color(0xFFEC4899), // Rosa
    Color(0xFFE11D48), // Frambuesa
  ];

  /// [accent] moved towards white or black until it reads on [background].
  ///
  /// The target is 4.6:1 rather than 4.5 so rounding in the colour maths
  /// cannot leave the result a hair under AA. The hue is preserved: only the
  /// distance to black/white changes, in 1% steps, and the first passing step
  /// wins, so an accent that is already readable is returned as-is.
  static Color _accentTextOn(
    Color accent,
    Color background, {
    double target = 4.6,
  }) {
    if (_contrast(accent, background) >= target) return accent;
    final towardsWhite = background.computeLuminance() < 0.5;
    final destination = towardsWhite ? Colors.white : Colors.black;
    for (var step = 1; step <= 100; step++) {
      final candidate = Color.lerp(accent, destination, step / 100);
      if (candidate != null && _contrast(candidate, background) >= target) {
        return candidate;
      }
    }
    return destination;
  }

  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// Vivid coral used by inline validation messages (PIN, form fields).
  ///
  /// Deliberately brighter than [dangerText]: the user asked for an intense
  /// coral that stands out under a field, matching the PIN error. It is a fixed
  /// fill because the same coral must read the same in both themes.
  static const Color validationError = Color(0xFFFF5A5F);

  @override
  ThemeExtension<BrainColors> copyWith({
    Color? scaffoldBackground,
    Color? surface,
    Color? surfaceVariant,
    Color? card,
    Color? cardElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? borderSubtle,
    Color? accent,
    Color? accentText,
    Color? accentContainer,
    Color? onAccent,
    Color? shimmerBase,
    Color? shimmerHighlight,
    Color? priorityNone,
    Color? priorityLow,
    Color? priorityMedium,
    Color? priorityHigh,
    Color? statusPending,
    Color? statusInProgress,
    Color? statusCompleted,
    Color? statusCancelled,
    Color? glassBackground,
    Color? glassBorder,
    double? glassBlur,
    Color? green,
    Color? blue,
    Color? orange,
    Color? red,
    Color? purple,
    Color? pink,
    Color? cyan,
    Color? yellow,
  }) {
    return BrainColors(
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      card: card ?? this.card,
      cardElevated: cardElevated ?? this.cardElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      accent: accent ?? this.accent,
      accentText: accentText ?? this.accentText,
      accentContainer: accentContainer ?? this.accentContainer,
      onAccent: onAccent ?? this.onAccent,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
      priorityNone: priorityNone ?? this.priorityNone,
      priorityLow: priorityLow ?? this.priorityLow,
      priorityMedium: priorityMedium ?? this.priorityMedium,
      priorityHigh: priorityHigh ?? this.priorityHigh,
      statusPending: statusPending ?? this.statusPending,
      statusInProgress: statusInProgress ?? this.statusInProgress,
      statusCompleted: statusCompleted ?? this.statusCompleted,
      statusCancelled: statusCancelled ?? this.statusCancelled,
      glassBackground: glassBackground ?? this.glassBackground,
      glassBorder: glassBorder ?? this.glassBorder,
      glassBlur: glassBlur ?? this.glassBlur,
      green: green ?? this.green,
      blue: blue ?? this.blue,
      orange: orange ?? this.orange,
      red: red ?? this.red,
      purple: purple ?? this.purple,
      pink: pink ?? this.pink,
      cyan: cyan ?? this.cyan,
      yellow: yellow ?? this.yellow,
    );
  }

  @override
  ThemeExtension<BrainColors> lerp(
    covariant ThemeExtension<BrainColors> other,
    double t,
  ) {
    if (other is! BrainColors) return this;
    return BrainColors(
      scaffoldBackground: Color.lerp(
        scaffoldBackground,
        other.scaffoldBackground,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardElevated: Color.lerp(cardElevated, other.cardElevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(
        shimmerHighlight,
        other.shimmerHighlight,
        t,
      )!,
      priorityNone: Color.lerp(priorityNone, other.priorityNone, t)!,
      priorityLow: Color.lerp(priorityLow, other.priorityLow, t)!,
      priorityMedium: Color.lerp(priorityMedium, other.priorityMedium, t)!,
      priorityHigh: Color.lerp(priorityHigh, other.priorityHigh, t)!,
      statusPending: Color.lerp(statusPending, other.statusPending, t)!,
      statusInProgress: Color.lerp(
        statusInProgress,
        other.statusInProgress,
        t,
      )!,
      statusCompleted: Color.lerp(statusCompleted, other.statusCompleted, t)!,
      statusCancelled: Color.lerp(statusCancelled, other.statusCancelled, t)!,
      glassBackground: Color.lerp(glassBackground, other.glassBackground, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassBlur: glassBlur + (other.glassBlur - glassBlur) * t,
      green: Color.lerp(green, other.green, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      orange: Color.lerp(orange, other.orange, t)!,
      red: Color.lerp(red, other.red, t)!,
      purple: Color.lerp(purple, other.purple, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      cyan: Color.lerp(cyan, other.cyan, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
    );
  }

  static BrainColors of(BuildContext context) {
    return Theme.of(context).extension<BrainColors>() ?? _defaultFallback;
  }

  /// [red] as *text* on a theme surface.
  ///
  /// The semantic red is chosen to fill badges and buttons, not to be read at
  /// 11-13 px. Labels and amounts use this darker (light theme) or lighter
  /// (dark theme) variant so they keep AA contrast.
  Color get dangerText => readableText(red);

  /// [color] moved towards white or black until it reads on this theme's
  /// surfaces. Fill colours stay untouched; only text uses this.
  ///
  /// The 5.5:1 target leaves headroom for the 8-15% semantic tints used by
  /// badges and chips, where the same label sits on a slightly different
  /// background than the base surface.
  Color readableText(Color color) => _accentTextOn(
    color,
    scaffoldBackground.computeLuminance() < 0.5 ? _darkElevated : _lightSurface,
    target: 5.5,
  );

  /// Hairline used for panel and card borders.
  ///
  /// Derived from [textPrimary] (near-black on light surfaces, near-white on
  /// dark ones) and never from [onAccent]: `onAccent` is the colour of text
  /// *on* the accent fill, so in light mode with a dark accent it is white and
  /// the border disappears against a white card. Measured before the fix: ten
  /// dashboard borders were invisible in the light theme.
  Color get hairline => textPrimary.withValues(alpha: 0.08);
}

final BrainColors _defaultFallback = BrainColors.dark();
