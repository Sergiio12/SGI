// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

class MonthlyBudget extends BrainItem {
  final int year;
  final int month;
  final double plannedIncome;
  final double plannedExpenses;

  /// Legacy/snapshot view of limits keyed by category name. Kept so older
  /// documents and exports remain readable; relations use [categoryLimitsById].
  final Map<String, double> categoryLimits;

  /// Spending limits keyed by stable category id. A category missing from the
  /// map has no limit; a limit is never zero because clearing removes it.
  final Map<String, double> categoryLimitsById;

  MonthlyBudget({
    required super.id,
    required this.year,
    required this.month,
    this.plannedIncome = 0,
    this.plannedExpenses = 0,
    this.categoryLimits = const {},
    this.categoryLimitsById = const {},
    super.tags = const [],
    required super.createdAt,
    required super.updatedAt,
  });

  MonthlyBudget copyWith({
    int? year,
    int? month,
    double? plannedIncome,
    double? plannedExpenses,
    Map<String, double>? categoryLimits,
    Map<String, double>? categoryLimitsById,
  }) {
    return MonthlyBudget(
      id: id,
      year: year ?? this.year,
      month: month ?? this.month,
      plannedIncome: plannedIncome ?? this.plannedIncome,
      plannedExpenses: plannedExpenses ?? this.plannedExpenses,
      categoryLimits: categoryLimits ?? this.categoryLimits,
      categoryLimitsById: categoryLimitsById ?? this.categoryLimitsById,
      tags: tags,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': 2,
    'id': id,
    'year': year,
    'month': month,
    'plannedIncome': plannedIncome,
    'plannedExpenses': plannedExpenses,
    'categoryLimits': categoryLimits,
    'categoryLimitsById': categoryLimitsById,
    'tags': tags,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory MonthlyBudget.fromJson(Map<String, dynamic> json) => MonthlyBudget(
    id: json['id'],
    year: json['year'],
    month: json['month'],
    plannedIncome: jsonDouble(json['plannedIncome']) ?? 0,
    plannedExpenses: jsonDouble(json['plannedExpenses']) ?? 0,
    categoryLimits: _readCategoryLimits(json['categoryLimits']),
    categoryLimitsById: _readCategoryLimits(json['categoryLimitsById']),
    tags: List<String>.from(json['tags'] ?? []),
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: DateTime.parse(json['updatedAt']),
  );

  /// One corrupt key must not throw the whole budget away: skip non-numeric
  /// and non-positive values instead.
  static Map<String, double> _readCategoryLimits(Object? raw) {
    if (raw is! Map) return const {};
    final limits = <String, double>{};
    raw.forEach((key, value) {
      final number = jsonDouble(value);
      if (number != null && number > 0) {
        limits[key.toString()] = number;
      }
    });
    return Map.unmodifiable(limits);
  }
}
