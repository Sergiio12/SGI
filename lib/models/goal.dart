// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum GoalHorizon { monthly, quarterly, yearly }

class Goal extends BrainItem {
  final String title;
  final String description;
  final GoalHorizon horizon;
  final List<String> projectIds;
  final String metricLabel;
  final double targetValue;
  final double currentValue;
  final int colorValue;

  Goal({
    required super.id,
    required this.title,
    this.description = '',
    this.horizon = GoalHorizon.quarterly,
    this.projectIds = const [],
    this.metricLabel = 'Progreso',
    this.targetValue = 100,
    this.currentValue = 0,
    this.colorValue = 0xFF8B5CF6,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  double get progress {
    if (targetValue <= 0) return 0;
    return (currentValue / targetValue).clamp(0, 1).toDouble();
  }

  Goal copyWith({
    String? title,
    String? description,
    GoalHorizon? horizon,
    List<String>? projectIds,
    String? metricLabel,
    double? targetValue,
    double? currentValue,
    int? colorValue,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
  }) {
    return Goal(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      horizon: horizon ?? this.horizon,
      projectIds: projectIds ?? this.projectIds,
      metricLabel: metricLabel ?? this.metricLabel,
      targetValue: targetValue ?? this.targetValue,
      currentValue: currentValue ?? this.currentValue,
      colorValue: colorValue ?? this.colorValue,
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
    'horizon': horizon.name,
    'projectIds': projectIds,
    'metricLabel': metricLabel,
    'targetValue': targetValue,
    'currentValue': currentValue,
    'colorValue': colorValue,
    'tags': tags,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isFavorite': isFavorite,
    'isDeleted': isDeleted,
  };

  factory Goal.fromJson(Map<String, dynamic> json) => Goal(
    id: json['id'],
    title: json['title'],
    description: json['description'] ?? '',
    horizon: _horizonFromJson(json['horizon']),
    projectIds: List<String>.from(json['projectIds'] ?? []),
    metricLabel: json['metricLabel'] ?? 'Progreso',
    targetValue: jsonDouble(json['targetValue']) ?? 100,
    currentValue: jsonDouble(json['currentValue']) ?? 0,
    colorValue: json['colorValue'] ?? 0xFF8B5CF6,
    tags: List<String>.from(json['tags'] ?? []),
    isFavorite: json['isFavorite'] ?? false,
    isDeleted: json['isDeleted'] ?? false,
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: DateTime.parse(json['updatedAt']),
  );
}

GoalHorizon _horizonFromJson(Object? value) {
  if (value is String) {
    for (final horizon in GoalHorizon.values) {
      if (horizon.name == value) return horizon;
    }
  }

  if (value is int && value >= 0 && value < GoalHorizon.values.length) {
    return GoalHorizon.values[value];
  }

  return GoalHorizon.quarterly;
}
