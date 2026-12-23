// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/calendar_day.dart';
import '../utils/json_numbers.dart';
import 'brain_item.dart';
import 'finance_transaction.dart';
import 'recurrence_rule.dart' show RecurrenceFrequency, RecurrenceRule;

export 'recurrence_rule.dart' show RecurrenceFrequency;

class RecurringTransaction extends BrainItem {
  static const int maxInterval = RecurrenceRule.maxInterval;

  final double amount;
  final TransactionType type;

  /// Presentation/compatibility snapshot of the category name.
  final String category;

  /// Stable category reference. Null only for legacy or unresolved data.
  final String? categoryId;
  final String description;
  final String notes;
  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime nextOccurrence;
  final bool isActive;

  RecurringTransaction({
    required super.id,
    required this.amount,
    required this.type,
    this.category = 'Otro gasto',
    this.categoryId,
    this.description = '',
    this.notes = '',
    this.frequency = RecurrenceFrequency.monthly,
    this.interval = 1,
    required this.startDate,
    this.endDate,
    required this.nextOccurrence,
    this.isActive = true,
    required super.createdAt,
    required super.updatedAt,
  });

  int get safeInterval {
    if (interval < 1) return 1;
    return interval > maxInterval ? maxInterval : interval;
  }

  /// Next occurrence after [from]. [anchor] is the date the series started:
  /// the day of the month comes from it, so a series that starts on the 31st
  /// does not slide to the 28th after a short month.
  DateTime advanceFrom(DateTime from, {DateTime? anchor}) {
    switch (frequency) {
      case RecurrenceFrequency.daily:
        return addCalendarDays(from, safeInterval);
      case RecurrenceFrequency.weekly:
        return addCalendarDays(from, 7 * safeInterval);
      case RecurrenceFrequency.monthly:
        return _addMonths(from, safeInterval, anchorDay: anchor?.day);
      case RecurrenceFrequency.yearly:
        return _addMonths(from, 12 * safeInterval, anchorDay: anchor?.day);
    }
  }

  static DateTime _addMonths(DateTime from, int months, {int? anchorDay}) {
    final totalMonths = from.year * 12 + (from.month - 1) + months;
    final year = totalMonths ~/ 12;
    final month = totalMonths % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final wantedDay = anchorDay ?? from.day;
    final day = wantedDay > lastDay ? lastDay : wantedDay;
    return DateTime(year, month, day, from.hour, from.minute);
  }

  RecurringTransaction copyWith({
    double? amount,
    TransactionType? type,
    String? category,
    String? categoryId,
    bool clearCategoryId = false,
    String? description,
    String? notes,
    RecurrenceFrequency? frequency,
    int? interval,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    DateTime? nextOccurrence,
    bool? isActive,
  }) {
    return RecurringTransaction(
      id: id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      description: description ?? this.description,
      notes: notes ?? this.notes,
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      nextOccurrence: nextOccurrence ?? this.nextOccurrence,
      isActive: isActive ?? this.isActive,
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
    'notes': notes,
    'frequency': frequency.name,
    'interval': interval,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'nextOccurrence': nextOccurrence.toIso8601String(),
    'isActive': isActive,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory RecurringTransaction.fromJson(Map<String, dynamic> json) {
    final amount = jsonDouble(json['amount']);
    if (amount == null) {
      throw const FormatException('Invalid recurring transaction amount.');
    }
    return RecurringTransaction(
      id: json['id'],
      amount: amount,
      type: TransactionType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => TransactionType.expense,
      ),
      category: json['category'] ?? 'Otro gasto',
      categoryId:
          json['categoryId'] is String &&
              (json['categoryId'] as String).isNotEmpty
          ? json['categoryId'] as String
          : null,
      description: json['description'] ?? '',
      notes: json['notes'] ?? '',
      frequency: RecurrenceFrequency.values.firstWhere(
        (e) => e.name == json['frequency'],
        orElse: () => RecurrenceFrequency.monthly,
      ),
      interval: RecurrenceRule.safeInterval(
        jsonDouble(json['interval'])?.toInt() ?? 1,
      ),
      startDate: DateTime.parse(json['startDate']),
      endDate: json['endDate'] != null ? DateTime.parse(json['endDate']) : null,
      nextOccurrence: DateTime.parse(json['nextOccurrence']),
      isActive: json['isActive'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
    );
  }
}
