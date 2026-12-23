// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/tokens.dart';
import 'package:second_brain/config/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BrainTheme customization', () {
    tearDown(() {
      BrainTheme.updateCornerRadius(1.0);
      BrainTheme.updateAnimationSpeed(1.0);
      BrainTheme.updateOledBlack(false);
      BrainTheme.updateReduceTransparency(false);
      BrainTheme.updateBrightness(Brightness.dark);
      BrainTheme.updateAccentColor(const Color(0xFF9D4EDD));
      BrainTheme.updateCompactMode(false);
      BrainTheme.updateReduceMotion(false);
    });

    test('defaults are neutral', () {
      expect(BrainTheme.cornerRadius, 1.0);
      expect(BrainTheme.animationSpeed, 1.0);
      expect(BrainTheme.oledBlack, isFalse);
      expect(BrainTheme.reduceTransparency, isFalse);
      expect(BrainRadius.scale(20), 20);
    });

    test('cornerRadius scales BrainRadius and clamps out-of-range values', () {
      BrainTheme.updateCornerRadius(0.0);
      expect(BrainTheme.cornerRadius, 0.0);
      expect(BrainRadius.scale(20), 0);

      BrainTheme.updateCornerRadius(0.5);
      expect(BrainRadius.scale(BrainRadius.lg), 8);

      BrainTheme.updateCornerRadius(99);
      expect(BrainTheme.cornerRadius, 8.0);

      BrainTheme.updateCornerRadius(-3);
      expect(BrainTheme.cornerRadius, 0.0);
    });

    test('animationSpeed scales durations and clamps out-of-range values', () {
      BrainTheme.updateAnimationSpeed(2.0);
      expect(
        BrainTheme.scaleDuration(const Duration(milliseconds: 300)),
        const Duration(milliseconds: 150),
      );

      BrainTheme.updateAnimationSpeed(0.5);
      expect(
        BrainTheme.scaleDuration(const Duration(milliseconds: 300)),
        const Duration(milliseconds: 600),
      );

      BrainTheme.updateAnimationSpeed(0);
      expect(BrainTheme.animationSpeed, 0.25);
      BrainTheme.updateAnimationSpeed(999);
      expect(BrainTheme.animationSpeed, 4.0);
    });

    test('oledBlack turns the dark scaffold pure black', () {
      BrainTheme.updateOledBlack(true);
      expect(BrainTheme.oledBlack, isTrue);
      expect(BrainTheme.scaffoldBackground, const Color(0xFF000000));
      expect(
        BrainTheme.darkTheme.scaffoldBackgroundColor,
        const Color(0xFF000000),
      );

      BrainTheme.updateOledBlack(false);
      expect(BrainTheme.scaffoldBackground, const Color(0xFF09090B));
      expect(
        BrainTheme.darkTheme.scaffoldBackgroundColor,
        const Color(0xFF09090B),
      );
    });

    test('reduceTransparency forces opaque alphas', () {
      BrainTheme.updateReduceTransparency(false);
      expect(BrainTheme.effectiveAlpha(0.4), 0.4);

      BrainTheme.updateReduceTransparency(true);
      expect(BrainTheme.reduceTransparency, isTrue);
      expect(BrainTheme.effectiveAlpha(0.4), 1.0);
      expect(BrainTheme.effectiveAlpha(1.0), 1.0);
    });

    test('every customization setter invalidates the theme cache', () {
      BrainTheme.updateCornerRadius(2.0);
      final afterRadius = BrainTheme.darkTheme;

      BrainTheme.updateAnimationSpeed(2.0);
      expect(identical(BrainTheme.darkTheme, afterRadius), isFalse);

      final afterSpeed = BrainTheme.darkTheme;
      BrainTheme.updateOledBlack(true);
      expect(identical(BrainTheme.darkTheme, afterSpeed), isFalse);

      final afterOled = BrainTheme.darkTheme;
      BrainTheme.updateReduceTransparency(true);
      expect(identical(BrainTheme.darkTheme, afterOled), isFalse);
    });
  });
}
