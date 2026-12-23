// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../models/task.dart';
import '../utils/calendar_day.dart';

/// Raised when [QuickCaptureParser.parse] is given an empty title.
class EmptyQuickCaptureException implements Exception {
  const EmptyQuickCaptureException();

  @override
  String toString() => 'EmptyQuickCaptureException';
}

/// Result of interpreting one quick-capture line.
class QuickCaptureDraft {
  /// The text that is *not* metadata: what the user actually wants to do.
  final String title;

  /// Deadline inferred from the text. Date-only matches are set to
  /// [QuickCaptureParser.defaultHour]; [hasExplicitTime] tells them apart.
  final DateTime? dueDate;

  /// True when the user typed an hour, so the UI can show "mañana 18:00"
  /// instead of pretending "mañana" means 09:00.
  final bool hasExplicitTime;

  /// Explicit priority (`!alta`, `!!`, ...). Null when the text does not say.
  final TaskPriority? priority;

  /// Tags written as `#tag`, without the leading hash.
  final List<String> tags;

  /// Project name written as `@project`, without the leading at sign.
  final String? projectName;

  const QuickCaptureDraft({
    required this.title,
    this.dueDate,
    this.hasExplicitTime = false,
    this.priority,
    this.tags = const [],
    this.projectName,
  });

  /// True when the parser found no metadata at all.
  bool get isPlainTitle =>
      dueDate == null &&
      priority == null &&
      tags.isEmpty &&
      projectName == null;

  @override
  String toString() =>
      'QuickCaptureDraft(title: $title, dueDate: $dueDate, '
      'hasExplicitTime: $hasExplicitTime, priority: $priority, '
      'tags: $tags, project: $projectName)';
}

/// Turns one line of natural language into a task draft.
///
/// The point of a second brain is that capturing must cost less than forgetting.
/// Requiring a form for a date, a priority and three tags breaks that: by the
/// time the form is filled, the thought is gone. This parser accepts the syntax
/// people already type in chat:
///
/// ```
/// Comprar leche mañana #casa !alta
/// Llamar al gestor el viernes a las 18:30 @trabajo
/// Revisar el informe en 3 días
/// Buy milk tomorrow 6pm #errands !low
/// ```
///
/// Recognised metadata (each token is removed from the title):
///
/// * **Date**: `hoy`/`today`, `mañana`/`tomorrow`, `pasado mañana`,
///   weekday names in Spanish and English (optionally with `el`, `próximo`,
///   `next`), `en N días`/`in N days`, `dd/mm[/yyyy]` in the configured order,
///   and ISO `yyyy-mm-dd`.
/// * **Time**: `a las 18:30`, `18:30`, `18h`, `6pm`, `a las 6 pm`.
/// * **Priority**: `!urgente`, `!alta`, `!media`, `!baja` (and English), plus
///   the shorthand `!!` (urgent).
/// * **Tags**: `#tag`.
/// * **Project**: `@project`.
///
/// Anything it does not understand stays in the title, which is the safe
/// failure mode: no text is ever lost.
class QuickCaptureParser {
  const QuickCaptureParser._();

  /// Hour used when the text names a day but no time.
  static const int defaultHour = 9;

  static const int defaultMinute = 0;

  static final RegExp _tagPattern = RegExp(
    r'(?:^|\s)#([^\s#@,;]+)',
    unicode: true,
  );
  static final RegExp _projectPattern = RegExp(
    r'(?:^|\s)@([^\s#@,;]+)',
    unicode: true,
  );

  static const Map<String, TaskPriority> _priorityWords = {
    'urgente': TaskPriority.urgent,
    'urgent': TaskPriority.urgent,
    'alta': TaskPriority.high,
    'high': TaskPriority.high,
    'media': TaskPriority.medium,
    'medium': TaskPriority.medium,
    'baja': TaskPriority.low,
    'low': TaskPriority.low,
  };

  /// Weekday names mapped to [DateTime.weekday] (1 = Monday).
  static const Map<String, int> _weekdays = {
    'lunes': DateTime.monday,
    'martes': DateTime.tuesday,
    'miercoles': DateTime.wednesday,
    'miércoles': DateTime.wednesday,
    'jueves': DateTime.thursday,
    'viernes': DateTime.friday,
    'sabado': DateTime.saturday,
    'sábado': DateTime.saturday,
    'domingo': DateTime.sunday,
    'monday': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'friday': DateTime.friday,
    'saturday': DateTime.saturday,
    'sunday': DateTime.sunday,
  };

  static const Map<String, int> _months = {
    'enero': 1,
    'febrero': 2,
    'marzo': 3,
    'abril': 4,
    'mayo': 5,
    'junio': 6,
    'julio': 7,
    'agosto': 8,
    'septiembre': 9,
    'setiembre': 9,
    'octubre': 10,
    'noviembre': 11,
    'diciembre': 12,
    'january': 1,
    'february': 2,
    'march': 3,
    'april': 4,
    'may': 5,
    'june': 6,
    'july': 7,
    'august': 8,
    'september': 9,
    'october': 10,
    'november': 11,
    'december': 12,
  };

  /// Parses [input].
  ///
  /// [now] defaults to the wall clock and exists so tests (and the live preview
  /// while the user types) can pin the reference date. [dateFormat] is the
  /// configured `FormatPrefs.dateFormat` (`dayFirst`, `monthFirst` or `iso`) and
  /// decides how an ambiguous `12/03` is read.
  static QuickCaptureDraft parse(
    String input, {
    DateTime? now,
    String dateFormat = 'dayFirst',
  }) {
    final reference = now ?? DateTime.now();
    var text = input;

    final tags = <String>[];
    text = _extractAllPattern(text, _tagPattern, (tag) {
      // "Comprar leche #casa." must tag "casa", not "casa.".
      final clean = tag.trim().replaceAll(RegExp(r'[.,;:!?]+$'), '');
      if (clean.isNotEmpty &&
          !tags.any((t) => t.toLowerCase() == clean.toLowerCase())) {
        tags.add(clean);
      }
      return '';
    });

    String? projectName;
    text = _extractAllPattern(text, _projectPattern, (project) {
      final clean = project.trim().replaceAll(RegExp(r'[.,;:!?]+$'), '');
      if (clean.isNotEmpty && projectName == null) {
        projectName = clean;
      }
      return '';
    });

    final priorityResult = _extractPriority(text);
    text = priorityResult.$1;

    final timeResult = _extractTime(text);
    text = timeResult.$1;

    final dateResult = _extractDate(text, reference, dateFormat);
    text = dateResult.$1;

    DateTime? dueDate;
    if (dateResult.$2 != null) {
      final date = dateResult.$2!;
      final time = timeResult.$2;
      dueDate = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? defaultHour,
        time?.minute ?? defaultMinute,
      );
    } else if (timeResult.$2 != null) {
      final time = timeResult.$2!;
      var candidate = DateTime(
        reference.year,
        reference.month,
        reference.day,
        time.hour,
        time.minute,
      );
      // "a las 8" typed after 8 in the evening means tomorrow morning, not a
      // deadline in the past.
      if (candidate.isBefore(reference)) {
        candidate = addCalendarDays(candidate, 1);
      }
      dueDate = candidate;
    }

    final title = _tidyTitle(text);
    if (title.isEmpty) {
      throw const EmptyQuickCaptureException();
    }

    return QuickCaptureDraft(
      title: title,
      dueDate: dueDate,
      hasExplicitTime: timeResult.$2 != null,
      priority: priorityResult.$2,
      tags: List.unmodifiable(tags),
      projectName: projectName,
    );
  }

  /// Removes every match of [pattern] from [text], replacing it with the value
  /// returned by [onValue] for the first capture group.
  static String _extractAllPattern(
    String text,
    RegExp pattern,
    String Function(String value) onValue,
  ) {
    return text.replaceAllMapped(pattern, (match) {
      final value = onValue(match.group(1) ?? '');
      // Keep the whitespace that anchored the match so words do not fuse.
      return match.group(0)!.startsWith(' ') ? ' $value' : value;
    });
  }

  static (String, TaskPriority?) _extractPriority(String text) {
    // Shorthand first: `!!` before `!` so the explicit marker wins.
    final shorthand = RegExp(r'(?:^|\s)(!!+)(?=\s|$)');
    final shorthandMatch = shorthand.firstMatch(text);
    if (shorthandMatch != null) {
      final marks = shorthandMatch.group(1)!.length;
      final priority = marks >= 2 ? TaskPriority.urgent : TaskPriority.high;
      final cleaned = text.replaceRange(
        shorthandMatch.start,
        shorthandMatch.end,
        ' ',
      );
      return (cleaned, priority);
    }

    final word = RegExp(
      r'(?:^|\s)!(' +
          _priorityWords.keys.map(RegExp.escape).join('|') +
          r')(?=\s|$)',
      caseSensitive: false,
      unicode: true,
    );
    final match = word.firstMatch(text);
    if (match == null) return (text, null);
    final priority = _priorityWords[match.group(1)!.toLowerCase()];
    final cleaned = text.replaceRange(match.start, match.end, ' ');
    return (cleaned, priority);
  }

  /// Returns the remaining text and the parsed hour, when present.
  static (String, ({int hour, int minute})?) _extractTime(String text) {
    // 1. "a las 18:30", "a las 6 pm", "a las 18h"
    final explicit = RegExp(
      r'(?:^|\s)(?:a\s+las?|at)\s+(\d{1,2})(?::(\d{2}))?\s*(?:h(?:oras)?|hs|am|pm|a\.?m\.?|p\.?m\.?)?(?=\s|$)',
      caseSensitive: false,
    );
    final explicitMatch = explicit.firstMatch(text);
    if (explicitMatch != null) {
      final parsed = _clock(
        explicitMatch.group(1)!,
        explicitMatch.group(2),
        _meridiemOf(explicitMatch.group(0)!),
      );
      if (parsed != null) {
        return (
          text.replaceRange(explicitMatch.start, explicitMatch.end, ' '),
          parsed,
        );
      }
    }

    // 2. "18:30" / "18h30" / "6pm"
    final bare = RegExp(
      r'(?:^|\s)(\d{1,2})(?::(\d{2}))\s*(?:am|pm|a\.?m\.?|p\.?m\.?)?(?=\s|$)',
      caseSensitive: false,
    );
    final bareMatch = bare.firstMatch(text);
    if (bareMatch != null) {
      final parsed = _clock(
        bareMatch.group(1)!,
        bareMatch.group(2),
        _meridiemOf(bareMatch.group(0)!),
      );
      if (parsed != null) {
        return (text.replaceRange(bareMatch.start, bareMatch.end, ' '), parsed);
      }
    }

    // 3. "18h30" without a colon.
    final compact = RegExp(
      r'(?:^|\s)(\d{1,2})h(\d{2})(?=\s|$)',
      caseSensitive: false,
    );
    final compactMatch = compact.firstMatch(text);
    if (compactMatch != null) {
      final parsed = _clock(
        compactMatch.group(1)!,
        compactMatch.group(2),
        null,
      );
      if (parsed != null) {
        return (
          text.replaceRange(compactMatch.start, compactMatch.end, ' '),
          parsed,
        );
      }
    }

    // 4. "18h" and "6pm" without minutes. "horas" is deliberately not a unit
    // here: "estudiar 2 horas" is a duration, not a deadline.
    final hourOnly = RegExp(
      r'(?:^|\s)(\d{1,2})\s*(?:h|hs|am|pm|a\.?m\.?|p\.?m\.?)(?=\s|$)',
      caseSensitive: false,
    );
    final hourMatch = hourOnly.firstMatch(text);
    if (hourMatch != null) {
      final parsed = _clock(
        hourMatch.group(1)!,
        null,
        _meridiemOf(hourMatch.group(0)!),
      );
      if (parsed != null) {
        return (text.replaceRange(hourMatch.start, hourMatch.end, ' '), parsed);
      }
    }

    return (text, null);
  }

  static ({int hour, int minute})? _clock(
    String hourText,
    String? minuteText,
    String? meridiem,
  ) {
    var hour = int.tryParse(hourText);
    final minute = minuteText == null ? 0 : int.tryParse(minuteText);
    if (hour == null || minute == null) return null;
    if (minute < 0 || minute > 59) return null;
    if (meridiem == 'pm' && hour < 12) hour += 12;
    if (meridiem == 'am' && hour == 12) hour = 0;
    if (hour < 0 || hour > 23) return null;
    return (hour: hour, minute: minute);
  }

  static String? _meridiemOf(String raw) {
    final lower = raw.toLowerCase().replaceAll('.', '');
    if (lower.contains('pm')) return 'pm';
    if (lower.contains('am')) return 'am';
    return null;
  }

  /// Returns the remaining text and the parsed date (at midnight).
  ///
  /// Patterns are matched against [text] itself, never against a lowercased
  /// copy: `toLowerCase()` changes the UTF-16 length of some characters
  /// (e.g. 'İ'), so indices from a match on the lowercase copy could point
  /// past the end of the original string. All patterns are case-insensitive.
  static (String, DateTime?) _extractDate(
    String text,
    DateTime reference,
    String dateFormat,
  ) {
    // "en 3 días" / "in 2 days"
    final relative = RegExp(
      r'(?:^|\s)(?:en|in)\s+(\d{1,3})\s*(?:dias?|días?|days?)(?=\s|$)',
      caseSensitive: false,
      unicode: true,
    );
    final relativeMatch = relative.firstMatch(text);
    if (relativeMatch != null) {
      final days = int.tryParse(relativeMatch.group(1)!) ?? 0;
      if (days > 0 && days <= 365) {
        final date = addCalendarDays(_startOfDay(reference), days);
        return (
          text.replaceRange(relativeMatch.start, relativeMatch.end, ' '),
          date,
        );
      }
    }

    // Fixed names, longest first so "pasado mañana" wins over "mañana".
    const fixedNames = <String, int>{
      'pasado mañana': 2,
      'pasado manana': 2,
      'day after tomorrow': 2,
      'hoy': 0,
      'today': 0,
      'mañana': 1,
      'manana': 1,
      'tomorrow': 1,
    };
    for (final entry in fixedNames.entries) {
      final pattern = RegExp(
        '(?:^|\\s)${RegExp.escape(entry.key)}(?=\\s|\$)',
        caseSensitive: false,
        unicode: true,
      );
      final match = pattern.firstMatch(text);
      if (match != null) {
        final date = addCalendarDays(_startOfDay(reference), entry.value);
        return (text.replaceRange(match.start, match.end, ' '), date);
      }
    }

    // Weekday: "el viernes", "próximo lunes", "next friday".
    for (final entry in _weekdays.entries) {
      final pattern = RegExp(
        '(?:^|\\s)(?:(?:el|este|proximo|próximo|next)\\s+)?'
        '${RegExp.escape(entry.key)}(?=\\s|\$)',
        caseSensitive: false,
        unicode: true,
      );
      final match = pattern.firstMatch(text);
      if (match != null) {
        final today = _startOfDay(reference);
        var delta = (entry.value - today.weekday) % 7;
        // Naming today's weekday means the next one, not today.
        if (delta == 0) delta = 7;
        final date = addCalendarDays(today, delta);
        return (text.replaceRange(match.start, match.end, ' '), date);
      }
    }

    // ISO date: "2026-10-23". Checked before the numeric form so the year is
    // not mistaken for a day.
    final iso = RegExp(r'(?:^|\s)(\d{4})-(\d{1,2})-(\d{1,2})(?=\s|$)');
    final isoMatch = iso.firstMatch(text);
    if (isoMatch != null) {
      final date = _validDate(
        int.tryParse(isoMatch.group(1)!),
        int.tryParse(isoMatch.group(2)!),
        int.tryParse(isoMatch.group(3)!),
      );
      if (date != null) {
        return (text.replaceRange(isoMatch.start, isoMatch.end, ' '), date);
      }
    }

    // "12/03" or "12/03/2027", read in the configured date order.
    final numeric = RegExp(
      r'(?:^|\s)(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?(?=\s|$)',
    );
    final numericMatch = numeric.firstMatch(text);
    if (numericMatch != null) {
      final first = int.tryParse(numericMatch.group(1)!);
      final second = int.tryParse(numericMatch.group(2)!);
      final day = dateFormat == 'monthFirst' ? second : first;
      final month = dateFormat == 'monthFirst' ? first : second;
      var year = int.tryParse(numericMatch.group(3) ?? '') ?? reference.year;
      if (year < 100) {
        // Two-digit years follow the common pivot: 0-49 → 2000s, 50-99 → 1900s.
        year += year >= 50 ? 1900 : 2000;
      }
      var date = _validDate(year, month, day);
      if (date != null) {
        // A date that already passed means next year.
        if (numericMatch.group(3) == null &&
            date.isBefore(_startOfDay(reference))) {
          date = _validDate(year + 1, month, day);
        }
        if (date != null) {
          return (
            text.replaceRange(numericMatch.start, numericMatch.end, ' '),
            date,
          );
        }
      }
    }

    // "12 de marzo" / "12 march"
    final dayMonth = RegExp(
      r'(?:^|\s)(\d{1,2})\s*(?:de\s+)?(' +
          _months.keys.map(RegExp.escape).join('|') +
          r')(?=\s|$)',
      caseSensitive: false,
      unicode: true,
    );
    final dayMonthMatch = dayMonth.firstMatch(text);
    if (dayMonthMatch != null) {
      final day = int.tryParse(dayMonthMatch.group(1)!);
      final month = _months[dayMonthMatch.group(2)!.toLowerCase()];
      if (day != null && month != null) {
        var date = _validDate(reference.year, month, day);
        if (date != null) {
          if (date.isBefore(_startOfDay(reference))) {
            date = _validDate(reference.year + 1, month, day);
          }
          if (date != null) {
            return (
              text.replaceRange(dayMonthMatch.start, dayMonthMatch.end, ' '),
              date,
            );
          }
        }
      }
    }

    return (text, null);
  }

  static DateTime? _validDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    // DateTime rolls 31/02 over into March; reject impossible dates instead.
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static DateTime _startOfDay(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Collapses the whitespace and punctuation left behind by removed tokens.
  static String _tidyTitle(String text) {
    var result = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    // A trailing separator with nothing after it is noise.
    result = result.replaceAll(RegExp(r'[\s,;·\-–—]+$'), '').trim();
    result = result.replaceAll(RegExp(r'^[\s,;·\-–—]+'), '').trim();
    return result;
  }
}
