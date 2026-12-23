// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/data_source_settings.dart';
import 'package:second_brain/services/media_search_service.dart';
import 'package:second_brain/services/open_library_service.dart';
import 'package:second_brain/services/places_api_service.dart';

void main() {
  group('DataSourceConfig', () {
    test('free defaults do not require credentials', () {
      const config = DataSourceConfig();
      expect(config.hasMissingCredentials, isFalse);
    });

    test('paid providers report missing keys', () {
      expect(
        const DataSourceConfig(
          media: MediaApiSource.tmdb,
        ).hasMissingCredentials,
        isTrue,
      );
      expect(
        const DataSourceConfig(
          places: PlacesApiSource.googlePlaces,
        ).hasMissingCredentials,
        isTrue,
      );
      expect(
        const DataSourceConfig(
          photos: PhotosApiSource.googleCustomSearch,
        ).hasMissingCredentials,
        isTrue,
      );
      expect(
        const DataSourceConfig(
          media: MediaApiSource.tmdb,
          tmdbApiKey: 'key',
        ).hasMissingCredentials,
        isFalse,
      );
    });

    test('unknown persisted values fall back to the free provider', () {
      expect(DataSourceConfig.mediaFromString('nope'), MediaApiSource.builtIn);
      expect(
        DataSourceConfig.booksFromString('nope'),
        BooksApiSource.openLibrary,
      );
      expect(
        DataSourceConfig.placesFromString('nope'),
        PlacesApiSource.nominatim,
      );
      expect(
        DataSourceConfig.photosFromString('nope'),
        DataSourceConfig.defaultPhotos,
      );
    });
  });

  group('MediaSearchService TMDB parser', () {
    test('maps a movie result', () {
      final result = MediaSearchService.parseTmdbResult({
        'id': 603,
        'title': 'The Matrix',
        'release_date': '1999-03-31',
        'vote_average': 8.2,
        'overview': 'A hacker discovers the truth.',
        'poster_path': '/poster.jpg',
        'backdrop_path': '/backdrop.jpg',
        'genre_ids': [28, 878],
      }, 'movie');

      expect(result, isNotNull);
      expect(result!.id, 603);
      expect(result.title, 'The Matrix');
      expect(result.year, '1999');
      expect(result.rating, 8.2);
      expect(result.mediaType, 'movie');
      expect(result.genres, containsAll(['Action', 'Science Fiction']));
      expect(result.posterUrl, 'https://image.tmdb.org/t/p/w500/poster.jpg');
      expect(
        result.backdropUrl,
        'https://image.tmdb.org/t/p/w780/backdrop.jpg',
      );
    });

    test('maps a TV result and rejects incomplete records', () {
      final result = MediaSearchService.parseTmdbResult({
        'id': 1399,
        'name': 'Game of Thrones',
        'first_air_date': '2011-04-17',
        'vote_average': 8.4,
        'genre_ids': [18, 10765],
      }, 'tv');

      expect(result, isNotNull);
      expect(result!.title, 'Game of Thrones');
      expect(result.year, '2011');
      expect(result.genres, containsAll(['Drama', 'Sci-Fi & Fantasy']));
      expect(MediaSearchService.parseTmdbResult({'id': 1}, 'movie'), isNull);
      expect(
        MediaSearchService.parseTmdbResult({'title': 'No id'}, 'movie'),
        isNull,
      );
    });
  });

  group('MediaSearchService IMDb parser', () {
    test('maps a movie suggestion', () {
      final result = MediaSearchService.parseImdbSuggestion({
        'id': 'tt0133093',
        'l': 'The Matrix',
        'y': 1999,
        'q': 'feature',
        'rank': 365,
        'i': {'imageUrl': 'https://m.media-amazon.com/images/M/poster.jpg'},
      });

      expect(result, isNotNull);
      expect(result!.title, 'The Matrix');
      expect(result.year, '1999');
      expect(result.imdbId, 'tt0133093');
      expect(result.mediaType, 'movie');
      expect(
        result.posterUrl,
        'https://m.media-amazon.com/images/M/poster.jpg',
      );
    });

    test('drops series and people', () {
      expect(
        MediaSearchService.parseImdbSuggestion({
          'id': 'tt0903747',
          'l': 'Breaking Bad',
          'q': 'TV series',
        }),
        isNull,
      );
      expect(
        MediaSearchService.parseImdbSuggestion({
          'id': 'nm0000138',
          'l': 'Actor',
        }),
        isNull,
      );
      expect(MediaSearchService.parseImdbSuggestion({'l': 'No id'}), isNull);
    });

    test('keeps series when the series catalogue falls back to IMDb', () {
      final result = MediaSearchService.parseImdbSuggestion({
        'id': 'tt10919420',
        'l': 'Squid Game',
        'y': 2021,
        'q': 'TV series',
        'i': {'imageUrl': 'https://m.media-amazon.com/images/M/squid.jpg'},
      }, series: true);

      expect(result, isNotNull);
      expect(result!.title, 'Squid Game');
      expect(result.mediaType, 'tv');
      expect(result.imdbId, 'tt10919420');
      expect(result.year, '2021');
      expect(
        MediaSearchService.parseImdbSuggestion({
          'id': 'tt0133093',
          'l': 'The Matrix',
          'q': 'feature',
        }, series: true),
        isNull,
      );
      expect(
        MediaSearchService.parseImdbSuggestion({
          'id': 'nm0000138',
          'l': 'Actor',
        }, series: true),
        isNull,
      );
    });
  });

  group('MediaSearchService TVmaze parser', () {
    test('keeps the original artwork and the embedded season counts', () {
      final result = MediaSearchService.parseTvmazeShow({
        'id': 82,
        'name': 'Game of Thrones',
        'type': 'Scripted',
        'premiered': '2011-04-17',
        'image': {
          'medium': 'https://static.tvmaze.com/medium.jpg',
          'original': 'https://static.tvmaze.com/original.jpg',
        },
        'summary': '<p>Seven kingdoms.</p>',
        'rating': {'average': 8.9},
        'genres': ['Drama', 'Fantasy'],
        'externals': {'imdb': 'tt0944947'},
        '_embedded': {
          'seasons': [{}, {}, {}],
          'episodes': [{}, {}, {}, {}, {}],
        },
      });

      expect(result, isNotNull);
      expect(result!.id, 82);
      expect(result.posterUrl, 'https://static.tvmaze.com/original.jpg');
      expect(result.backdropUrl, 'https://static.tvmaze.com/original.jpg');
      expect(result.seasonCount, 3);
      expect(result.episodeCount, 5);
      expect(result.imdbId, 'tt0944947');
      expect(result.extract, 'Seven kingdoms.');
    });
  });

  group('OpenLibraryService language filter', () {
    test('maps the app language to the codes each catalogue expects', () {
      expect(OpenLibraryService.openLibraryLanguage('es'), 'spa');
      expect(OpenLibraryService.openLibraryLanguage('en'), 'eng');
      expect(OpenLibraryService.openLibraryLanguage('fr'), isNull);
    });
  });

  group('OpenLibraryService source selection', () {
    tearDown(DataSources.reset);

    test('only queries the selected catalogue', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        return http.Response(
          jsonEncode({
            'docs': [
              {'title': 'Dune', 'key': '/works/OL1W'},
            ],
            'numFound': 1,
          }),
          200,
        );
      });
      DataSources.apply(
        const DataSourceConfig(books: BooksApiSource.openLibrary),
      );

      final result = await OpenLibraryService.search('dune', client: client);

      expect(result.docs, hasLength(1));
      expect(requests, isNotEmpty);
      expect(
        requests.map((uri) => uri.host),
        everyElement('openlibrary.org'),
        reason: 'Google Books must not receive an Open Library search',
      );
    });

    test(
      'uses the secondary catalogue after the selected request fails',
      () async {
        final hosts = <String>[];
        final client = MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'www.googleapis.com') {
            return http.Response('upstream unavailable', 503);
          }
          return http.Response(
            jsonEncode({
              'docs': [
                {'title': 'Dune', 'key': '/works/OL1W'},
              ],
              'numFound': 1,
            }),
            200,
          );
        });
        DataSources.apply(
          const DataSourceConfig(books: BooksApiSource.googleBooks),
        );

        final result = await OpenLibraryService.search('dune', client: client);

        expect(result.docs, hasLength(1));
        expect(hosts.first, 'www.googleapis.com');
        expect(hosts.last, 'openlibrary.org');
      },
    );

    test(
      'does not query the secondary catalogue for an empty result',
      () async {
        final hosts = <String>[];
        final client = MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'www.googleapis.com') {
            return http.Response(jsonEncode({'items': []}), 200);
          }
          return http.Response(
            jsonEncode({
              'docs': [
                {'title': 'Dune', 'key': '/works/OL1W'},
              ],
              'numFound': 1,
            }),
            200,
          );
        });
        DataSources.apply(
          const DataSourceConfig(books: BooksApiSource.googleBooks),
        );

        final result = await OpenLibraryService.search('dune', client: client);

        expect(result.docs, isEmpty);
        expect(hosts, everyElement('www.googleapis.com'));
        expect(result.failed, isFalse);
      },
    );
  });

  group('Open Library Google Books adapter', () {
    test('maps a Google volume to the shared book shape', () {
      final doc = OpenLibraryService.googleVolumeToDoc({
        'id': 'abc123',
        'volumeInfo': {
          'title': 'Dune',
          'authors': ['Frank Herbert'],
          'industryIdentifiers': [
            {'type': 'ISBN_10', 'identifier': '0441013597'},
            {'type': 'ISBN_13', 'identifier': '9780441013593'},
          ],
          'imageLinks': {
            'thumbnail': 'http://books.google.com/books/content?id=abc123',
          },
          'pageCount': 412,
          'categories': ['Fiction', 'Science Fiction'],
          'publishedDate': '1965-08-01',
        },
      });

      expect(doc, isNotNull);
      expect(doc!['key'], 'google:abc123');
      expect(doc['author_name'], ['Frank Herbert']);
      expect(doc['isbn'], ['9780441013593']);
      expect(
        doc['cover_url'],
        'https://books.google.com/books/content?id=abc123&zoom=3',
      );
      expect(doc['number_of_pages_median'], 412);
      expect(doc['first_publish_year'], 1965);

      final book = OpenLibraryService.resultToBook(doc);
      expect(book!['title'], 'Dune');
      expect(book['author'], 'Frank Herbert');
      expect(book['isbn'], '9780441013593');
      expect(
        book['coverUrl'],
        'https://books.google.com/books/content?id=abc123&zoom=3',
      );
      expect(book['categories'], ['Fiction', 'Science Fiction']);
    });

    test('rejects volumes without a title', () {
      expect(
        OpenLibraryService.googleVolumeToDoc({
          'id': 'no-title',
          'volumeInfo': {
            'authors': ['Someone'],
          },
        }),
        isNull,
      );
    });
  });

  group('OpenLibraryService cover and description', () {
    test('asks for the large Open Library cover and ISBN fallback', () {
      final withCover = OpenLibraryService.resultToBook({
        'title': 'Dune',
        'cover_i': 11481354,
      });
      expect(
        withCover!['coverUrl'],
        'https://covers.openlibrary.org/b/id/11481354-L.jpg',
      );

      final withIsbn = OpenLibraryService.resultToBook({
        'title': 'Dune',
        'isbn': ['9780441013593'],
      });
      expect(
        withIsbn!['coverUrl'],
        'https://covers.openlibrary.org/b/isbn/9780441013593-L.jpg',
      );
    });

    test('reads a description object from the search document', () {
      final book = OpenLibraryService.resultToBook({
        'title': 'Dune',
        'description': {'type': '/type/text', 'value': 'A desert planet.'},
      });
      expect(book!['description'], 'A desert planet.');
    });
  });

  group('PlacesApiService Nominatim parser', () {
    test('uses the place name instead of the address street line', () {
      final place = PlaceResult.fromJson({
        'name': 'Sagrada Família',
        'display_name': 'Carrer de Mallorca, 401, Barcelona, España',
        'lat': '41.4036',
        'lon': '2.1744',
      })!;

      expect(place.name, 'Sagrada Família');
      expect(place.photoQuery, 'Sagrada Família');
      expect(place.displayName, contains('Carrer de Mallorca'));
      expect(place.lat, 41.4036);
      expect(place.lon, 2.1744);
    });

    test('falls back to the display name when the place has no name', () {
      final place = PlaceResult.fromJson({
        'display_name': 'Madrid, España',
        'lat': '40.4168',
        'lon': '-3.7038',
      })!;

      expect(place.photoQuery, 'Madrid, España');
    });

    test('rejects missing or out-of-range coordinates', () {
      expect(PlaceResult.fromJson({'name': 'No coordinates'}), isNull);
      expect(
        PlaceResult.fromJson({'name': 'Bad', 'lat': '91', 'lon': '0'}),
        isNull,
      );
    });
  });

  group('PlacesApiService photo source filter', () {
    test('keeps the article of the place that was searched for', () {
      expect(
        PlacesApiService.titleMatchesQuery(
          'Sagrada Familia',
          'Basílica de la Sagrada Família',
        ),
        isTrue,
      );
      expect(
        PlacesApiService.titleMatchesQuery(
          'Basílica de la Sagrada Familia',
          'Basílica de la Sagrada Família',
        ),
        isTrue,
      );
    });

    test('drops other places with a similar name', () {
      expect(
        PlacesApiService.titleMatchesQuery(
          'Templo Expiatorio de la Sagrada Familia',
          'Basílica de la Sagrada Família',
        ),
        isFalse,
      );
      expect(
        PlacesApiService.titleMatchesQuery(
          'Catedral basílica de la Sagrada Familia (Nairobi)',
          'Basílica de la Sagrada Família',
        ),
        isFalse,
      );
      expect(
        PlacesApiService.titleMatchesQuery(
          'La Sagrada Familia (Goya)',
          'Basílica de la Sagrada Família',
        ),
        isFalse,
      );
      expect(
        PlacesApiService.titleMatchesQuery(
          'Basílica',
          'Basílica de la Sagrada Família',
        ),
        isFalse,
      );
    });

    test('leaves out the plans and paintings of a place', () {
      expect(
        PlacesApiService.looksLikeDocument(
          'File:Plànol de la Sagrada Família.jpg',
        ),
        isTrue,
      );
      expect(
        PlacesApiService.looksLikeDocument(
          'File:Plano general de la Sagrada Familia.jpg',
        ),
        isTrue,
      );
      expect(
        PlacesApiService.looksLikeDocument(
          'File:(Barcelona) Pulpits of La Sagrada Família.jpg',
        ),
        isFalse,
      );
    });
  });

  group('PlacesApiService Google parser', () {
    test('maps a Places API (New) result', () {
      final place = PlacesApiService.parseGooglePlace({
        'displayName': {'text': 'Sagrada Família'},
        'formattedAddress': 'Carrer de Mallorca, 401, Barcelona',
        'location': {'latitude': 41.4036, 'longitude': 2.1744},
      });

      expect(place, isNotNull);
      expect(place!.name, 'Sagrada Família');
      expect(place.displayName, 'Carrer de Mallorca, 401, Barcelona');
      expect(place.photoQuery, 'Sagrada Família');
      expect(place.lat, 41.4036);
      expect(place.lon, 2.1744);
    });

    test('rejects a place without coordinates and reads reverse geocoding', () {
      expect(
        PlacesApiService.parseGooglePlace({
          'displayName': {'text': 'No coordinates'},
        }),
        isNull,
      );

      expect(
        PlacesApiService.parseGoogleReverseGeocode({
          'status': 'OK',
          'results': [
            {'formatted_address': 'Madrid, Spain'},
          ],
        }),
        'Madrid, Spain',
      );
      expect(
        PlacesApiService.parseGoogleReverseGeocode({'status': 'OK'}),
        isNull,
      );
    });
  });
}
