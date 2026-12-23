// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/typography.dart';

Iterable<TextStyle?> _stylesOf(TextTheme theme) => [
      theme.displayLarge,
      theme.displayMedium,
      theme.displaySmall,
      theme.headlineLarge,
      theme.headlineMedium,
      theme.headlineSmall,
      theme.titleLarge,
      theme.titleMedium,
      theme.titleSmall,
      theme.bodyLarge,
      theme.bodyMedium,
      theme.bodySmall,
      theme.labelLarge,
      theme.labelMedium,
      theme.labelSmall,
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BrainTypography', () {
    final base = ThemeData.light().textTheme;

    tearDown(() {
      BrainTypography.updateFontFamily(BrainTypography.defaultFontFamily);
    });

    test('exposes the packaged font families', () {
      expect(BrainTypography.defaultFontFamily, 'Inter');
      expect(
        BrainTypography.availableFamilies,
        containsAll(['Inter', 'Roboto', 'Nunito', 'Lora', 'Poppins']),
      );
      expect(
        BrainTypography.availableFamilies.first,
        BrainTypography.defaultFontFamily,
      );
      expect(BrainTypography.currentFontFamily, BrainTypography.defaultFontFamily);
    });

    test('build applies the default family when none is given', () {
      final theme = BrainTypography.build(baseTextTheme: base);

      for (final style in _stylesOf(theme)) {
        expect(style, isNotNull);
        expect(style!.fontFamily, BrainTypography.defaultFontFamily);
      }
    });

    test('build honours an explicit fontFamily', () {
      final theme =
          BrainTypography.build(baseTextTheme: base, fontFamily: 'Lora');

      for (final style in _stylesOf(theme)) {
        expect(style!.fontFamily, 'Lora');
      }
      expect(theme.bodyLarge!.fontFamilyFallback, contains('Segoe UI Emoji'));
    });

    test('updateFontFamily switches the family used by build', () {
      BrainTypography.updateFontFamily('Poppins');
      expect(BrainTypography.currentFontFamily, 'Poppins');
      expect(
        BrainTypography.build(baseTextTheme: base).bodyLarge!.fontFamily,
        'Poppins',
      );
    });

    test('updateFontFamily ignores unknown families', () {
      BrainTypography.updateFontFamily('Comic Sans MS');
      expect(BrainTypography.currentFontFamily, BrainTypography.defaultFontFamily);
      expect(
        BrainTypography.build(baseTextTheme: base).bodyLarge!.fontFamily,
        BrainTypography.defaultFontFamily,
      );
    });

    test('sectionTitle follows the active family', () {
      expect(
        BrainTypography.sectionTitle.fontFamily,
        BrainTypography.defaultFontFamily,
      );

      BrainTypography.updateFontFamily('Nunito');
      expect(BrainTypography.sectionTitle.fontFamily, 'Nunito');
    });

    testWidgets('of(context) merges the active family over the ambient style',
        (tester) async {
      BrainTypography.updateFontFamily('Roboto');
      TextStyle? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: DefaultTextStyle(
            style: const TextStyle(fontSize: 33),
            child: Builder(
              builder: (context) {
                captured = BrainTypography.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(captured, isNotNull);
      expect(captured!.fontFamily, 'Roboto');
      expect(captured!.fontSize, 33);
      expect(captured!.fontFamilyFallback, contains('Segoe UI Emoji'));
    });

    testWidgets('style(context) applies the family and the given overrides',
        (tester) async {
      BrainTypography.updateFontFamily('Nunito');
      TextStyle? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = BrainTypography.style(
                context,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              );
              return const SizedBox();
            },
          ),
        ),
      );

      expect(captured!.fontFamily, 'Nunito');
      expect(captured!.fontSize, 12);
      expect(captured!.fontWeight, FontWeight.w700);
      expect(captured!.letterSpacing, 1.2);
    });
  });

  group('packaged fonts', () {
    test('pubspec declares every family and drops google_fonts', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();

      expect(pubspec.contains('google_fonts'), isFalse);
      expect(RegExp(r'^\s+fonts:', multiLine: true).hasMatch(pubspec), isTrue);
      for (final family in ['Inter', 'Roboto', 'Nunito', 'Lora', 'Poppins']) {
        expect(pubspec.contains('- family: $family'), isTrue, reason: family);
      }
    });

    test('every declared font file exists on disk', () {
      final entries = Directory('assets/fonts').listSync().whereType<File>();
      final names = entries.map((f) => f.uri.pathSegments.last).toSet();

      for (final file in [
        'Inter.ttf',
        'Inter-Italic.ttf',
        'Roboto.ttf',
        'Roboto-Italic.ttf',
        'Nunito.ttf',
        'Nunito-Italic.ttf',
        'Lora.ttf',
        'Lora-Italic.ttf',
        'Poppins-Regular.ttf',
        'Poppins-Medium.ttf',
        'Poppins-SemiBold.ttf',
        'Poppins-Bold.ttf',
        'Poppins-ExtraBold.ttf',
        'Poppins-Italic.ttf',
      ]) {
        expect(names.contains(file), isTrue, reason: file);
      }
    });
  });
}
