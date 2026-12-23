// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';

enum MedicationKind { medication, supplement, other }

enum MedicationMethod { oral, injection, topical, inhaled, other }

class Medication extends BrainItem {
  final String name;
  final MedicationKind kind;
  final String dose;
  final MedicationMethod method;
  final DateTime takenAt;
  final String notes;

  /// A plan is a scheduled treatment, not an intake. Both live in the same
  /// document list so a single encrypted collection survives backup/restore
  /// without a new storage type; [isPlan] keeps the two apart everywhere else.
  final bool isPlan;

  /// Local times of day in `HH:mm` format, one per planned dose.
  final List<String> scheduleTimes;

  /// ISO weekdays (1 = Monday ... 7 = Sunday). Empty means every day.
  final List<int> scheduleWeekdays;

  final bool planActive;

  /// Links an intake to the plan and time that produced it, so checking a
  /// scheduled dose twice does not duplicate the entry.
  final String? planId;
  final String? scheduledTime;

  Medication({
    required super.id,
    required this.name,
    this.kind = MedicationKind.medication,
    this.dose = '',
    this.method = MedicationMethod.oral,
    required this.takenAt,
    this.notes = '',
    this.isPlan = false,
    this.scheduleTimes = const [],
    this.scheduleWeekdays = const [],
    this.planActive = true,
    this.planId,
    this.scheduledTime,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  Medication copyWith({
    String? name,
    MedicationKind? kind,
    String? dose,
    MedicationMethod? method,
    DateTime? takenAt,
    String? notes,
    bool? isPlan,
    List<String>? scheduleTimes,
    List<int>? scheduleWeekdays,
    bool? planActive,
    String? planId,
    String? scheduledTime,
    bool? isFavorite,
    bool? isDeleted,
    List<String>? tags,
  }) {
    return Medication(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      dose: dose ?? this.dose,
      method: method ?? this.method,
      takenAt: takenAt ?? this.takenAt,
      notes: notes ?? this.notes,
      isPlan: isPlan ?? this.isPlan,
      scheduleTimes: scheduleTimes ?? this.scheduleTimes,
      scheduleWeekdays: scheduleWeekdays ?? this.scheduleWeekdays,
      planActive: planActive ?? this.planActive,
      planId: planId ?? this.planId,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  /// True when this plan has a dose on [day].
  bool occursOn(DateTime day) {
    if (!isPlan || !planActive || scheduleTimes.isEmpty) return false;
    return scheduleWeekdays.isEmpty || scheduleWeekdays.contains(day.weekday);
  }

  DateTime? doseAt(DateTime day, String time) {
    final parts = time.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'dose': dose,
    'method': method.name,
    'takenAt': takenAt.toIso8601String(),
    'notes': notes,
    'isPlan': isPlan,
    'scheduleTimes': scheduleTimes,
    'scheduleWeekdays': scheduleWeekdays,
    'planActive': planActive,
    'planId': planId,
    'scheduledTime': scheduledTime,
    'tags': tags,
    'isFavorite': isFavorite,
    'isDeleted': isDeleted,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Medication.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['createdAt']);
    return Medication(
      id: json['id'],
      name: json['name'] ?? '',
      kind: _kindFromJson(json['kind']),
      dose: json['dose'] ?? '',
      method: _methodFromJson(json['method']),
      takenAt: json['takenAt'] != null
          ? DateTime.parse(json['takenAt'])
          : createdAt,
      notes: json['notes'] ?? '',
      isPlan: json['isPlan'] ?? false,
      scheduleTimes:
          (json['scheduleTimes'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      scheduleWeekdays:
          (json['scheduleWeekdays'] as List?)
              ?.whereType<num>()
              .map((day) => day.toInt())
              .where((day) => day >= 1 && day <= 7)
              .toList(growable: false) ??
          const [],
      planActive: json['planActive'] ?? true,
      planId: json['planId'] as String?,
      scheduledTime: json['scheduledTime'] as String?,
      tags: List<String>.from(json['tags'] ?? []),
      isFavorite: json['isFavorite'] ?? false,
      isDeleted: json['isDeleted'] ?? false,
      createdAt: createdAt,
      updatedAt: DateTime.parse(json['updatedAt']),
    );
  }
}

MedicationKind _kindFromJson(Object? value) {
  if (value is String) {
    for (final kind in MedicationKind.values) {
      if (kind.name == value) return kind;
    }
  }
  return MedicationKind.medication;
}

MedicationMethod _methodFromJson(Object? value) {
  if (value is String) {
    for (final method in MedicationMethod.values) {
      if (method.name == value) return method;
    }
  }
  return MedicationMethod.oral;
}
