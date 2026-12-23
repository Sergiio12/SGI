// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/localization.dart';

/// [currentLocalizations] is what providers, notifications and exporters use to
/// build user facing text without a `BuildContext`, so its fallback contract
/// matters: it must follow the locale selected in Settings and never throw.
void main() {
  group('currentLocalizations', () {
    late String? previousLocale;

    setUp(() {
      previousLocale = Intl.defaultLocale;
    });

    tearDown(() {
      Intl.defaultLocale = previousLocale;
    });

    test('follows the locale selected in settings', () {
      Intl.defaultLocale = 'en';
      expect(currentLocalizations().settings, 'Settings');

      Intl.defaultLocale = 'es';
      expect(currentLocalizations().settings, 'Ajustes');
    });

    test('falls back to Spanish for an unsupported locale', () {
      Intl.defaultLocale = 'fr';
      expect(currentLocalizations().settings, 'Ajustes');
    });

    test('falls back to Spanish when no locale has been set', () {
      Intl.defaultLocale = null;
      expect(currentLocalizations().settings, 'Ajustes');
    });

    test('supports a locale tag with a region subtag', () {
      Intl.defaultLocale = 'en_US';
      expect(currentLocalizations().settings, 'Settings');
    });

    test('resolves every supported locale', () {
      for (final locale in AppLocalizations.supportedLocales) {
        Intl.defaultLocale = locale.languageCode;
        expect(currentLocalizations().delete, isNotEmpty,
            reason: 'missing strings for ${locale.languageCode}');
      }
    });
  });

  group('AppLocalizations', () {
    test('declares Spanish as the supported fallback language', () {
      expect(
        AppLocalizations.supportedLocales.map((l) => l.languageCode),
        contains('es'),
      );
    });
  });
}
