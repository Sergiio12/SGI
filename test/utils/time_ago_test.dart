// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/utils/time_ago.dart';

/// Relative time is shown on cards, metadata rows and the trash screen. The
/// thresholds are what makes it readable, so each one is pinned here, together
/// with the fallback to an absolute date and the locale of the unit suffixes.
void main() {
  late String? previousLocale;
  late DateTime now;

  setUp(() {
    previousLocale = Intl.defaultLocale;
    Intl.defaultLocale = 'en';
    now = DateTime.now();
  });

  tearDown(() {
    Intl.defaultLocale = previousLocale;
  });

  DateTime ago(Duration duration) => now.subtract(duration);

  group('timeAgo', () {
    test('returns "just now" below a minute', () {
      expect(timeAgo(ago(const Duration(seconds: 0))), 'just now');
      expect(timeAgo(ago(const Duration(seconds: 59))), 'just now');
    });

    test('switches to minutes at exactly one minute', () {
      expect(timeAgo(ago(const Duration(seconds: 60))), '1 minute ago');
      expect(timeAgo(ago(const Duration(minutes: 5))), '5 minutes ago');
      expect(timeAgo(ago(const Duration(minutes: 59))), '59 minutes ago');
    });

    test('switches to hours at exactly one hour', () {
      expect(timeAgo(ago(const Duration(minutes: 60))), '1 hour ago');
      expect(timeAgo(ago(const Duration(hours: 3))), '3 hours ago');
      expect(timeAgo(ago(const Duration(hours: 23))), '23 hours ago');
    });

    test('switches to days at exactly one day', () {
      expect(timeAgo(ago(const Duration(hours: 24))), '1 day ago');
      expect(timeAgo(ago(const Duration(days: 6))), '6 days ago');
    });

    test('switches to weeks at exactly one week', () {
      expect(timeAgo(ago(const Duration(days: 7))), '1 week ago');
      expect(timeAgo(ago(const Duration(days: 29))), '4 weeks ago');
    });

    test('falls back to an absolute date from 30 days on', () {
      final old = ago(const Duration(days: 30));
      expect(timeAgo(old), DateFormat('d MMM yyyy', 'en').format(old));
      expect(timeAgo(old), contains('${old.year}'));
    });

    test('localizes the text, not only the date', () {
      Intl.defaultLocale = 'es';
      expect(timeAgo(ago(const Duration(minutes: 5))), 'Hace 5 minutos');
      expect(timeAgo(ago(const Duration(days: 1))), 'Hace 1 día');
      expect(
        timeAgo(ago(const Duration(days: 40))),
        DateFormat('d MMM yyyy', 'es').format(ago(const Duration(days: 40))),
      );
    });
  });

  group('timeAgoShort', () {
    test('abbreviates every unit', () {
      expect(timeAgoShort(ago(const Duration(seconds: 30))), 'just now');
      expect(timeAgoShort(ago(const Duration(minutes: 5))), '5m');
      expect(timeAgoShort(ago(const Duration(minutes: 60))), '1h');
      expect(timeAgoShort(ago(const Duration(hours: 2))), '2h');
      expect(timeAgoShort(ago(const Duration(days: 3))), '3d');
      expect(timeAgoShort(ago(const Duration(days: 8))), '1w');
    });

    test('falls back to a short date from 30 days on', () {
      final old = ago(const Duration(days: 30));
      expect(timeAgoShort(old), DateFormat.MMMd('en').format(old));
    });

    test('uses the localized unit suffixes', () {
      Intl.defaultLocale = 'es';
      expect(timeAgoShort(ago(const Duration(days: 8))), '1sem');
      expect(timeAgoShort(ago(const Duration(minutes: 30))), '30m');
      expect(timeAgoShort(ago(const Duration(hours: 5))), '5h');
    });
  });

  group('daysUntilExpiry', () {
    test('reports an item as expired once the window has passed', () {
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 31)), now: now),
        'Expired',
      );
    });

    test('describes the remaining days', () {
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 29)), now: now),
        'Expires tomorrow',
      );
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 28)), now: now),
        'Expires in 2 days',
      );
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 20)), now: now),
        'Expires in 10 days',
      );
    });

    test('honours the retention window', () {
      expect(
        daysUntilExpiry(
          now.subtract(const Duration(days: 5)),
          maxDays: 6,
          now: now,
        ),
        'Expires tomorrow',
      );
      expect(
        daysUntilExpiry(
          now.subtract(const Duration(days: 1)),
          maxDays: 3,
          now: now,
        ),
        'Expires in 2 days',
      );
    });

    test('localizes the remaining days', () {
      Intl.defaultLocale = 'es';
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 29)), now: now),
        'Expira mañana',
      );
      expect(
        daysUntilExpiry(now.subtract(const Duration(days: 20)), now: now),
        'Expira en 10 días',
      );
    });
  });
}
