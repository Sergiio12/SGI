// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../services/holiday_service.dart';
import '../utils/logging.dart';

/// Returns the holidays for [year] in [countryCode], or `null` when the answer
/// is unknown (the request failed).
typedef HolidayFetcher =
    Future<List<PublicHoliday>?> Function(int year, String countryCode);

class HolidayProvider extends ChangeNotifier {
  HolidayProvider({
    HolidayFetcher? fetch,
    DateTime Function()? clock,
    this.retryAfter = const Duration(minutes: 5),
  }) : _fetch = fetch ?? HolidayService.fetchHolidaysForRange,
       _clock = clock ?? DateTime.now;

  final HolidayFetcher _fetch;
  final DateTime Function() _clock;

  /// How long a failed request is remembered. The calendar asks for holidays
  /// on every build, so without this an outage would mean one HTTP request per
  /// frame; with it, the screen keeps repainting and the data comes back on
  /// its own when the network does.
  final Duration retryAfter;

  List<PublicHoliday> _holidays = [];
  List<PublicHoliday>? _rawHolidays;
  String? _loadedCountry;
  int? _loadedYear;
  String? _loadedRegion;
  bool _isLoading = false;

  /// Last failed (country, year, region) and when it failed, for [retryAfter].
  String? _failedCountry;
  int? _failedYear;
  String? _failedRegion;
  DateTime? _failedAt;
  Timer? _retryTimer;

  /// Newest request made while another one was in flight.
  String? _queuedCountry;
  int? _queuedYear;
  String? _queuedRegion;

  List<PublicHoliday> get holidays => _holidays;
  bool get isLoading => _isLoading;

  Set<DateTime> get holidayDates {
    final dates = <DateTime>{};
    for (final h in _holidays) {
      dates.add(DateTime(h.date.year, h.date.month, h.date.day));
    }
    return dates;
  }

  bool isHoliday(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return holidayDates.contains(d);
  }

  String? holidayName(DateTime date, {String languageCode = 'es'}) {
    final d = DateTime(date.year, date.month, date.day);
    for (final h in _holidays) {
      final hd = DateTime(h.date.year, h.date.month, h.date.day);
      if (hd == d) {
        if (languageCode == 'en' || h.localName.isEmpty) return h.name;
        return h.localName;
      }
    }
    return null;
  }

  /// Loads the holidays of [countryCode] for [year] at most once.
  ///
  /// [regionCode] is an ISO 3166-2 code (for example `ES-CT`). National
  /// holidays always apply; regional ones only when the selected code is in
  /// their `counties` list. Changing the region reuses the cached response
  /// instead of making another request.
  ///
  /// Safe to call from a widget's build: repeated calls with the same triple
  /// are free, including after an answer of "no holidays". A failed request is
  /// remembered for [retryAfter] instead of being repeated immediately.
  Future<void> loadHolidays(
    String countryCode,
    int year, {
    String? regionCode,
  }) async {
    if (_isLoading) {
      // The calendar has already recorded the new pair, so a dropped request
      // would not be retried by the next build. Remember the newest one.
      _queuedCountry = countryCode;
      _queuedYear = year;
      _queuedRegion = regionCode;
      return;
    }

    final sameSource =
        _loadedCountry == countryCode &&
        _loadedYear == year &&
        _rawHolidays != null;
    if (sameSource) {
      if (_loadedRegion == regionCode) return;
      _loadedRegion = regionCode;
      _applyHolidays();
      notifyListeners();
      return;
    }

    if (_isRecentlyFailed(countryCode, year, regionCode)) return;

    _retryTimer?.cancel();
    _retryTimer = null;
    _isLoading = true;
    notifyListeners();

    List<PublicHoliday>? raw;
    try {
      raw = await _fetch(year, countryCode);
    } catch (e, st) {
      // The service already swallows its own errors; this is the last line of
      // defence so a provider bug cannot surface as an uncaught zone error.
      logError('HolidayProvider.loadHolidays', e, st);
      raw = null;
    } finally {
      _isLoading = false;
    }

    if (raw == null) {
      _failedCountry = countryCode;
      _failedYear = year;
      _failedRegion = regionCode;
      _failedAt = _clock();
      // Do not keep another country's holidays on screen: they would read as
      // this country's, and the calendar cannot tell them apart. Clearing the
      // pair as well keeps "loaded" from pointing at a list that is gone.
      _rawHolidays = null;
      _holidays = [];
      _loadedCountry = null;
      _loadedYear = null;
      _loadedRegion = null;
      _scheduleRetry(countryCode, year, regionCode);
      logWarning(
        'HolidayProvider: holidays unavailable for $countryCode $year',
      );
    } else {
      _rawHolidays = raw;
      _loadedCountry = countryCode;
      _loadedYear = year;
      _loadedRegion = regionCode;
      _failedCountry = null;
      _failedYear = null;
      _failedRegion = null;
      _failedAt = null;
      _retryTimer?.cancel();
      _retryTimer = null;
      _applyHolidays();
    }
    notifyListeners();

    final queuedCountry = _queuedCountry;
    final queuedYear = _queuedYear;
    final queuedRegion = _queuedRegion;
    _queuedCountry = null;
    _queuedYear = null;
    _queuedRegion = null;
    if (queuedCountry != null &&
        queuedYear != null &&
        !(queuedCountry == _loadedCountry &&
            queuedYear == _loadedYear &&
            queuedRegion == _loadedRegion)) {
      await loadHolidays(queuedCountry, queuedYear, regionCode: queuedRegion);
    }
  }

  void _applyHolidays() {
    final raw = _rawHolidays;
    if (raw == null) {
      _holidays = [];
      return;
    }
    final seen = <String>{};
    _holidays = raw.where((holiday) {
      if (!holiday.appliesToRegion(_loadedRegion)) return false;
      final key =
          '${holiday.date.year}-${holiday.date.month}-${holiday.date.day}';
      if (seen.contains(key)) return false;
      seen.add(key);
      return true;
    }).toList();
  }

  bool _isRecentlyFailed(String countryCode, int year, String? regionCode) {
    final failedAt = _failedAt;
    if (failedAt == null) return false;
    if (_failedCountry != countryCode ||
        _failedYear != year ||
        _failedRegion != regionCode) {
      return false;
    }
    return _clock().difference(failedAt) < retryAfter;
  }

  void _scheduleRetry(String countryCode, int year, String? regionCode) {
    _retryTimer?.cancel();
    _retryTimer = Timer(retryAfter, () {
      _retryTimer = null;
      if (_failedCountry != countryCode ||
          _failedYear != year ||
          _failedRegion != regionCode) {
        return;
      }
      // The timer only exists after the cooldown. Clear the marker so the
      // retry is not rejected by the clock check it was scheduled for.
      _failedAt = null;
      _failedRegion = null;
      // Keep the region of the failed request: a retry without it would load
      // the raw list with no region and hide every regional holiday.
      unawaited(loadHolidays(countryCode, year, regionCode: regionCode));
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _retryTimer = null;
    super.dispose();
  }
}
