// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/open_library_service.dart';

void main() {
  test('merging catalogues removes the same work and edition duplicates', () {
    final merged = OpenLibraryService.mergeDocs([
      {
        'title': 'Cien años de soledad',
        'author_name': ['Gabriel García Márquez'],
        'isbn': ['9780307474728'],
      },
      {
        'title': 'Cien años de soledad',
        'author_name': ['Gabriel García Márquez'],
        'isbn': ['9780307474728'],
      },
      {
        'title': 'Cien años de soledad',
        'author_name': ['Gabriel García Márquez'],
        'isbn': ['9788497592208'],
      },
      {
        'title': 'The Hobbit',
        'author_name': ['J. R. R. Tolkien'],
        'isbn': [],
      },
      {
        'title': 'The Hobbit',
        'author_name': ['J. R. R. Tolkien'],
        'isbn': [],
      },
    ]);

    expect(merged.length, 3);
    expect(
      merged.where((doc) => doc['title'] == 'The Hobbit').length,
      1,
    );
  });
}
