// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/search_ranking.dart';

void main() {
  test('normalizes case, accents and punctuation', () {
    expect(
      normalizeSearchText('  Cien años de soledad.  '),
      'cien anos de soledad',
    );
    expect(normalizeSearchText('Dune: Parte dos'), 'dune parte dos');
    expect(normalizeSearchText('Amélie'), 'amelie');
    expect(normalizeSearchText('  '), '');
  });

  test('uses the shared folding for characters like ø and ß', () {
    expect(normalizeSearchText('Bjørn Straße'), 'bjorn strasse');
  });

  test('scores exact, prefix, contained and token matches in that order', () {
    expect(searchRelevance('Dune', 'Dune'), 0);
    expect(searchRelevance('dune', 'Dune: Part Two'), 1);
    expect(searchRelevance('part two', 'Dune: Part Two'), 2);
    expect(searchRelevance('part dune', 'Dune: Part Two'), 3);
    expect(searchRelevance('Dune', 'The Hobbit'), 4);
    expect(searchRelevance('', 'Anything'), 3);
  });

  test('ranks exact matches first and keeps provider order for ties', () {
    final ranked = rankSearchResults(
      ['Dune Messiah', 'Dune', 'Dune: Part Two', 'The Hobbit'],
      query: 'Dune',
      titleOf: (title) => title,
    );

    expect(ranked, ['Dune', 'Dune Messiah', 'Dune: Part Two', 'The Hobbit']);
  });

  test('deduplicates by the supplied identity, keeping the first', () {
    final deduped = dedupeSearchResults([
      'Dune|2021',
      'Dune|2021',
      'Dune|1984',
    ], identityOf: (value) => value);

    expect(deduped, ['Dune|2021', 'Dune|1984']);
  });
}
