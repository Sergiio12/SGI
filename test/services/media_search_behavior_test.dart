// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/services/data_source_settings.dart';
import 'package:second_brain/services/media_search_service.dart';
import 'package:second_brain/services/network/sgi_http.dart';

String _imdbResponse(List<Map<String, dynamic>> items) =>
    jsonEncode({'d': items});

String _tvmazeResponse(List<Map<String, dynamic>> shows) => jsonEncode([
  for (final show in shows) {'score': 1, 'show': show},
]);

Map<String, dynamic> _imdb(String id, String title, {int? year}) => {
  'id': id,
  'l': title,
  'q': 'feature',
  'y': ?year,
};

Map<String, dynamic> _tvmazeMovie(int id, String name) => {
  'id': id,
  'name': name,
  'type': 'Movie',
  'premiered': '2021-10-22',
};

void main() {
  setUp(() {
    DataSources.apply(const DataSourceConfig());
  });
  tearDown(DataSources.reset);

  test('ranks an exact movie title before a longer match', () async {
    SgiHttp.setClientForTest(
      MockClient((request) async {
        if (request.url.host == 'v2.sg.media-imdb.com') {
          return http.Response(
            _imdbResponse([
              _imdb('tt2', 'Dune Messiah', year: 2024),
              _imdb('tt1', 'Dune', year: 2021),
            ]),
            200,
          );
        }
        return http.Response('not found', 404);
      }),
    );

    final response = await MediaSearchService.search(
      'Dune',
      mediaType: MediaType.movie,
    );

    expect(response.failed, isFalse);
    expect(response.results, hasLength(2));
    expect(response.results.first.title, 'Dune');
  });

  test('falls back to TVmaze movies when IMDb has no result', () async {
    SgiHttp.setClientForTest(
      MockClient((request) async {
        if (request.url.host == 'v2.sg.media-imdb.com') {
          return http.Response(_imdbResponse([]), 200);
        }
        if (request.url.host == 'api.tvmaze.com') {
          return http.Response(
            _tvmazeResponse([_tvmazeMovie(1, 'Dune'), _tvmazeMovie(1, 'Dune')]),
            200,
          );
        }
        return http.Response('not found', 404);
      }),
    );

    final response = await MediaSearchService.search(
      'Dune',
      mediaType: MediaType.movie,
    );

    expect(response.failed, isFalse);
    expect(response.results, hasLength(1));
    expect(response.results.single.title, 'Dune');
    expect(response.results.single.mediaType, 'movie');
  });

  test('still finds a movie when the IMDb endpoint is unavailable', () async {
    SgiHttp.setClientForTest(
      MockClient((request) async {
        if (request.url.host == 'v2.sg.media-imdb.com') {
          return http.Response('unavailable', 404);
        }
        if (request.url.host == 'api.tvmaze.com') {
          return http.Response(
            _tvmazeResponse([_tvmazeMovie(2, 'Arrival')]),
            200,
          );
        }
        return http.Response('not found', 404);
      }),
    );

    final response = await MediaSearchService.search(
      'Arrival',
      mediaType: MediaType.movie,
    );

    expect(response.results, hasLength(1));
    expect(response.results.single.title, 'Arrival');
  });
}
