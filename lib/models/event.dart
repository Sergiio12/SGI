// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';
import 'recurrence_rule.dart';
import '../utils/calendar_day.dart';
import '../utils/json_numbers.dart';

enum EventType {
  birthday,
  appointment,
  meeting,
  reminder,
  personal,
  holiday,
  travel,
  health,
  social,
  other;

  String get label {
    switch (this) {
      case EventType.birthday:
        return 'Cumpleaños';
      case EventType.appointment:
        return 'Cita';
      case EventType.meeting:
        return 'Reunión';
      case EventType.reminder:
        return 'Recordatorio';
      case EventType.personal:
        return 'Personal';
      case EventType.holiday:
        return 'Festivo';
      case EventType.travel:
        return 'Viaje';
      case EventType.health:
        return 'Salud';
      case EventType.social:
        return 'Social';
      case EventType.other:
        return 'Otro';
    }
  }

  String get icon {
    switch (this) {
      case EventType.birthday:
        return '🎂';
      case EventType.appointment:
        return '📅';
      case EventType.meeting:
        return '🤝';
      case EventType.reminder:
        return '⏰';
      case EventType.personal:
        return '👤';
      case EventType.holiday:
        return '🎉';
      case EventType.travel:
        return '✈️';
      case EventType.health:
        return '🏥';
      case EventType.social:
        return '🎊';
      case EventType.other:
        return '📌';
    }
  }
}

/// Sentinel stored in [Event.reminderMinutesBefore] to explicitly disable
/// reminders for one event, overriding the event type defaults.
const int kEventNoReminder = -1;

/// Orders events that occur on the same day: all-day first, then by time of
/// day (recurring occurrences keep the series start time), then title/id.
int compareEventsOnDay(Event a, Event b) {
  if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
  final aMinutes = a.startDate.hour * 60 + a.startDate.minute;
  final bMinutes = b.startDate.hour * 60 + b.startDate.minute;
  if (aMinutes != bMinutes) return aMinutes.compareTo(bMinutes);
  final dateOrder = a.startDate.compareTo(b.startDate);
  if (dateOrder != 0) return dateOrder;
  final titleOrder = a.title.toLowerCase().compareTo(b.title.toLowerCase());
  if (titleOrder != 0) return titleOrder;
  return a.id.compareTo(b.id);
}

class Event extends BrainItem {
  final String title;
  final String description;
  final DateTime startDate;
  final DateTime? endDate;
  final bool allDay;
  final EventType eventType;
  final String location;
  final double? latitude;
  final double? longitude;
  final String url;
  final int colorValue;
  final int? reminderMinutesBefore;
  final RecurrenceRule? recurrence;

  Event({
    required super.id,
    required this.title,
    this.description = '',
    required this.startDate,
    this.endDate,
    this.allDay = false,
    this.eventType = EventType.other,
    this.location = '',
    this.latitude,
    this.longitude,
    this.url = '',
    this.colorValue = 0xFF000000,
    this.reminderMinutesBefore,
    this.recurrence,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  DateTime get effectiveEndDate => endDate ?? startDate;

  bool get isMultiDay {
    if (allDay) {
      return calendarDaysBetween(startDate, effectiveEndDate) >= 1;
    }
    return startDate.day != effectiveEndDate.day ||
        startDate.month != effectiveEndDate.month ||
        startDate.year != effectiveEndDate.year;
  }

  bool occursOn(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    if (day.isBefore(start)) return false;

    if (recurrence != null) {
      if (_matchesOccurrence(day)) return true;
      // A multi-day occurrence covers days after the one the rule matches.
      // Walk back over the event's own duration and accept any occurrence
      // whose window still contains [day].
      final span = calendarDaysBetween(
        start,
        DateTime(
          effectiveEndDate.year,
          effectiveEndDate.month,
          effectiveEndDate.day,
        ),
      );
      for (var offset = 1; offset <= span; offset++) {
        final occurrenceStart = DateTime(day.year, day.month, day.day - offset);
        if (_matchesOccurrence(occurrenceStart)) return true;
      }
      return false;
    }

    final end = DateTime(effectiveEndDate.year, effectiveEndDate.month, effectiveEndDate.day);
    return !day.isAfter(end);
  }

  /// True when [day] is the first day of an occurrence allowed by the rule,
  /// including the finite-count limit.
  bool _matchesOccurrence(DateTime day) {
    final rule = recurrence;
    if (rule == null || !rule.matches(day, startDate)) return false;
    if (rule.count != null) {
      final idx = rule.occurrenceIndex(day, startDate);
      if (idx < 0 || idx >= rule.count!) return false;
    }
    return true;
  }

  Event copyWith({
    String? title,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    bool? allDay,
    EventType? eventType,
    String? location,
    double? latitude,
    double? longitude,
    String? url,
    int? colorValue,
    int? reminderMinutesBefore,
    RecurrenceRule? recurrence,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
    bool clearEndDate = false,
    bool clearLocation = false,
    bool clearLatLng = false,
    bool clearUrl = false,
    bool clearReminder = false,
    bool clearRecurrence = false,
  }) {
    return Event(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      allDay: allDay ?? this.allDay,
      eventType: eventType ?? this.eventType,
      location: clearLocation ? '' : (location ?? this.location),
      latitude: clearLatLng ? null : (latitude ?? this.latitude),
      longitude: clearLatLng ? null : (longitude ?? this.longitude),
      url: clearUrl ? '' : (url ?? this.url),
      colorValue: colorValue ?? this.colorValue,
      reminderMinutesBefore: clearReminder ? null : (reminderMinutesBefore ?? this.reminderMinutesBefore),
      recurrence: clearRecurrence ? null : (recurrence ?? this.recurrence),
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'startDate': startDate.toIso8601String(),
        if (endDate != null) 'endDate': endDate!.toIso8601String(),
        'allDay': allDay,
        'eventType': eventType.name,
        'location': location,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'url': url,
        'colorValue': colorValue,
        if (reminderMinutesBefore != null) 'reminderMinutesBefore': reminderMinutesBefore,
        if (recurrence != null) 'recurrence': recurrence!.toJson(),
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory Event.fromJson(Map<String, dynamic> json) => Event(
        id: json['id'],
        title: json['title'],
        description: json['description'] ?? '',
        startDate: DateTime.parse(json['startDate']),
        endDate: json['endDate'] != null ? DateTime.parse(json['endDate']) : null,
        allDay: json['allDay'] ?? false,
        eventType: _eventTypeFromJson(json['eventType']),
        location: json['location'] ?? '',
        latitude: jsonDouble(json['latitude']),
        longitude: jsonDouble(json['longitude']),
        url: json['url'] ?? '',
        colorValue: json['colorValue'] ?? 0xFF000000,
        reminderMinutesBefore: json['reminderMinutesBefore'],
        recurrence: json['recurrence'] != null
            ? RecurrenceRule.fromJson(json['recurrence'])
            : null,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

EventType _eventTypeFromJson(Object? value) {
  if (value is String) {
    for (final type in EventType.values) {
      if (type.name == value) return type;
    }
  }
  if (value is int && value >= 0 && value < EventType.values.length) {
    return EventType.values[value];
  }
  return EventType.other;
}
