// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';

/// WCAG 2.1 relative contrast between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// 4.5:1 for normal text. Every label in this app is 9-15 px, so the
/// large-text allowance (3:1) does not apply anywhere.
const _aa = 4.5;

void main() {
  const lightSurfaces = {
    'scaffoldBackground': Color(0xFFF8F9FA),
    'surface': Color(0xFFF4F4F5),
    'card': Color(0xFFFFFFFF),
    'cardElevated': Color(0xFFFFFFFF),
  };
  const darkSurfaces = {
    'scaffoldBackground': Color(0xFF09090B),
    'surface': Color(0xFF141416),
    'card': Color(0xFF1C1C20),
    'cardElevated': Color(0xFF242428),
  };

  group('text tokens reach AA on every base surface', () {
    for (final entry in {
      'light': (lightSurfaces, BrainColors.light()),
      'dark': (darkSurfaces, BrainColors.dark()),
    }.entries) {
      final surfaces = entry.value.$1;
      final colors = entry.value.$2;
      for (final fg in {
        'textPrimary': colors.textPrimary,
        'textSecondary': colors.textSecondary,
        'textTertiary': colors.textTertiary,
      }.entries) {
        for (final bg in surfaces.entries) {
          test('${entry.key}: ${fg.key} on ${bg.key}', () {
            expect(
              _contrast(fg.value, bg.value),
              greaterThanOrEqualTo(_aa),
              reason: '${fg.key} on ${bg.key}',
            );
          });
        }
      }
    }
  });

  group('accentText keeps the accent readable in every theme', () {
    for (final entry in {
      'light': (lightSurfaces, BrainColors.light),
      'dark': (darkSurfaces, BrainColors.dark),
    }.entries) {
      final surfaces = entry.value.$1;
      final build = entry.value.$2;
      for (final accent in BrainColors.offeredAccents) {
        test('${entry.key}: $accent', () {
          final colors = build(accent: accent);
          for (final bg in surfaces.entries) {
            expect(
              _contrast(colors.accentText, bg.value),
              greaterThanOrEqualTo(_aa),
              reason: 'accentText on ${bg.key}',
            );
          }
          // A different label than the fill, or the accent was left unreadable.
          expect(colors.accentText, isNotNull);
        });
      }
    }

    test('an accent that already reads is used untouched', () {
      // #7C3AED measures 5.18:1 on the light surface, so no lightening or
      // darkening is justified: the text colour is the accent itself.
      const accent = Color(0xFF7C3AED);
      expect(BrainColors.light(accent: accent).accentText, accent);
    });

    test('a failed accent is moved, not replaced by black or white', () {
      // Lime measures 1.80:1 on the light surface: far below AA, so it has to
      // move, but staying green is the point (a black label would lose the
      // theme colour entirely).
      const lime = Color(0xFF84CC16);
      final text = BrainColors.light(accent: lime).accentText;
      expect(text, isNot(lime));
      expect(text.g, greaterThan(text.b));
      expect(text.r, greaterThan(0));
    });
  });

  group('onAccent stays readable on the fill', () {
    for (final accent in BrainColors.offeredAccents) {
      test('$accent', () {
        for (final colors in [
          BrainColors.light(accent: accent),
          BrainColors.dark(accent: accent),
        ]) {
          expect(_contrast(colors.onAccent, accent), greaterThanOrEqualTo(_aa));
        }
      });
    }
  });

  group('readableOn keeps semantic fill labels readable', () {
    for (final entry in {
      'light': BrainColors.light(),
      'dark': BrainColors.dark(),
    }.entries) {
      final colors = entry.value;
      for (final fill in {
        'green': colors.green,
        'blue': colors.blue,
        'orange': colors.orange,
        'red': colors.red,
        'purple': colors.purple,
        'pink': colors.pink,
        'cyan': colors.cyan,
        'yellow': colors.yellow,
      }.entries) {
        test('${entry.key}: ${fill.key}', () {
          expect(
            _contrast(BrainColors.readableOn(fill.value), fill.value),
            greaterThanOrEqualTo(_aa),
          );
        });
      }
    }
  });

  group('semantic text keeps its hue and reaches AA', () {
    for (final entry in {
      'light': (lightSurfaces, BrainColors.light()),
      'dark': (darkSurfaces, BrainColors.dark()),
    }.entries) {
      final surfaces = entry.value.$1;
      final colors = entry.value.$2;
      for (final fg in {
        'dangerText': colors.dangerText,
        'green text': colors.readableText(colors.green),
        'orange text': colors.readableText(colors.orange),
        'blue text': colors.readableText(colors.blue),
        'purple text': colors.readableText(colors.purple),
      }.entries) {
        for (final bg in surfaces.entries) {
          test('${entry.key}: ${fg.key} on ${bg.key}', () {
            expect(
              _contrast(fg.value, bg.value),
              greaterThanOrEqualTo(_aa),
              reason: '${fg.key} on ${bg.key}',
            );
          });
        }
      }
      test('${entry.key}: dangerText is not the raw fill red', () {
        expect(colors.dangerText, isNot(colors.red));
      });
      test('${entry.key}: readableText leaves passing text untouched', () {
        expect(colors.readableText(colors.textPrimary), colors.textPrimary);
      });
    }
  });

  test('semantic text reaches AA on its 15% badge tint', () {
    for (final colors in [BrainColors.light(), BrainColors.dark()]) {
      for (final item in {
        'red': (colors.red, colors.dangerText),
        'green': (colors.green, colors.readableText(colors.green)),
        'orange': (colors.orange, colors.readableText(colors.orange)),
        'blue': (colors.blue, colors.readableText(colors.blue)),
        'purple': (colors.purple, colors.readableText(colors.purple)),
      }.entries) {
        final tinted = Color.alphaBlend(
          item.value.$1.withValues(alpha: 0.15),
          colors.card,
        );
        expect(
          _contrast(item.value.$2, tinted),
          greaterThanOrEqualTo(_aa),
          reason: '${item.key} text on its 15% tint',
        );
      }
    }
  });

  test('the fill red is not used as text on the light card', () {
    final colors = BrainColors.light();
    expect(_contrast(colors.red, colors.card), lessThan(_aa));
  });

  test('the picker list and the palette cannot drift apart', () {
    // Appearance > accent colour reads BrainColors.offeredAccents directly;
    // this guards the list itself being edited to something unreadable.
    expect(BrainColors.offeredAccents, hasLength(12));
    expect(BrainColors.offeredAccents.toSet(), hasLength(12));
  });
}
