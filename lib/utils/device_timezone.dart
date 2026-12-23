// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Neutral fallback when neither a stored nor a device zone can be resolved.
const String kFallbackTimezone = 'UTC';

/// Initializes the IANA database at most once.
///
/// `initializeTimeZones()` also resets the local zone to UTC, so calling it
/// again after the notification service configured a zone would silently move
/// every reminder. The shipped database is checked before initializing.
void ensureTimezonesInitialized() {
  if (!tz.timeZoneDatabase.isInitialized) tz_data.initializeTimeZones();
}

/// Best-effort IANA identifier (e.g. "Europe/Madrid") of the device clock.
///
/// Returns null when the platform cannot report it (unsupported platform,
/// method channel not registered in a widget test, ...) or when the reported
/// value is not a known IANA zone.
Future<String?> detectDeviceTimezone() async {
  ensureTimezonesInitialized();
  try {
    // The native channel can be unavailable (or wedge) on some emulators and
    // OEM builds. A stored zone or UTC is a valid fallback; startup must not
    // wait forever for this optional query.
    final identifier = (await FlutterTimezone.getLocalTimezone().timeout(
      const Duration(seconds: 2),
    )).identifier;
    if (identifier.isEmpty) return null;
    // Throws LocationNotFoundException for unknown identifiers.
    tz.getLocation(identifier);
    return identifier;
  } catch (_) {
    return null;
  }
}

/// Whether [identifier] exists in the bundled IANA database.
bool isKnownTimezone(String identifier) {
  if (identifier.trim().isEmpty) return false;
  ensureTimezonesInitialized();
  try {
    tz.getLocation(identifier.trim());
    return true;
  } catch (_) {
    return false;
  }
}

/// Resolves the stored preference, falling back to the device zone and then
/// UTC. An invalid stored value never reaches scheduling.
String resolveTimezonePreference(String? stored, String? deviceTimezone) {
  final fallback = deviceTimezone != null && isKnownTimezone(deviceTimezone)
      ? deviceTimezone
      : kFallbackTimezone;
  final clean = stored?.trim();
  if (clean == null || clean.isEmpty) return fallback;
  return isKnownTimezone(clean) ? clean : fallback;
}

/// "Madrid" from "Europe/Madrid"; the full identifier stays visible in the
/// picker so two cities with the same name can still be told apart.
String timezoneCity(String identifier) {
  final clean = identifier.trim();
  if (clean.isEmpty) return kFallbackTimezone;
  final parts = clean.split('/');
  return parts.last.replaceAll('_', ' ');
}

/// Compact label for a fixed UTC offset: "UTC+1", "UTC-5", "UTC+05:30".
String timezoneOffsetLabelFromDuration(Duration offset) {
  if (offset == Duration.zero) return 'UTC';
  final sign = offset.isNegative ? '-' : '+';
  final minutes = offset.inMinutes.abs();
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return 'UTC$sign$hours';
  return 'UTC$sign${hours.toString().padLeft(2, '0')}:'
      '${rest.toString().padLeft(2, '0')}';
}

/// Compact label of the device clock offset, safe for narrow time gutters.
String localTimezoneLabel({DateTime? now}) =>
    timezoneOffsetLabelFromDuration((now ?? DateTime.now()).timeZoneOffset);

/// "UTC+02:00", "UTC-05:00" or "UTC" for the current instant.
String timezoneOffsetLabel(String identifier, {DateTime? at}) {
  if (!isKnownTimezone(identifier)) return '';
  try {
    final location = tz.getLocation(identifier.trim());
    final offset = location
        .timeZone((at ?? DateTime.now()).millisecondsSinceEpoch)
        .offset;
    if (offset == Duration.zero) return 'UTC';
    final sign = offset.isNegative ? '-' : '+';
    final minutes = offset.inMinutes.abs();
    final hours = (minutes ~/ 60).toString().padLeft(2, '0');
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return 'UTC$sign$hours:$rest';
  } catch (_) {
    return '';
  }
}

/// One row of the time-zone picker.
class TimezoneChoice {
  final String id;
  final String city;
  final String region;
  final String offsetLabel;

  const TimezoneChoice({
    required this.id,
    required this.city,
    required this.region,
    required this.offsetLabel,
  });

  String get label => '$city · $offsetLabel';
}

/// Every IANA zone in the bundled database, sorted by city.
List<TimezoneChoice> timezoneChoices({DateTime? at}) {
  ensureTimezonesInitialized();
  final now = at ?? DateTime.now();
  final choices = <TimezoneChoice>[];
  for (final location in tz.timeZoneDatabase.locations.values) {
    final id = location.name;
    if (id != 'UTC' && !id.contains('/')) continue;
    final parts = id.split('/');
    choices.add(
      TimezoneChoice(
        id: id,
        city: parts.last.replaceAll('_', ' '),
        region: parts.length > 1 ? parts.take(parts.length - 1).join('/') : id,
        offsetLabel: timezoneOffsetLabel(id, at: now),
      ),
    );
  }
  choices.sort((a, b) {
    final byCity = a.city.toLowerCase().compareTo(b.city.toLowerCase());
    return byCity != 0 ? byCity : a.id.compareTo(b.id);
  });
  return choices;
}
