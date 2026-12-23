// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:intl/intl.dart';

import 'format_prefs.dart';
import 'localization.dart';

/// Human readable relative time ("3 hours ago"), localized through the
/// app-wide locale. Widgets that already have a [BuildContext] can keep using
/// this helper: the active locale is kept in sync by `SGIApp`.
String timeAgo(DateTime date) {
  final l10n = currentLocalizations();
  final now = DateTime.now();
  var diff = now.difference(date);
  // A future timestamp (clock skew, a date picked ahead) is not "ago".
  if (diff.isNegative) diff = Duration.zero;

  if (diff.inSeconds < 60) {
    return l10n.justNow;
  }
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return m == 1 ? l10n.timeAgoMinute : l10n.timeAgoMinutes(m);
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return h == 1 ? l10n.timeAgoHour : l10n.timeAgoHours(h);
  }
  if (diff.inDays < 7) {
    final d = diff.inDays;
    return d == 1 ? l10n.timeAgoDay : l10n.timeAgoDays(d);
  }
  if (diff.inDays < 30) {
    final w = diff.inDays ~/ 7;
    return w == 1 ? l10n.timeAgoWeek : l10n.timeAgoWeeks(w);
  }
  return DateFormat(
    FormatPrefs.longDate(padded: false),
    l10n.localeName,
  ).format(date);
}

/// Compact relative time for dense metadata rows ("3w", "5d", "4h").
///
/// Same thresholds as [timeAgo] but abbreviated, and the unit suffixes come
/// from the ARB so no language leaks a foreign abbreviation.
String timeAgoShort(DateTime date) {
  final l10n = currentLocalizations();
  var diff = DateTime.now().difference(date);
  if (diff.isNegative) diff = Duration.zero;

  if (diff.inSeconds < 60) return l10n.justNow;
  if (diff.inMinutes < 60) return '${diff.inMinutes}${l10n.timeAgoShortMinute}';
  if (diff.inHours < 24) return '${diff.inHours}${l10n.timeAgoShortHour}';
  if (diff.inDays < 7) return '${diff.inDays}${l10n.timeAgoShortDay}';
  if (diff.inDays < 30) {
    return '${diff.inDays ~/ 7}${l10n.timeAgoShortWeek}';
  }
  return DateFormat.MMMd(l10n.localeName).format(date);
}

/// Remaining lifetime of a trashed item before it is purged.
String daysUntilExpiry(DateTime deletedAt, {int maxDays = 30, DateTime? now}) {
  final l10n = currentLocalizations();
  final expiryDate = deletedAt.add(Duration(days: maxDays));
  final current = now ?? DateTime.now();
  if (current.isAfter(expiryDate)) return l10n.expired;
  final remaining = expiryDate.difference(current).inDays;
  if (remaining == 0) return l10n.expiresToday;
  if (remaining == 1) return l10n.expiresTomorrow;
  return l10n.expiresInDays(remaining);
}
