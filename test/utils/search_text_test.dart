// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/search_text.dart';

void main() {
  test('normalizes case and common Spanish diacritics', () {
    expect(normalizeSearchText('Canción'), 'cancion');
    expect(normalizeSearchText('MAÑANA'), 'manana');
    expect(normalizeSearchText('pingüino'), 'pinguino');
    expect(normalizeSearchText('crème brûlée'), 'creme brulee');
  });

  test('can strip punctuation while keeping letters and numbers', () {
    expect(
      normalizeSearchText('  Dune: Parte dos!  ', stripPunctuation: true),
      'dune parte dos',
    );
    expect(
      normalizeSearchText('Bjørn Straße', stripPunctuation: true),
      'bjorn strasse',
    );
  });

  test('plain text is only lowercased and keeps other scripts and emoji', () {
    expect(normalizeSearchText('Buy MILK 2'), 'buy milk 2');
    expect(normalizeSearchText('Nota 🚀'), 'nota 🚀');
    expect(normalizeSearchText('日本語'), '日本語');
  });

  test('extracts readable text from a Quill Delta', () {
    const delta =
        '[{"insert":"Hoy fui a la playa.\\n"},'
        '{"insert":"Tomé un café.","attributes":{"italic":true}}]';

    expect(
      plainTextFromRichContent(delta),
      'Hoy fui a la playa.\nTomé un café.',
    );
  });

  test('keeps legacy plain-text content', () {
    expect(
      plainTextFromRichContent('Una entrada antigua'),
      'Una entrada antigua',
    );
    expect(plainTextFromRichContent(''), '');
  });
}
