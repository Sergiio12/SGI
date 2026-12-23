// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum TransactionType { income, expense }

class FinanceTransaction extends BrainItem {
  final double amount;
  final TransactionType type;

  /// Presentation/compatibility snapshot of the category name.
  final String category;

  /// Stable category reference. Null only for legacy or unresolved data.
  final String? categoryId;
  final String description;
  final DateTime date;
  final String notes;
  final String? recurrenceId;

  FinanceTransaction({
    required super.id,
    required this.amount,
    required this.type,
    this.category = 'Otro gasto',
    this.categoryId,
    this.description = '',
    required this.date,
    this.notes = '',
    this.recurrenceId,
    super.tags = const [],
    super.isFavorite = false,
    required super.createdAt,
    required super.updatedAt,
  });

  FinanceTransaction copyWith({
    double? amount,
    TransactionType? type,
    String? category,
    String? categoryId,
    bool clearCategoryId = false,
    String? description,
    DateTime? date,
    String? notes,
    String? recurrenceId,
    bool clearRecurrenceId = false,
    List<String>? tags,
    bool? isFavorite,
  }) {
    return FinanceTransaction(
      id: id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      description: description ?? this.description,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      recurrenceId: clearRecurrenceId
          ? null
          : (recurrenceId ?? this.recurrenceId),
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': 2,
    'id': id,
    'amount': amount,
    'type': type.name,
    'category': category,
    'categoryId': categoryId,
    'description': description,
    'date': date.toIso8601String(),
    'notes': notes,
    'recurrenceId': recurrenceId,
    'tags': tags,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isFavorite': isFavorite,
  };

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    String resolveCategory(Map<String, dynamic> j) {
      final cat = j['category'];
      if (cat is String && cat.isNotEmpty) {
        if (cat == 'salary') return 'Salario';
        if (cat == 'freelance') return 'Freelance';
        if (cat == 'investment') return 'Inversion';
        if (cat == 'otherIncome') return 'Otro ingreso';
        if (cat == 'food') return 'Comida';
        if (cat == 'transport') return 'Transporte';
        if (cat == 'housing') return 'Vivienda';
        if (cat == 'utilities') return 'Servicios';
        if (cat == 'entertainment') return 'Entretenimiento';
        if (cat == 'health') return 'Salud';
        if (cat == 'education') return 'Educacion';
        if (cat == 'shopping') return 'Compras';
        if (cat == 'insurance') return 'Seguros';
        if (cat == 'services') return 'Servicios';
        if (cat == 'otherExpense') return 'Otro gasto';
        if (cat.startsWith('cat_')) {
          return j['customCategory'] as String? ?? 'Otro gasto';
        }
        return cat;
      }
      final custom = j['customCategory'] as String?;
      return (custom != null && custom.isNotEmpty) ? custom : 'Otro gasto';
    }

    final amount = jsonDouble(json['amount']);
    if (amount == null) {
      throw const FormatException('Invalid transaction amount.');
    }

    return FinanceTransaction(
      id: json['id'],
      amount: amount,
      type: TransactionType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => TransactionType.expense,
      ),
      category: resolveCategory(json),
      categoryId:
          json['categoryId'] is String &&
              (json['categoryId'] as String).isNotEmpty
          ? json['categoryId'] as String
          : null,
      description: json['description'] ?? '',
      date: DateTime.parse(json['date']),
      notes: json['notes'] ?? '',
      recurrenceId: json['recurrenceId'] as String?,
      tags: List<String>.from(json['tags'] ?? []),
      isFavorite: json['isFavorite'] ?? false,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
    );
  }
}
