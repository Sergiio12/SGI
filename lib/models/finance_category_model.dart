// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';
import 'finance_transaction.dart';

/// Pure category entity. Flutter icon/localization helpers live in the
/// finance presentation layer so the domain stays independent of Flutter.
class FinanceCategoryModel extends BrainItem {
  final String name;
  final TransactionType type;
  final int colorValue;
  final String icon;

  FinanceCategoryModel({
    required super.id,
    required this.name,
    required this.type,
    this.colorValue = 0xFF9D4EDD,
    this.icon = "category",
    super.tags = const [],
    required super.createdAt,
    required super.updatedAt,
  });

  FinanceCategoryModel copyWith({
    String? name,
    TransactionType? type,
    int? colorValue,
    String? icon,
  }) {
    return FinanceCategoryModel(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      colorValue: colorValue ?? this.colorValue,
      icon: icon ?? this.icon,
      tags: tags,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  static const List<String> availableIcons = [
    "attach_money",
    "laptop",
    "trending_up",
    "payments",
    "restaurant",
    "directions_car",
    "home",
    "bolt",
    "movie",
    "local_hospital",
    "school",
    "shopping_bag",
    "security",
    "handyman",
    "inventory_2",
    "sports_esports",
    "checkroom",
    "flight",
    "music_note",
    "coffee",
  ];

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "name": name,
    "type": type.name,
    "colorValue": colorValue,
    "icon": icon,
    "tags": tags,
    "createdAt": createdAt.toIso8601String(),
    "updatedAt": updatedAt.toIso8601String(),
  };

  factory FinanceCategoryModel.fromJson(Map<String, dynamic> json) =>
      FinanceCategoryModel(
        id: json["id"],
        name: json["name"],
        type: TransactionType.values.firstWhere(
          (e) => e.name == json["type"],
          orElse: () => TransactionType.expense,
        ),
        colorValue: json["colorValue"] ?? 0xFF9D4EDD,
        icon: json["icon"] ?? "category",
        tags: List<String>.from(json["tags"] ?? []),
        createdAt: DateTime.parse(json["createdAt"]),
        updatedAt: DateTime.parse(json["updatedAt"]),
      );

  static List<FinanceCategoryModel> defaults() => [
    FinanceCategoryModel(
      id: "cat_income_salary",
      name: "Salario",
      type: TransactionType.income,
      colorValue: 0xFF22C55E,
      icon: "attach_money",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_income_freelance",
      name: "Freelance",
      type: TransactionType.income,
      colorValue: 0xFF10B981,
      icon: "laptop",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_income_investment",
      name: "Inversión",
      type: TransactionType.income,
      colorValue: 0xFF06B6D4,
      icon: "trending_up",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_income_other",
      name: "Otro ingreso",
      type: TransactionType.income,
      colorValue: 0xFF3B82F6,
      icon: "payments",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_food",
      name: "Comida",
      type: TransactionType.expense,
      colorValue: 0xFFEF4444,
      icon: "restaurant",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_transport",
      name: "Transporte",
      type: TransactionType.expense,
      colorValue: 0xFFF59E0B,
      icon: "directions_car",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_housing",
      name: "Vivienda",
      type: TransactionType.expense,
      colorValue: 0xFF8B5CF6,
      icon: "home",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_utilities",
      name: "Servicios",
      type: TransactionType.expense,
      colorValue: 0xFF3B82F6,
      icon: "bolt",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_entertainment",
      name: "Entretenimiento",
      type: TransactionType.expense,
      colorValue: 0xFFEC4899,
      icon: "movie",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_health",
      name: "Salud",
      type: TransactionType.expense,
      colorValue: 0xFF14B8A6,
      icon: "local_hospital",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_education",
      name: "Educacion",
      type: TransactionType.expense,
      colorValue: 0xFF6366F1,
      icon: "school",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_shopping",
      name: "Compras",
      type: TransactionType.expense,
      colorValue: 0xFFF97316,
      icon: "shopping_bag",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_insurance",
      name: "Seguros",
      type: TransactionType.expense,
      colorValue: 0xFFA855F7,
      icon: "security",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_services",
      name: "Mantenimiento",
      type: TransactionType.expense,
      colorValue: 0xFF0EA5E9,
      icon: "handyman",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
    FinanceCategoryModel(
      id: "cat_expense_other",
      name: "Otro gasto",
      type: TransactionType.expense,
      colorValue: 0xFF6B7280,
      icon: "inventory_2",
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    ),
  ];
}
