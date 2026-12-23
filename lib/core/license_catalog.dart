// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

/// Bundled font families registered in [LicenseRegistry] by `main.dart`.
const List<String> bundledFontFamilies = [
  'Inter',
  'Roboto',
  'Nunito',
  'Lora',
  'Poppins',
];

/// Pub package name of the app itself. Its license has a dedicated viewer in
/// About, so it is kept out of the third-party licenses list.
const String _appPackageName = 'second_brain';

final RegExp _icuWord = RegExp(r'\bicu\b');
final RegExp _mitLicense = RegExp(r'\bmit license\b');

/// One license text that applies to a package.
@immutable
class LicenseDocument {
  final List<LicenseParagraph> paragraphs;

  /// Short SPDX-style name when the text could be identified, e.g. `MIT`.
  final String? type;

  LicenseDocument({required this.paragraphs, required this.type});

  late final String plainText = paragraphs.map((p) => p.text).join('\n\n');

  late final String dedupeKey = paragraphs
      .map((p) => '${p.indent}:${p.text}')
      .join('\n');
}

/// A third-party package (or the bundled fonts) with its license texts.
@immutable
class LicenseComponent {
  final String name;
  final List<LicenseDocument> documents;

  /// Non-empty for the bundled fonts entry.
  final List<String> fontFamilies;

  const LicenseComponent({
    required this.name,
    required this.documents,
    this.fontFamilies = const [],
  });

  bool get isFonts => fontFamilies.isNotEmpty;

  /// Distinct identified license types, in first-seen order.
  List<String> get types {
    final seen = <String>{};
    return [
      for (final document in documents)
        if (document.type != null && seen.add(document.type!)) document.type!,
    ];
  }
}

/// Snapshot of [LicenseRegistry] prepared for the licenses screens.
@immutable
class LicenseCatalog {
  final LicenseComponent? fonts;
  final List<LicenseComponent> packages;

  const LicenseCatalog({required this.fonts, required this.packages});

  static Future<LicenseCatalog> load({Stream<LicenseEntry>? licenses}) async {
    final stream = licenses ?? LicenseRegistry.licenses;
    final fontDocuments = <LicenseDocument>[];
    final fontNames = <String>{};
    final fontKeys = <String>{};
    final packageDocuments = <String, Map<String, LicenseDocument>>{};

    await for (final entry in stream) {
      final packages = entry.packages.toList(growable: false);
      if (packages.isEmpty) continue;
      final paragraphs = entry.paragraphs.toList(growable: false);
      if (paragraphs.isEmpty) continue;
      final document = LicenseDocument(
        paragraphs: paragraphs,
        type: detectLicenseType(paragraphs),
      );

      if (packages.every(bundledFontFamilies.contains)) {
        fontNames.addAll(packages);
        if (fontKeys.add(document.dedupeKey)) fontDocuments.add(document);
        continue;
      }

      for (final package in packages) {
        if (package == _appPackageName) continue;
        final documents = packageDocuments.putIfAbsent(package, () => {});
        documents.putIfAbsent(document.dedupeKey, () => document);
      }
    }

    final packages =
        packageDocuments.entries
            .map(
              (entry) => LicenseComponent(
                name: entry.key,
                documents: entry.value.values.toList(growable: false),
              ),
            )
            .toList()
          ..sort((a, b) {
            final byLower = a.name.toLowerCase().compareTo(
              b.name.toLowerCase(),
            );
            return byLower != 0 ? byLower : a.name.compareTo(b.name);
          });

    final families = [
      for (final family in bundledFontFamilies)
        if (fontNames.contains(family)) family,
    ];
    final fonts = fontDocuments.isEmpty
        ? null
        : LicenseComponent(
            name: 'fonts',
            documents: List.unmodifiable(fontDocuments),
            fontFamilies: List.unmodifiable(families),
          );

    return LicenseCatalog(packages: packages, fonts: fonts);
  }
}

/// Best-effort SPDX-style label for a license text, or null when the terms
/// do not match one of the common families.
String? detectLicenseType(Iterable<LicenseParagraph> paragraphs) {
  final text = paragraphs.map((p) => p.text).join('\n').toLowerCase();
  if (text.contains('polyform noncommercial') ||
      text.contains('polyform-noncommercial')) {
    return 'PolyForm NC 1.0.0';
  }
  if (text.contains('sil open font license')) return 'OFL-1.1';
  if (text.contains('apache-2.0') ||
      text.contains('apache 2.0') ||
      (text.contains('apache license') && text.contains('version 2.0'))) {
    return 'Apache-2.0';
  }
  if (text.contains('mozilla public license') && text.contains('2.0')) {
    return 'MPL-2.0';
  }
  if (text.contains('boost software license')) return 'BSL-1.0';
  if (text.contains('gnu lesser general public license')) return 'LGPL';
  if (text.contains('gnu general public license')) return 'GPL';
  if (text.contains('unicode.org') ||
      text.contains('unicode, inc') ||
      text.contains('unicode data files')) {
    return 'Unicode';
  }
  if (text.contains('international business machines') ||
      _icuWord.hasMatch(text)) {
    return 'ICU';
  }
  if (text.contains('independent jpeg group')) return 'IJG';
  if (text.contains('permission is hereby granted') ||
      _mitLicense.hasMatch(text)) {
    return 'MIT';
  }
  if (text.contains('redistribution and use in source and binary forms')) {
    if (text.contains('neither the name')) return 'BSD-3-Clause';
    if (text.contains('all advertising materials')) return 'BSD-4-Clause';
    return 'BSD-2-Clause';
  }
  if (text.contains('bsd-3-clause') ||
      text.contains('bsd 3-clause') ||
      text.contains('bsd-style license')) {
    return 'BSD-3-Clause';
  }
  if (text.contains('bsd-2-clause') || text.contains('bsd 2-clause')) {
    return 'BSD-2-Clause';
  }
  if (text.contains('permission to use, copy, modify, and/or distribute') ||
      text.contains(
        'permission to use, copy, modify, and distribute this software for any purpose',
      )) {
    return 'ISC';
  }
  if (text.contains('altered source versions must be plainly marked')) {
    return 'Zlib';
  }
  if (text.contains('freetype project license')) return 'FTL';
  if (text.contains('khronos')) return 'Khronos';
  if (text.contains('public domain') || text.contains('cc0')) {
    return 'Public Domain';
  }
  return null;
}
