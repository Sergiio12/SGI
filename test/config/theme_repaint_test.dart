// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/design/typography.dart';
import 'package:second_brain/config/theme.dart';

/// The appearance knobs live in static fields and the built theme is cached.
/// A setter that moves the static but does not clear the cache paints the old
/// value forever, and two of them did: the font family never reached the
/// cached theme, and OLED black reached the theme's background but not the
/// `BrainColors` extension that 42 screens paint their app bar with.
void main() {
  setUp(() {
    BrainTheme.updateBrightness(Brightness.dark);
    BrainTheme.updateAccentColor(const Color(0xFF9D4EDD));
    BrainTheme.updateCompactMode(false);
    BrainTheme.updateReduceMotion(false);
    BrainTheme.updateCornerRadius(1);
    BrainTheme.updateAnimationSpeed(1);
    BrainTheme.updateOledBlack(false);
    BrainTheme.updateReduceTransparency(false);
    BrainTheme.updateFontFamily(BrainTypography.defaultFontFamily);
  });

  test('changing the font family reaches the cached themes', () {
    final before = BrainTheme.darkTheme;
    expect(before.textTheme.bodyMedium?.fontFamily, 'Inter');

    BrainTheme.updateFontFamily('Lora');

    final after = BrainTheme.darkTheme;
    expect(
      identical(after, before),
      isFalse,
      reason: 'the theme cache was not cleared',
    );
    expect(after.textTheme.bodyMedium?.fontFamily, 'Lora');
    expect(
      after.appBarTheme.titleTextStyle?.fontFamily,
      'Lora',
      reason:
          'the app bar style is used on its own, so it does not inherit '
          'the selected family from the text theme',
    );
    expect(
      after.filledButtonTheme.style?.textStyle
          ?.resolve(const <WidgetState>{})
          ?.fontFamily,
      'Lora',
      reason: 'button labels have their own DefaultTextStyle',
    );
    expect(BrainTheme.lightTheme.textTheme.bodyMedium?.fontFamily, 'Lora');
    // What Settings shows and what is painted have to be the same family.
    expect(BrainTypography.currentFontFamily, 'Lora');
  });

  test('an unknown font family falls back to the default', () {
    BrainTheme.updateFontFamily('Comic Sans');
    expect(BrainTheme.darkTheme.textTheme.bodyMedium?.fontFamily, 'Inter');
  });

  test('OLED black reaches the theme and the colour extension', () {
    expect(
      BrainTheme.darkTheme.scaffoldBackgroundColor,
      const Color(0xFF09090B),
    );

    BrainTheme.updateOledBlack(true);

    final theme = BrainTheme.darkTheme;
    expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
    final colors = theme.extension<BrainColors>();
    expect(colors, isNotNull);
    expect(
      colors!.scaffoldBackground,
      const Color(0xFF000000),
      reason:
          'AppBar and Scaffold use colors.scaffoldBackground; leaving it '
          'near-black paints them a shade lighter than the page',
    );
  });

  test('OLED black does not leak into the light theme', () {
    BrainTheme.updateOledBlack(true);
    expect(
      BrainTheme.lightTheme.scaffoldBackgroundColor,
      const Color(0xFFF8F9FA),
    );
  });

  test('the corner radius scale reaches the built shapes', () {
    RoundedRectangleBorder fab() =>
        BrainTheme.darkTheme.floatingActionButtonTheme.shape!
            as RoundedRectangleBorder;

    expect(fab().borderRadius, BorderRadius.circular(14));

    BrainTheme.updateCornerRadius(2);

    expect(fab().borderRadius, BorderRadius.circular(28));
    final input =
        BrainTheme.darkTheme.inputDecorationTheme.border as OutlineInputBorder;
    expect(input.borderRadius, BorderRadius.circular(32));
  });

  test('the animation speed scales durations', () {
    expect(
      BrainTheme.scaleDuration(const Duration(milliseconds: 200)),
      const Duration(milliseconds: 200),
    );

    BrainTheme.updateAnimationSpeed(2);
    expect(
      BrainTheme.scaleDuration(const Duration(milliseconds: 200)),
      const Duration(milliseconds: 100),
    );
  });

  test('reduced transparency makes overlays opaque', () {
    expect(BrainTheme.effectiveAlpha(0.4), 0.4);

    BrainTheme.updateReduceTransparency(true);
    expect(BrainTheme.effectiveAlpha(0.4), 1.0);
  });
}
