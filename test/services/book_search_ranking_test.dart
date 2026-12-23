// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/data_source_settings.dart';
import 'package:second_brain/services/open_library_service.dart';

void main() {
  tearDown(DataSources.reset);

  test('puts the exact book title before a longer match', () async {
    DataSources.apply(
      const DataSourceConfig(books: BooksApiSource.openLibrary),
    );
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'docs': [
            {'title': 'Dune Messiah', 'key': '/works/OL2W'},
            {'title': 'Dune', 'key': '/works/OL1W'},
          ],
          'numFound': 2,
        }),
        200,
      );
    });

    final response = await OpenLibraryService.search('Dune', client: client);

    expect(response.docs, hasLength(2));
    expect(response.docs.first['title'], 'Dune');
    expect(response.docs.last['title'], 'Dune Messiah');
  });
}
