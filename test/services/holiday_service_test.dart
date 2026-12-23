// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/holiday_service.dart';

String _holidayResponse() => jsonEncode([
  {
    'date': '2026-01-01',
    'localName': 'Año Nuevo',
    'name': "New Year's Day",
    'countryCode': 'ES',
    'fixed': false,
    'global': true,
  },
]);

void main() {
  test('uses the canonical host and keeps the local name', () async {
    final hosts = <String>[];
    final client = MockClient((request) async {
      hosts.add(request.url.host);
      return http.Response(
        _holidayResponse(),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final holidays = await HolidayService.fetchHolidays(
      2026,
      'ES',
      client: client,
    );

    expect(hosts, ['nagerholidays.com']);
    expect(holidays, hasLength(1));
    expect(holidays!.single.localName, 'Año Nuevo');
    expect(holidays.single.date, DateTime(2026, 1, 1));
  });

  test('falls back to the legacy host when the canonical one fails', () async {
    final hosts = <String>[];
    final client = MockClient((request) async {
      hosts.add(request.url.host);
      if (request.url.host == 'nagerholidays.com') {
        return http.Response('not found', 404);
      }
      return http.Response(
        _holidayResponse(),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final holidays = await HolidayService.fetchHolidays(
      2026,
      'ES',
      client: client,
    );

    expect(hosts, ['nagerholidays.com', 'date.nager.at']);
    expect(holidays, hasLength(1));
    expect(holidays!.single.localName, 'Año Nuevo');
  });

  test('parses counties and holiday types for regional filtering', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode([
          {
            'date': '2026-01-06',
            'localName': 'Epifanía',
            'name': 'Epiphany',
            'countryCode': 'ES',
            'fixed': false,
            'global': false,
            'counties': ['ES-CT', 'ES-AN'],
            'types': ['Public', 'Bank'],
          },
        ]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final holidays = await HolidayService.fetchHolidays(
      2026,
      'ES',
      client: client,
    );

    expect(holidays, hasLength(1));
    expect(holidays!.single.counties, ['ES-CT', 'ES-AN']);
    expect(holidays.single.types, ['Public', 'Bank']);
    expect(holidays.single.appliesToRegion(null), isFalse);
    expect(holidays.single.appliesToRegion('ES-CT'), isTrue);
    expect(holidays.single.appliesToRegion('ES-MD'), isFalse);
  });

  test('does not fall back after a valid empty answer', () async {
    final hosts = <String>[];
    final client = MockClient((request) async {
      hosts.add(request.url.host);
      return http.Response('[]', 200);
    });

    final holidays = await HolidayService.fetchHolidays(
      2026,
      'ES',
      client: client,
    );

    expect(hosts, ['nagerholidays.com']);
    expect(holidays, isEmpty);
  });

  test('returns null when both hosts fail', () async {
    final client = MockClient(
      (request) async => http.Response('unavailable', 404),
    );

    final holidays = await HolidayService.fetchHolidays(
      2026,
      'ES',
      client: client,
    );

    expect(holidays, isNull);
  });
}
