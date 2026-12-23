// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'event.dart';

enum NotificationTiming { atTime, minutesBefore, hoursBefore, daysBefore, custom }

enum NotificationSound { default_, silent, vibration, ringtone }

class EventTypeConfig {
  final String id;
  final String name;
  final String icon;
  final bool useIcon;
  final int iconCodePoint;
  final int colorValue;
  final bool isBuiltIn;
  final EventType? builtInType;
  final String description;

  // Notification defaults for this event type
  final bool notificationsEnabled;
  final int defaultReminderMinutes;
  final NotificationTiming defaultTiming;
  final NotificationSound notificationSound;
  final bool respectQuietHours;
  final List<int> additionalReminders; // minutes before
  final bool remindOnDay;
  final int remindOnDayHour;

  const EventTypeConfig({
    required this.id,
    required this.name,
    this.icon = '📌',
    this.useIcon = false,
    this.iconCodePoint = 0,
    this.colorValue = 0xFF000000,
    this.isBuiltIn = false,
    this.builtInType,
    this.description = '',
    this.notificationsEnabled = true,
    this.defaultReminderMinutes = 30,
    this.defaultTiming = NotificationTiming.minutesBefore,
    this.notificationSound = NotificationSound.default_,
    this.respectQuietHours = true,
    this.additionalReminders = const [],
    this.remindOnDay = false,
    this.remindOnDayHour = 9,
  });

  Color get color => Color(colorValue);

  /// Material icons offered by the event-type editor.
  ///
  /// This is a constant list on purpose: constructing `IconData` from a stored
  /// code point at runtime is a non-constant `IconData`, which makes Flutter
  /// refuse to build release artifacts with icon tree shaking. Keeping the
  /// catalogue here also means a stored code point from an old version can
  /// only resolve to a known glyph instead of an arbitrary font glyph.
  static const List<IconData> iconChoices = [
    Icons.cake_rounded,
    Icons.calendar_month_rounded,
    Icons.groups_rounded,
    Icons.notifications_rounded,
    Icons.person_rounded,
    Icons.celebration_rounded,
    Icons.flight_rounded,
    Icons.favorite_rounded,
    Icons.people_rounded,
    Icons.more_horiz_rounded,
    Icons.card_giftcard_rounded,
    Icons.school_rounded,
    Icons.work_rounded,
    Icons.home_rounded,
    Icons.music_note_rounded,
    Icons.photo_camera_rounded,
    Icons.sports_esports_rounded,
    Icons.sports_soccer_rounded,
    Icons.restaurant_rounded,
    Icons.coffee_rounded,
    Icons.movie_rounded,
    Icons.menu_book_rounded,
    Icons.computer_rounded,
    Icons.fitness_center_rounded,
    Icons.self_improvement_rounded,
    Icons.palette_rounded,
    Icons.public_rounded,
    Icons.directions_car_rounded,
    Icons.beach_access_rounded,
    Icons.terrain_rounded,
  ];

  /// Code points seeded by older builds. They belonged to an earlier Material
  /// font version; mapping them to the current constants keeps old event types
  /// showing their intended icon after an update.
  static const Map<int, IconData> _legacyIcons = {
    59497: Icons.cake_rounded,
    60364: Icons.calendar_month_rounded,
    59388: Icons.groups_rounded,
    59380: Icons.notifications_rounded,
    59389: Icons.person_rounded,
    59370: Icons.celebration_rounded,
    58681: Icons.flight_rounded,
    59510: Icons.favorite_rounded,
    59387: Icons.people_rounded,
    59382: Icons.more_horiz_rounded,
  };

  static IconData iconForCodePoint(int codePoint) {
    final legacy = _legacyIcons[codePoint];
    if (legacy != null) return legacy;
    for (final icon in iconChoices) {
      if (icon.codePoint == codePoint) return icon;
    }
    return Icons.event_rounded;
  }

  IconData get resolvedIcon => iconForCodePoint(iconCodePoint);

  /// Spanish name seeded for [type] on first run.
  ///
  /// `eventTypeDisplayName` compares a stored config against this to tell
  /// "never touched" from "the user renamed it", so both must read the same
  /// source: they used to be two hand-kept copies of the same ten strings.
  static String seededName(EventType type) =>
      _builtInDefaults[type]!['name'] as String;

  /// Spanish description seeded for [type] on first run; see [seededName].
  static String seededDescription(EventType type) =>
      _builtInDefaults[type]!['description'] as String;

  static EventTypeConfig fromBuiltIn(EventType type) {
    final defaults = _builtInDefaults[type]!;
    return EventTypeConfig(
      id: 'builtin_${type.name}',
      name: defaults['name'] as String,
      icon: defaults['icon'] as String,
      useIcon: defaults['useIcon'] as bool,
      iconCodePoint: defaults['iconCodePoint'] as int,
      colorValue: defaults['color'] as int,
      isBuiltIn: true,
      builtInType: type,
      description: defaults['description'] as String,
      notificationsEnabled: defaults['notificationsEnabled'] as bool,
      defaultReminderMinutes: defaults['defaultReminderMinutes'] as int,
      defaultTiming: defaults['defaultTiming'] as NotificationTiming,
      notificationSound: defaults['notificationSound'] as NotificationSound,
      respectQuietHours: defaults['respectQuietHours'] as bool,
      additionalReminders: List<int>.from(defaults['additionalReminders'] as List),
      remindOnDay: defaults['remindOnDay'] as bool,
      remindOnDayHour: defaults['remindOnDayHour'] as int,
    );
  }

  static final Map<EventType, Map<String, Object>> _builtInDefaults = {
    EventType.birthday: {
      'name': 'Cumpleaños',
      'icon': '🎂',
      'useIcon': false,
      'iconCodePoint': Icons.cake_rounded.codePoint,
      'color': 0xFFE91E63,
      'description': 'Cumpleaños de familiares y amigos',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 1440,
      'defaultTiming': NotificationTiming.daysBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [60],
      'remindOnDay': true,
      'remindOnDayHour': 9,
    },
    EventType.appointment: {
      'name': 'Cita',
      'icon': '📅',
      'useIcon': false,
      'iconCodePoint': Icons.calendar_month_rounded.codePoint,
      'color': 0xFF2196F3,
      'description': 'Citas médicas, reuniones personales',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 60,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [1440, 30],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
    EventType.meeting: {
      'name': 'Reunión',
      'icon': '🤝',
      'useIcon': false,
      'iconCodePoint': Icons.groups_rounded.codePoint,
      'color': 0xFF7C3AED,
      'description': 'Reuniones de trabajo o estudio',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 15,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': false,
      'additionalReminders': [60],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
    EventType.reminder: {
      'name': 'Recordatorio',
      'icon': '⏰',
      'useIcon': false,
      'iconCodePoint': Icons.notifications_rounded.codePoint,
      'color': 0xFFF59E0B,
      'description': 'Recordatorios personales',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 0,
      'defaultTiming': NotificationTiming.atTime,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': false,
      'additionalReminders': [],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
    EventType.personal: {
      'name': 'Personal',
      'icon': '👤',
      'useIcon': false,
      'iconCodePoint': Icons.person_rounded.codePoint,
      'color': 0xFF10B981,
      'description': 'Eventos personales',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 30,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
    EventType.holiday: {
      'name': 'Festivo',
      'icon': '🎉',
      'useIcon': false,
      'iconCodePoint': Icons.celebration_rounded.codePoint,
      'color': 0xFFEF4444,
      'description': 'Días festivos y celebraciones',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 1440,
      'defaultTiming': NotificationTiming.daysBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [],
      'remindOnDay': true,
      'remindOnDayHour': 10,
    },
    EventType.travel: {
      'name': 'Viaje',
      'icon': '✈️',
      'useIcon': false,
      'iconCodePoint': Icons.flight_rounded.codePoint,
      'color': 0xFF6366F1,
      'description': 'Viajes y desplazamientos',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 1440,
      'defaultTiming': NotificationTiming.daysBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [120, 60],
      'remindOnDay': true,
      'remindOnDayHour': 7,
    },
    EventType.health: {
      'name': 'Salud',
      'icon': '🏥',
      'useIcon': false,
      'iconCodePoint': Icons.favorite_rounded.codePoint,
      'color': 0xFFF97316,
      'description': 'Citas médicas, medicación, ejercicio',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 60,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': false,
      'additionalReminders': [1440],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
    EventType.social: {
      'name': 'Social',
      'icon': '🎊',
      'useIcon': false,
      'iconCodePoint': Icons.people_rounded.codePoint,
      'color': 0xFFEC4899,
      'description': 'Eventos sociales y reuniones',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 60,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [1440],
      'remindOnDay': true,
      'remindOnDayHour': 12,
    },
    EventType.other: {
      'name': 'Otro',
      'icon': '📌',
      'useIcon': false,
      'iconCodePoint': Icons.more_horiz_rounded.codePoint,
      'color': 0xFF6B7280,
      'description': 'Otros eventos',
      'notificationsEnabled': true,
      'defaultReminderMinutes': 30,
      'defaultTiming': NotificationTiming.minutesBefore,
      'notificationSound': NotificationSound.default_,
      'respectQuietHours': true,
      'additionalReminders': [],
      'remindOnDay': false,
      'remindOnDayHour': 9,
    },
  };

  EventTypeConfig copyWith({
    String? name,
    String? icon,
    bool? useIcon,
    int? iconCodePoint,
    int? colorValue,
    String? description,
    bool? notificationsEnabled,
    int? defaultReminderMinutes,
    NotificationTiming? defaultTiming,
    NotificationSound? notificationSound,
    bool? respectQuietHours,
    List<int>? additionalReminders,
    bool? remindOnDay,
    int? remindOnDayHour,
  }) {
    return EventTypeConfig(
      id: id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      useIcon: useIcon ?? this.useIcon,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      colorValue: colorValue ?? this.colorValue,
      isBuiltIn: isBuiltIn,
      builtInType: builtInType,
      description: description ?? this.description,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      defaultReminderMinutes: defaultReminderMinutes ?? this.defaultReminderMinutes,
      defaultTiming: defaultTiming ?? this.defaultTiming,
      notificationSound: notificationSound ?? this.notificationSound,
      respectQuietHours: respectQuietHours ?? this.respectQuietHours,
      additionalReminders: additionalReminders ?? this.additionalReminders,
      remindOnDay: remindOnDay ?? this.remindOnDay,
      remindOnDayHour: remindOnDayHour ?? this.remindOnDayHour,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'useIcon': useIcon,
        'iconCodePoint': iconCodePoint,
        'colorValue': colorValue,
        'isBuiltIn': isBuiltIn,
        if (builtInType != null) 'builtInType': builtInType!.name,
        'description': description,
        'notificationsEnabled': notificationsEnabled,
        'defaultReminderMinutes': defaultReminderMinutes,
        'defaultTiming': defaultTiming.name,
        'notificationSound': notificationSound.name,
        'respectQuietHours': respectQuietHours,
        'additionalReminders': additionalReminders,
        'remindOnDay': remindOnDay,
        'remindOnDayHour': remindOnDayHour,
      };

  factory EventTypeConfig.fromJson(Map<String, dynamic> json) {
    EventType? builtInType;
    if (json['builtInType'] != null) {
      for (final t in EventType.values) {
        if (t.name == json['builtInType']) {
          builtInType = t;
          break;
        }
      }
    }
    return EventTypeConfig(
      id: json['id'],
      name: json['name'],
      icon: json['icon'] ?? '📌',
      useIcon: json['useIcon'] ?? false,
      iconCodePoint: json['iconCodePoint'] ?? 0,
      colorValue: json['colorValue'] ?? 0xFF000000,
      isBuiltIn: json['isBuiltIn'] ?? false,
      builtInType: builtInType,
      description: json['description'] ?? '',
      notificationsEnabled: json['notificationsEnabled'] ?? true,
      defaultReminderMinutes: json['defaultReminderMinutes'] ?? 30,
      defaultTiming: _timingFromJson(json['defaultTiming']),
      notificationSound: _soundFromJson(json['notificationSound']),
      respectQuietHours: json['respectQuietHours'] ?? true,
      additionalReminders: List<int>.from(json['additionalReminders'] ?? []),
      remindOnDay: json['remindOnDay'] ?? false,
      remindOnDayHour: json['remindOnDayHour'] ?? 9,
    );
  }
}

NotificationTiming _timingFromJson(Object? value) {
  if (value is String) {
    for (final t in NotificationTiming.values) {
      if (t.name == value) return t;
    }
  }
  return NotificationTiming.minutesBefore;
}

NotificationSound _soundFromJson(Object? value) {
  if (value is String) {
    for (final s in NotificationSound.values) {
      if (s.name == value) return s;
    }
  }
  return NotificationSound.default_;
}
