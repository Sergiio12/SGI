// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum GymActivity { strength, cardio, mobility, other }

class GymExercise {
  final String name;
  final int sets;
  final int reps;
  final double weightKg;

  const GymExercise({
    required this.name,
    this.sets = 3,
    this.reps = 10,
    this.weightKg = 0,
  });

  double get volume => sets * reps * weightKg;

  GymExercise copyWith({String? name, int? sets, int? reps, double? weightKg}) {
    return GymExercise(
      name: name ?? this.name,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'sets': sets,
    'reps': reps,
    'weightKg': weightKg,
  };

  factory GymExercise.fromJson(Map<String, dynamic> json) => GymExercise(
    name: json['name'] ?? '',
    sets: jsonDouble(json['sets'])?.toInt() ?? 3,
    reps: jsonDouble(json['reps'])?.toInt() ?? 10,
    weightKg: jsonDouble(json['weightKg']) ?? 0,
  );
}

class GymEntry extends BrainItem {
  final String title;
  final GymActivity activity;
  final DateTime date;
  final int durationMinutes;
  final int intensity;
  final List<GymExercise> exercises;
  final String notes;

  GymEntry({
    required super.id,
    required this.title,
    this.activity = GymActivity.strength,
    required this.date,
    this.durationMinutes = 60,
    this.intensity = 3,
    this.exercises = const [],
    this.notes = '',
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  double get totalVolume =>
      exercises.fold<double>(0, (sum, exercise) => sum + exercise.volume);

  GymEntry copyWith({
    String? title,
    GymActivity? activity,
    DateTime? date,
    int? durationMinutes,
    int? intensity,
    List<GymExercise>? exercises,
    String? notes,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
  }) {
    return GymEntry(
      id: id,
      title: title ?? this.title,
      activity: activity ?? this.activity,
      date: date ?? this.date,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      intensity: intensity ?? this.intensity,
      exercises: exercises ?? this.exercises,
      notes: notes ?? this.notes,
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
    'activity': activity.name,
    'date': date.toIso8601String(),
    'durationMinutes': durationMinutes,
    'intensity': intensity,
    'exercises': [for (final exercise in exercises) exercise.toJson()],
    'notes': notes,
    'tags': tags,
    'isFavorite': isFavorite,
    'isDeleted': isDeleted,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory GymEntry.fromJson(Map<String, dynamic> json) => GymEntry(
    id: json['id'],
    title: json['title'] ?? '',
    activity: _activityFromJson(json['activity']),
    date: DateTime.parse(json['date']),
    durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
    intensity: ((json['intensity'] as num?)?.toInt() ?? 3).clamp(1, 5),
    exercises: [
      for (final item in (json['exercises'] as List? ?? const []))
        if (item is Map<String, dynamic>) GymExercise.fromJson(item),
    ],
    notes: json['notes'] ?? '',
    tags: List<String>.from(json['tags'] ?? []),
    isFavorite: json['isFavorite'] ?? false,
    isDeleted: json['isDeleted'] ?? false,
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: DateTime.parse(json['updatedAt']),
  );
}

GymActivity _activityFromJson(Object? value) {
  if (value is String) {
    for (final activity in GymActivity.values) {
      if (activity.name == value) return activity;
    }
  }
  return GymActivity.strength;
}
