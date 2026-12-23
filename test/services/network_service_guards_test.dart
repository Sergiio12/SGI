// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/holiday_service.dart';
import 'package:second_brain/services/media_search_service.dart';
import 'package:second_brain/services/open_library_service.dart';
import 'package:second_brain/services/places_api_service.dart';

/// The network services were hardened in the first review round: inputs are
/// validated *before* a URL is built, so a hostile string never reaches a
/// third-party path. Those guards are the security property, and none of them
/// had a test.
///
/// Every case here uses an input the guard rejects, so none of them performs a
/// network request: the assertion is "it returned empty" rather than "it
/// returned data". Testing the success path needs an injectable `http.Client`,
/// which these static services do not take yet — that is a separate change.
void main() {
  group('OpenLibraryService cover URLs', () {
    test('builds a URL only from a numeric cover id', () {
      expect(
        OpenLibraryService.coverUrl('12345'),
        'https://covers.openlibrary.org/b/id/12345-M.jpg',
      );
      expect(OpenLibraryService.coverUrl('12345', size: 'L'),
          'https://covers.openlibrary.org/b/id/12345-L.jpg');
    });

    test('rejects anything that is not a plain number', () {
      // A non-numeric id would otherwise be interpolated into a CDN path.
      for (final id in <String?>[
        null,
        '',
        '   ',
        '../../admin',
        '12/34',
        '12%2F34',
        'abc',
        '12.5',
        '-1',
        '+1',
        '1e3',
      ]) {
        expect(OpenLibraryService.coverUrl(id), isEmpty, reason: 'id: $id');
      }
    });

    test('falls back to the medium size for an unknown size', () {
      expect(
        OpenLibraryService.coverUrl('7', size: 'XL'),
        'https://covers.openlibrary.org/b/id/7-M.jpg',
      );
      expect(
        OpenLibraryService.coverUrl('7', size: ''),
        'https://covers.openlibrary.org/b/id/7-M.jpg',
      );
    });

    test('keeps only ISBN-safe characters', () {
      expect(
        OpenLibraryService.isbnCoverUrl('978-3-16-148410-0'),
        'https://covers.openlibrary.org/b/isbn/978-3-16-148410-0-M.jpg',
      );
      expect(
        OpenLibraryService.isbnCoverUrl('9780345534185', size: 'S'),
        'https://covers.openlibrary.org/b/isbn/9780345534185-S.jpg',
      );
    });

    test('strips path and scheme characters from an ISBN', () {
      // Only digits, X/x and the hyphen survive the sanitizer, so no separator
      // can be smuggled into the URL path. Each of these keeps its digits and
      // must lose everything else.
      const prefix = 'https://covers.openlibrary.org/b/isbn/';
      for (final isbn in <String>[
        '12/34',
        '12.34',
        '12:34',
        '12 34',
        '12@34',
        '../../12/34',
        'https://evil.example/12.jpg',
      ]) {
        final url = OpenLibraryService.isbnCoverUrl(isbn);
        expect(url, startsWith(prefix), reason: 'isbn: $isbn');
        final segment = url.substring(prefix.length).split('-').first;
        expect(
          RegExp(r'^[0-9Xx-]+$').hasMatch(segment),
          isTrue,
          reason: 'isbn: $isbn produced $url',
        );
      }
    });

    test('an ISBN with no usable characters yields no URL', () {
      for (final isbn in <String?>[null, '', '   ', 'a/b:c@d', '../..']) {
        expect(OpenLibraryService.isbnCoverUrl(isbn), isEmpty, reason: 'isbn: $isbn');
      }
    });
  });

  group('query length guards', () {
    test('an empty or oversized query never reaches the network', () async {
      expect((await OpenLibraryService.search('')).docs, isEmpty);
      expect((await OpenLibraryService.search('   ')).docs, isEmpty);
      expect((await OpenLibraryService.search('x' * 201)).docs, isEmpty);
      expect((await MediaSearchService.search('')).results, isEmpty);
      expect((await MediaSearchService.search('x' * 121)).results, isEmpty);
    });

    test('an oversized query reports no results and no further pages', () async {
      final response = await OpenLibraryService.search('x' * 201);

      expect(response.totalResults, 0);
      expect(response.hasMore, isFalse);
    });
  });

  group('HolidayService input validation', () {
    test('rejects a country code that is not two uppercase letters', () async {
      // This is the path-injection guard: the code is interpolated into the URL.
      for (final code in <String>[
        '',
        'e',
        'esp',
        'ES ',
        ' ES',
        'es',
        '../../',
        'ES/../../x',
        'E1',
        'E\u00d1',
      ]) {
        expect(
          await HolidayService.fetchHolidays(2026, code),
          isEmpty,
          reason: 'countryCode: $code',
        );
      }
    });

    test('rejects a year outside the supported range', () async {
      for (final year in <int>[-1, 0, 1899, 2101, 99999]) {
        expect(
          await HolidayService.fetchHolidays(year, 'ES'),
          isEmpty,
          reason: 'year: $year',
        );
      }
    });

    // The accepted range (1900..2100 with two uppercase letters) is deliberately
    // not asserted here: a valid input performs a real request, and a unit test
    // must not depend on a third-party API being up. Pinning it needs an
    // injectable http.Client, which these static services do not take yet.
  });

  group('PlacesApiService map URLs', () {
    test('builds the documented Google Maps URLs', () {
      expect(
        PlacesApiService.getMapsUrl(40.4168, -3.7038),
        'https://www.google.com/maps/search/?api=1&query=40.4168,-3.7038',
      );
      expect(
        PlacesApiService.getMapsDirectionsUrl(40.4168, -3.7038, 41.3874, 2.1686),
        'https://www.google.com/maps/dir/?api=1'
        '&origin=40.4168,-3.7038&destination=41.3874,2.1686',
      );
    });

    test('stays on https and carries no user text', () {
      final url = PlacesApiService.getMapsUrl(1, 2);

      expect(url, startsWith('https://'));
      expect(url, isNot(contains(' ')));
      expect(url, isNot(contains('<')));
    });
  });
}
