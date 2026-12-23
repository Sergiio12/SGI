// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// Language code the app is currently rendering, narrowed to the supported
/// English/Spanish pair. Services use it to ask catalogues for localized data.
String currentLanguageCode() {
  // `Intl.defaultLocale` may arrive as a full tag ('es-ES', 'en_US') from
  // platform channels or third party code, so only the language subtag is
  // matched; anything unsupported keeps the Spanish fallback.
  final tag = Intl.defaultLocale ?? 'es';
  final languageCode = tag.split(RegExp('[-_]')).first.toLowerCase();
  final supported = AppLocalizations.supportedLocales.any(
    (locale) => locale.languageCode == languageCode,
  );
  return supported ? languageCode : 'es';
}

/// Localizations for code that runs without a [BuildContext].
///
/// Providers and services still need to produce user facing messages for
/// notifications and errors. `SGIApp` keeps [Intl.defaultLocale] in sync with
/// the locale selected in Settings, so this resolves to exactly the same
/// strings the widgets render. Unsupported locales fall back to Spanish.
AppLocalizations currentLocalizations() =>
    lookupAppLocalizations(Locale(currentLanguageCode()));
