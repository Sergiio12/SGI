// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:http/http.dart' as http;

import '../utils/logging.dart';
import 'network/sgi_http.dart';

class PublicHoliday {
  final DateTime date;
  final String name;
  final String localName;
  final String countryCode;
  final bool fixed;
  final bool global;

  /// ISO 3166-2 codes of the regions where this holiday applies. Empty means
  /// the API did not publish a regional breakdown; [global] still decides.
  final List<String> counties;

  /// Nager holiday types (Public, Bank, School, Authorities, Optional...).
  final List<String> types;

  const PublicHoliday({
    required this.date,
    required this.name,
    required this.localName,
    required this.countryCode,
    required this.fixed,
    required this.global,
    this.counties = const [],
    this.types = const [],
  });

  /// Whether this holiday belongs to [regionCode]. National holidays apply
  /// everywhere; regional ones only to their listed ISO 3166-2 code. With no
  /// region selected only national holidays are shown, so two autonomous
  /// communities are never mixed.
  bool appliesToRegion(String? regionCode) {
    if (global) return true;
    if (regionCode == null || regionCode.isEmpty) return false;
    return counties.contains(regionCode);
  }

  /// Reads a holiday, or null when the entry is malformed: one broken record
  /// must not hide the whole year of holidays.
  static PublicHoliday? tryFromJson(Map<String, dynamic> json) {
    final raw = json['date'];
    if (raw is! String) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return PublicHoliday(
      date: DateTime(parsed.year, parsed.month, parsed.day),
      name: (json['name'] as String?) ?? '',
      localName: (json['localName'] as String?) ?? '',
      countryCode: (json['countryCode'] as String?) ?? '',
      fixed: (json['fixed'] as bool?) ?? false,
      global: (json['global'] as bool?) ?? true,
      counties:
          (json['counties'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      types:
          (json['types'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
    );
  }
}

class HolidayService {
  /// Nager.Date moved to nagerholidays.com. The canonical host still serves
  /// v3, which keeps [PublicHoliday.localName]; v4 dropped that field. The old
  /// host stays as a fallback while the redirect is alive.
  static const List<String> _hosts = ['nagerholidays.com', 'date.nager.at'];
  static final RegExp _countryCode = RegExp(r'^[A-Z]{2}$');
  static const Duration _timeout = Duration(seconds: 12);

  /// Holidays published for [year] in [countryCode], or `null` when the answer
  /// is unknown: the request failed (network, server or malformed body) and
  /// retrying later can still succeed.
  ///
  /// An empty list means the opposite: the request was answered and there is
  /// nothing to show. Keeping the two apart is what lets `HolidayProvider`
  /// cache a "no holidays" answer without mixing it with an outage.
  static Future<List<PublicHoliday>?> fetchHolidays(
    int year,
    String countryCode, {
    http.Client? client,
  }) async {
    // Validate inputs to avoid path injection (e.g. countryCode = "../../").
    // These are deterministic: no later request can turn them into data, so
    // they are an empty answer and not a failure.
    if (year < 1900 || year > 2100) return [];
    if (!_countryCode.hasMatch(countryCode)) {
      logWarning(
        'HolidayService: invalid countryCode rejected (length=${countryCode.length})',
      );
      return [];
    }
    for (final host in _hosts) {
      try {
        final data = await SgiHttp.getJson(
          Uri.https(host, '/api/v3/PublicHolidays/$year/$countryCode'),
          timeout: _timeout,
          client: client,
        );
        if (data is! List) continue;
        final holidays = <PublicHoliday>[];
        for (final entry in data) {
          if (entry is! Map<String, dynamic>) continue;
          final holiday = PublicHoliday.tryFromJson(entry);
          if (holiday != null) holidays.add(holiday);
        }
        return holidays;
      } catch (e, st) {
        logWarning('HolidayService: $host failed', e, st);
      }
    }
    return null;
  }

  /// [fetchHolidays] for every year in the range, or `null` if any year came
  /// back unknown: half a range is not a range, and the caller caches the
  /// result as complete.
  static Future<List<PublicHoliday>?> fetchHolidaysForRange(
    int year,
    String countryCode, {
    int? endYear,
    http.Client? client,
  }) async {
    final results = <PublicHoliday>[];
    final end = endYear ?? year;
    // Clamp range to prevent accidental fan-out (e.g. endYear far in future).
    final safeEnd = end.clamp(year, year + 5);
    for (int y = year; y <= safeEnd; y++) {
      final holidays = await fetchHolidays(y, countryCode, client: client);
      if (holidays == null) return null;
      results.addAll(holidays);
    }
    return results;
  }
}
