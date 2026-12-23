// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_transaction.dart';

class TransactionQuery {
  final String searchQuery;
  final TransactionType? typeFilter;
  final Set<String> categoryFilters;
  final Set<String> categoryIdFilters;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool favoritesOnly;

  const TransactionQuery({
    this.searchQuery = '',
    this.typeFilter,
    this.categoryFilters = const {},
    this.categoryIdFilters = const {},
    this.startDate,
    this.endDate,
    this.favoritesOnly = false,
  });

  bool get hasValidDateRange {
    if (startDate == null || endDate == null) return true;
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    final end = DateTime(endDate!.year, endDate!.month, endDate!.day);
    return !start.isAfter(end);
  }

  List<FinanceTransaction> apply(List<FinanceTransaction> source) {
    if (!hasValidDateRange) return const [];
    var filtered = source.toList();
    if (favoritesOnly) {
      filtered = filtered.where((t) => t.isFavorite).toList();
    }
    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      filtered = filtered.where((t) => _matchesSearch(t, q)).toList();
    }
    if (typeFilter != null) {
      filtered = filtered.where((t) => t.type == typeFilter).toList();
    }
    if (categoryIdFilters.isNotEmpty) {
      filtered = filtered
          .where(
            (t) =>
                (t.categoryId != null &&
                    categoryIdFilters.contains(t.categoryId)) ||
                (t.categoryId == null && categoryFilters.contains(t.category)),
          )
          .toList();
    } else if (categoryFilters.isNotEmpty) {
      filtered = filtered
          .where((t) => categoryFilters.contains(t.category))
          .toList();
    }
    if (startDate != null) {
      final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
      filtered = filtered.where((t) => !t.date.isBefore(start)).toList();
    }
    if (endDate != null) {
      final end = DateTime(
        endDate!.year,
        endDate!.month,
        endDate!.day,
        23,
        59,
        59,
      );
      filtered = filtered.where((t) => !t.date.isAfter(end)).toList();
    }
    filtered.sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  static bool _matchesSearch(FinanceTransaction transaction, String query) {
    final fields = [
      transaction.description.toLowerCase(),
      transaction.category.toLowerCase(),
      transaction.notes.toLowerCase(),
      ...transaction.tags.map((tag) => tag.toLowerCase()),
    ];
    if (fields.any((field) => field.contains(query))) return true;

    // Accept both comma and dot decimal separators regardless of app locale,
    // and ignore spaces/thousand separators in the typed query.
    final normalizedQuery = query.replaceAll(',', '.').replaceAll(' ', '');
    if (RegExp(r'^-?\d+(\.\d*)?$').hasMatch(normalizedQuery)) {
      final dot = transaction.amount.toStringAsFixed(2);
      final comma = dot.replaceAll('.', ',');
      final plain = transaction.amount
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'\.?0+$'), '');
      final plainComma = plain.replaceAll('.', ',');
      return dot.contains(normalizedQuery) ||
          comma.contains(normalizedQuery) ||
          plain.contains(normalizedQuery) ||
          plainComma.contains(normalizedQuery);
    }
    return false;
  }

  static bool isValidDateRange(DateTime? start, DateTime? end) {
    if (start == null || end == null) return true;
    final a = DateTime(start.year, start.month, start.day);
    final b = DateTime(end.year, end.month, end.day);
    return !a.isAfter(b);
  }
}
