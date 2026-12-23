// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/data_source_settings.dart';
import 'package:second_brain/services/game_search_service.dart';

void main() {
  tearDown(DataSources.reset);

  test('puts the exact game title first and removes duplicates', () async {
    DataSources.apply(const DataSourceConfig());
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode([
          {
            'external': 'Dune: Spice Wars',
            'gameID': '2',
            'steamAppID': '1605220',
            'thumb':
                'https://cdn.cloudflare.steamstatic.com/steam/apps/1605220/capsule_231x87.jpg',
          },
          {
            'external': 'Dune',
            'gameID': '1',
            'steamAppID': '1234',
            'thumb':
                'https://cdn.cloudflare.steamstatic.com/steam/apps/1234/capsule_231x87.jpg',
          },
          {
            'external': 'Dune',
            'gameID': '1',
            'steamAppID': '1234',
            'thumb':
                'https://cdn.cloudflare.steamstatic.com/steam/apps/1234/capsule_231x87.jpg',
          },
        ]),
        200,
      );
    });

    final response = await GameSearchService.search('Dune', client: client);

    expect(response.failed, isFalse);
    expect(response.results, hasLength(2));
    expect(response.results.first.title, 'Dune');
    expect(response.results.last.title, 'Dune: Spice Wars');
  });
}
