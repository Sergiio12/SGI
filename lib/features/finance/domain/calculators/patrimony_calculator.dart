// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_asset.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/patrimony_snapshot.dart';
import '../value_objects/money.dart';

class PatrimonyCalculator {
  const PatrimonyCalculator._();

  static double declaredTotal(Iterable<FinanceAsset> assets) =>
      Money.roundToCents(
        assets.fold<int>(
              0,
              (sum, asset) => sum + Money.centsFrom(asset.amount),
            ) /
            100,
      );

  static int flowCents(FinanceTransaction transaction) =>
      transaction.type == TransactionType.income
      ? Money.centsFrom(transaction.amount)
      : -Money.centsFrom(transaction.amount);

  /// Net flow strictly after [after] through [until], both compared as dates.
  static double netFlowBetween(
    Iterable<FinanceTransaction> transactions,
    DateTime after,
    DateTime until,
  ) {
    var cents = 0;
    for (final transaction in transactions) {
      if (!transaction.date.isAfter(after) || transaction.date.isAfter(until)) {
        continue;
      }
      cents += flowCents(transaction);
    }
    return Money.roundToCents(cents / 100);
  }

  static double netFlowUpTo(
    Iterable<FinanceTransaction> transactions,
    DateTime end,
  ) {
    var cents = 0;
    for (final transaction in transactions) {
      if (transaction.date.isAfter(end)) continue;
      cents += flowCents(transaction);
    }
    return Money.roundToCents(cents / 100);
  }

  static double currentTotal({
    required Iterable<FinanceAsset> assets,
    required Iterable<FinanceTransaction> transactions,
    required PatrimonySnapshot? snapshot,
    required DateTime now,
  }) {
    final declared = declaredTotal(assets);
    final valuedAt = snapshot?.valuedAt ?? now;
    return Money.roundToCents(
      declared + netFlowBetween(transactions, valuedAt, now),
    );
  }

  /// Twelve monthly estimated points ending at [now]. Months before the
  /// valuation subtract the flows already reflected in the declared balances.
  static List<({DateTime month, double total})> history({
    required Iterable<FinanceAsset> assets,
    required Iterable<FinanceTransaction> transactions,
    required PatrimonySnapshot? snapshot,
    required DateTime now,
    int months = 12,
  }) {
    final declared = declaredTotal(assets);
    final valuedAt = snapshot?.valuedAt ?? now;
    final valuationFlow = Money.centsFrom(netFlowUpTo(transactions, valuedAt));
    final declaredCents = Money.centsFrom(declared);
    final ends = List<DateTime>.filled(months, now, growable: false);
    for (var index = 0; index < months; index++) {
      ends[index] = index == 0
          ? now
          : DateTime(now.year, now.month - index + 1, 0, 23, 59, 59, 999);
    }
    final flows = List<int>.filled(months, 0, growable: false);
    for (final transaction in transactions) {
      if (transaction.date.isAfter(ends.first)) continue;
      final delta = flowCents(transaction);
      for (var i = 0; i < months; i++) {
        if (transaction.date.isAfter(ends[i])) break;
        flows[i] += delta;
      }
    }
    final points = <({DateTime month, double total})>[];
    for (var i = months - 1; i >= 0; i--) {
      final end = ends[i];
      final cents = declaredCents + flows[i] - valuationFlow;
      points.add((
        month: DateTime(end.year, end.month),
        total: Money.roundToCents(cents / 100),
      ));
    }
    return points;
  }
}
