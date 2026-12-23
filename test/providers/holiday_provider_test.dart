// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/holiday_provider.dart';
import 'package:second_brain/services/holiday_service.dart';

PublicHoliday _holiday(
  DateTime date,
  String name, {
  bool global = true,
  List<String> counties = const [],
}) => PublicHoliday(
  date: date,
  name: name,
  localName: name,
  countryCode: 'ES',
  fixed: false,
  global: global,
  counties: counties,
);

void main() {
  late int requests;
  late List<PublicHoliday>? answer;
  late Completer<void>? gate;
  late DateTime now;

  HolidayProvider buildProvider() => HolidayProvider(
    fetch: (year, country) async {
      requests++;
      final pending = gate;
      if (pending != null) await pending.future;
      return answer;
    },
    clock: () => now,
  );

  setUp(() {
    requests = 0;
    answer = <PublicHoliday>[
      _holiday(DateTime(2026, 1, 6), 'Reyes'),
      _holiday(DateTime(2026, 5, 1), 'Trabajo'),
    ];
    gate = null;
    now = DateTime(2026, 10, 19, 12);
  });

  group('HolidayProvider - one request per country and year', () {
    test('a second call with the same pair is free', () async {
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);

      expect(requests, 1);
      expect(provider.holidays, hasLength(2));
      expect(provider.isLoading, isFalse);
    });

    test('an answer of "no holidays" is cached too', () async {
      // This is the regression: the calendar schedules loadHolidays on every
      // build, and an empty list used to mean "not loaded yet", so a country
      // without published holidays (or with none that year) refetched on every
      // single frame.
      answer = <PublicHoliday>[];
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);

      expect(requests, 1);
      expect(provider.holidays, isEmpty);
    });

    test('a new year or a new country refetches', () async {
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2027);
      await provider.loadHolidays('FR', 2027);

      expect(requests, 3);
    });

    test('the same date twice is stored once', () async {
      answer = <PublicHoliday>[
        _holiday(DateTime(2026, 1, 6), 'Reyes'),
        _holiday(DateTime(2026, 1, 6), 'Epifania'),
      ];
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);

      expect(provider.holidays, hasLength(1));
      expect(provider.isHoliday(DateTime(2026, 1, 6)), isTrue);
      expect(provider.holidayName(DateTime(2026, 1, 6)), 'Reyes');
    });

    test(
      'regional holidays are filtered by region without refetching',
      () async {
        answer = <PublicHoliday>[
          _holiday(DateTime(2026, 1, 1), 'Nacional'),
          _holiday(
            DateTime(2026, 1, 6),
            'Catalana',
            global: false,
            counties: ['ES-CT'],
          ),
          _holiday(
            DateTime(2026, 5, 2),
            'Madrileña',
            global: false,
            counties: ['ES-MD'],
          ),
        ];
        final provider = buildProvider();

        await provider.loadHolidays('ES', 2026);
        expect(provider.holidays.map((h) => h.name), ['Nacional']);
        expect(requests, 1);

        await provider.loadHolidays('ES', 2026, regionCode: 'ES-CT');
        expect(provider.holidays.map((h) => h.name), ['Nacional', 'Catalana']);
        expect(requests, 1);

        await provider.loadHolidays('ES', 2026, regionCode: 'ES-MD');
        expect(provider.holidays.map((h) => h.name), ['Nacional', 'Madrileña']);
        expect(requests, 1);
      },
    );

    test('a redundant call does not notify listeners', () async {
      final provider = buildProvider();
      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.loadHolidays('ES', 2026);
      final afterLoad = notifications;
      await provider.loadHolidays('ES', 2026);

      expect(afterLoad, greaterThan(0));
      expect(notifications, afterLoad);
    });
  });

  group('HolidayProvider - failures', () {
    test('a failed request is not repeated while the cooldown lasts', () async {
      answer = null;
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2026);

      expect(requests, 1);
      expect(provider.holidays, isEmpty);
      expect(provider.isLoading, isFalse);
    });

    test('after the cooldown the request is attempted again', () async {
      answer = null;
      final provider = buildProvider();

      await provider.loadHolidays('ES', 2026);
      now = now.add(const Duration(minutes: 4));
      await provider.loadHolidays('ES', 2026);
      expect(requests, 1, reason: 'still inside the cooldown');

      now = now.add(const Duration(minutes: 2));
      answer = <PublicHoliday>[_holiday(DateTime(2026, 1, 6), 'Reyes')];
      await provider.loadHolidays('ES', 2026);
      expect(requests, 2);
      expect(provider.holidays, hasLength(1));

      // A success wipes the cooldown: the pair is now loaded.
      await provider.loadHolidays('ES', 2026);
      expect(requests, 2);
    });

    test('a failed request is retried automatically', () async {
      answer = null;
      final provider = HolidayProvider(
        fetch: (year, country) async {
          requests++;
          return answer;
        },
        clock: () => now,
        retryAfter: const Duration(milliseconds: 20),
      );

      await provider.loadHolidays('ES', 2026);
      expect(requests, 1);

      answer = <PublicHoliday>[_holiday(DateTime(2026, 1, 6), 'Reyes')];
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(requests, 2);
      expect(provider.holidays, hasLength(1));
      provider.dispose();
    });

    test('the automatic retry keeps the selected region', () async {
      answer = null;
      final provider = HolidayProvider(
        fetch: (year, country) async {
          requests++;
          return answer;
        },
        clock: () => now,
        retryAfter: const Duration(milliseconds: 20),
      );
      addTearDown(provider.dispose);

      await provider.loadHolidays('ES', 2026, regionCode: 'ES-CT');
      expect(provider.holidays, isEmpty);

      answer = <PublicHoliday>[
        _holiday(DateTime(2026, 1, 1), 'Nacional'),
        _holiday(
          DateTime(2026, 9, 11),
          'Catalana',
          global: false,
          counties: ['ES-CT'],
        ),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(requests, 2);
      expect(provider.holidays.map((holiday) => holiday.name), [
        'Nacional',
        'Catalana',
      ]);
    });

    test(
      'changing region after a failure is not blocked by the old one',
      () async {
        answer = null;
        var requests = 0;
        final provider = HolidayProvider(
          fetch: (year, country) async {
            requests++;
            return answer;
          },
          clock: () => now,
        );
        addTearDown(provider.dispose);

        await provider.loadHolidays('ES', 2026, regionCode: 'ES-CT');
        answer = <PublicHoliday>[
          _holiday(DateTime(2026, 1, 1), 'Nacional'),
          _holiday(
            DateTime(2026, 5, 2),
            'Madrileña',
            global: false,
            counties: ['ES-MD'],
          ),
        ];

        await provider.loadHolidays('ES', 2026, regionCode: 'ES-MD');

        expect(requests, 2);
        expect(provider.holidays.map((holiday) => holiday.name), [
          'Nacional',
          'Madrileña',
        ]);
      },
    );

    test('a failed switch drops the previous country\'s holidays', () async {
      final provider = buildProvider();
      await provider.loadHolidays('ES', 2026);
      expect(provider.holidays, hasLength(2));

      answer = null;
      await provider.loadHolidays('FR', 2026);

      expect(
        provider.holidays,
        isEmpty,
        reason: 'Spanish holidays must not pass as French ones',
      );
    });

    test(
      'a different country is not blocked by another one\'s cooldown',
      () async {
        answer = null;
        final provider = buildProvider();
        await provider.loadHolidays('ES', 2026);

        answer = <PublicHoliday>[_holiday(DateTime(2026, 7, 14), 'Bastille')];
        await provider.loadHolidays('FR', 2026);

        expect(requests, 2);
        expect(provider.holidays, hasLength(1));
      },
    );

    test('a request already in flight dedupes the next call', () async {
      gate = Completer<void>();
      final provider = buildProvider();

      final first = provider.loadHolidays('ES', 2026);
      final second = provider.loadHolidays('ES', 2026);
      expect(provider.isLoading, isTrue);

      gate!.complete();
      await Future.wait([first, second]);

      expect(requests, 1);
      expect(provider.isLoading, isFalse);
      expect(provider.holidays, hasLength(2));
    });

    test('a request for another year replaces the one in flight', () async {
      gate = Completer<void>();
      final provider = HolidayProvider(
        fetch: (year, country) async {
          requests++;
          if (year == 2026) await gate!.future;
          return <PublicHoliday>[_holiday(DateTime(year, 1, 6), 'Reyes $year')];
        },
        clock: () => now,
      );

      final first = provider.loadHolidays('ES', 2026);
      await provider.loadHolidays('ES', 2027);
      gate!.complete();
      await first;

      expect(requests, 2);
      expect(provider.holidays.single.name, 'Reyes 2027');
      expect(provider.isLoading, isFalse);
    });

    test('an exception from the fetcher is not rethrown', () async {
      final provider = HolidayProvider(
        fetch: (year, country) async => throw StateError('boom'),
        clock: () => now,
      );

      await expectLater(provider.loadHolidays('ES', 2026), completes);
      expect(provider.isLoading, isFalse);
      expect(provider.holidays, isEmpty);
    });
  });
}
