// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Building a theme starts the runtime font download. The test binding
    // replaces the global HTTP client with one that always answers 400, so
    // the real client has to be restored for the download to succeed.
    HttpOverrides.global = null;
  });

  group('BrainTheme - accessibility settings reach the theme', () {
    tearDown(() {
      BrainTheme.updateCompactMode(false);
      BrainTheme.updateReduceMotion(false);
      BrainTheme.updateBrightness(Brightness.dark);
    });

    test('compact mode switches the visual density', () {
      BrainTheme.updateCompactMode(false);
      expect(BrainTheme.darkTheme.visualDensity, VisualDensity.standard);

      BrainTheme.updateCompactMode(true);
      expect(BrainTheme.darkTheme.visualDensity, VisualDensity.compact);
      expect(BrainTheme.lightTheme.visualDensity, VisualDensity.compact);
    });

    test('reduce motion disables splashes', () {
      BrainTheme.updateReduceMotion(false);
      expect(BrainTheme.darkTheme.splashFactory, isNot(NoSplash.splashFactory));

      BrainTheme.updateReduceMotion(true);
      expect(BrainTheme.darkTheme.splashFactory, NoSplash.splashFactory);
    });

    test('light and dark themes follow the requested brightness', () {
      BrainTheme.updateBrightness(Brightness.light);
      expect(BrainTheme.darkTheme.brightness, Brightness.dark);
      expect(BrainTheme.lightTheme.brightness, Brightness.light);
      expect(BrainTheme.scaffoldBackground, const Color(0xFFF8F9FA));
    });
  });

  group('BrainTheme - theme instances are reused', () {
    tearDown(() {
      BrainTheme.updateAccentColor(const Color(0xFF9D4EDD));
      BrainTheme.updateBrightness(Brightness.dark);
    });

    test('repeated reads return the cached theme', () {
      BrainTheme.updateBrightness(Brightness.dark);
      final dark = BrainTheme.darkTheme;
      final light = BrainTheme.lightTheme;

      expect(identical(BrainTheme.darkTheme, dark), isTrue);
      expect(identical(BrainTheme.lightTheme, light), isTrue);
      expect(identical(light, dark), isFalse);
    });

    test('a settings change rebuilds the theme', () {
      final dark = BrainTheme.darkTheme;

      BrainTheme.updateAccentColor(const Color(0xFF00C853));
      expect(identical(BrainTheme.darkTheme, dark), isFalse);

      BrainTheme.updateAccentColor(const Color(0xFF00C853));
      expect(identical(BrainTheme.darkTheme, BrainTheme.darkTheme), isTrue);
    });
  });
}
