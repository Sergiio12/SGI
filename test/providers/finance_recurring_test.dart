// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late FinanceProvider provider;

  setUp(() async {
    provider = FinanceProvider(storage: MockStorageService());
    await provider.loadTransactions();
  });

  tearDown(() {
    provider.dispose();
  });

  test('huge recurring intervals are capped before date math', () {
    final rule = RecurringTransaction(
      id: 'huge-interval',
      amount: 1,
      type: TransactionType.expense,
      frequency: RecurrenceFrequency.monthly,
      interval: 999999999,
      startDate: DateTime(2026, 1, 1),
      nextOccurrence: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

    expect(rule.safeInterval, RecurringTransaction.maxInterval);
    expect(rule.advanceFrom(DateTime(2026, 1, 1)).year, 2109);
  });

  test(
    'materialization skips a date that already has its transaction',
    () async {
      final storage = MockStorageService();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final rule = RecurringTransaction(
        id: 'rent',
        amount: 900,
        type: TransactionType.expense,
        category: 'Vivienda',
        description: 'Rent',
        frequency: RecurrenceFrequency.monthly,
        startDate: today,
        nextOccurrence: today,
        createdAt: today,
        updatedAt: today,
      );
      await storage.saveRecurringTransactions([rule]);
      await storage.saveFinanceTransactions([
        FinanceTransaction(
          id: 'rent-today',
          amount: 900,
          type: TransactionType.expense,
          category: 'Vivienda',
          description: 'Rent',
          date: today,
          recurrenceId: rule.id,
          createdAt: today,
          updatedAt: today,
        ),
      ]);

      final loaded = FinanceProvider(storage: storage);
      await loaded.loadTransactions();
      await loaded.flush();

      expect(loaded.transactions.length, 1);
      expect(loaded.transactions.single.id, 'rent-today');
      expect(
        loaded.recurringTransactions.single.nextOccurrence.isAfter(today),
        isTrue,
      );
      loaded.dispose();
    },
  );

  test('refreshRecurring creates the next day without a reload', () async {
    final storage = MockStorageService();
    var now = DateTime(2026, 10, 1, 8);
    final today = DateTime(now.year, now.month, now.day);
    await storage.saveRecurringTransactions([
      RecurringTransaction(
        id: 'daily',
        amount: 1,
        type: TransactionType.expense,
        description: 'Daily',
        frequency: RecurrenceFrequency.daily,
        startDate: today,
        nextOccurrence: today,
        createdAt: today,
        updatedAt: today,
      ),
    ]);

    final loaded = FinanceProvider(storage: storage, clock: () => now);
    await loaded.loadTransactions();
    expect(loaded.transactions, hasLength(1));

    now = DateTime(2026, 10, 2, 8);
    await loaded.refreshRecurring();

    expect(loaded.transactions, hasLength(2));
    loaded.dispose();
  });

  test('a rule starting today with a time posts today', () async {
    final now = DateTime.now();
    final timedStart = DateTime(now.year, now.month, now.day, 14);

    final created = await provider.addRecurring(
      amount: 50,
      type: TransactionType.expense,
      description: 'Timed start',
      frequency: RecurrenceFrequency.monthly,
      startDate: timedStart,
    );

    expect(created.isSuccess, isTrue);
    final ruleId = created.valueOrNull!.id;
    expect(
      provider.transactions.where(
        (t) =>
            t.recurrenceId == ruleId &&
            t.date.year == timedStart.year &&
            t.date.month == timedStart.month &&
            t.date.day == timedStart.day,
      ),
      hasLength(1),
    );
  });

  test('extending the end date of a finished series reacts it', () async {
    final year = DateTime.now().year;
    final created = await provider.addRecurring(
      amount: 20,
      type: TransactionType.expense,
      description: 'Music',
      frequency: RecurrenceFrequency.monthly,
      startDate: DateTime(year - 1, 1, 1),
      endDate: DateTime(year - 1, 1, 31),
    );

    expect(created.isSuccess, isTrue);
    final finished = provider.recurringTransactions.single;
    expect(finished.isActive, isFalse);
    final transactionsBefore = provider.transactions.length;

    final revived = await provider.updateRecurring(
      finished.copyWith(endDate: DateTime(year + 1, 12, 31), isActive: true),
    );

    expect(revived.isSuccess, isTrue);
    expect(provider.recurringTransactions.single.isActive, isTrue);
    expect(provider.transactions.length, greaterThan(transactionsBefore));
  });

  test('materializes a long-overdue series past the old 240 cap', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final started = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 300));

    final created = await provider.addRecurring(
      amount: 1,
      type: TransactionType.expense,
      description: 'Daily',
      frequency: RecurrenceFrequency.daily,
      startDate: started,
    );

    expect(created.isSuccess, isTrue);
    expect(provider.transactions.length, 301);
    expect(provider.transactions.map((t) => t.date).toSet().length, 301);
  });

  test(
    'caps an ancient daily backfill instead of creating thousands',
    () async {
      final created = await provider.addRecurring(
        amount: 1,
        type: TransactionType.expense,
        description: 'Ancient daily',
        frequency: RecurrenceFrequency.daily,
        startDate: DateTime(2000, 1, 1),
      );

      expect(created.isSuccess, isTrue);
      expect(provider.transactions.length, lessThanOrEqualTo(1001));
      expect(
        provider.recurringTransactions.single.nextOccurrence.isAfter(
          DateTime.now().subtract(const Duration(days: 2)),
        ),
        isTrue,
      );
    },
  );

  test('the backfill cap keeps today\'s occurrence', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final created = await provider.addRecurring(
      amount: 1,
      type: TransactionType.expense,
      description: 'Daily at the cap',
      frequency: RecurrenceFrequency.daily,
      startDate: today.subtract(const Duration(days: 1000)),
    );

    expect(created.isSuccess, isTrue);
    expect(
      provider.transactions.where(
        (t) =>
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day,
      ),
      hasLength(1),
    );
  });

  test('the backfill cap keeps today\'s occurrence past 1000 days', () async {
    final now = DateTime(2026, 11, 18, 9);
    final today = DateTime(now.year, now.month, now.day);
    final storage = MockStorageService();
    final fixed = FinanceProvider(storage: storage, clock: () => now);
    addTearDown(fixed.dispose);
    await fixed.loadTransactions();

    final created = await fixed.addRecurring(
      amount: 1,
      type: TransactionType.expense,
      description: 'Daily past the cap',
      frequency: RecurrenceFrequency.daily,
      startDate: today.subtract(const Duration(days: 1001)),
    );

    expect(created.isSuccess, isTrue);
    expect(
      fixed.transactions.where(
        (t) =>
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day,
      ),
      hasLength(1),
    );
    expect(fixed.transactions, hasLength(1));
    expect(
      fixed.recurringTransactions.single.nextOccurrence.isAfter(today),
      isTrue,
    );
  });

  test('the cap does not invent a weekly occurrence on today', () async {
    final now = DateTime(2026, 11, 18, 9); // Wednesday
    final today = DateTime(now.year, now.month, now.day);
    final storage = MockStorageService();
    final fixed = FinanceProvider(storage: storage, clock: () => now);
    await fixed.loadTransactions();

    final created = await fixed.addRecurring(
      amount: 1,
      type: TransactionType.expense,
      description: 'Ancient weekly',
      frequency: RecurrenceFrequency.weekly,
      startDate: DateTime(2000, 1, 3), // Monday
    );

    expect(created.isSuccess, isTrue);
    await fixed.refreshRecurring();

    expect(
      fixed.transactions.where(
        (t) =>
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day,
      ),
      isEmpty,
    );
    final rule = fixed.recurringTransactions.single;
    expect(rule.nextOccurrence.weekday, DateTime.monday);
    expect(rule.nextOccurrence.isAfter(today), isTrue);
    fixed.dispose();
  });

  test('the cap keeps a monthly series on its anchor day', () async {
    final now = DateTime(2026, 11, 18, 9);
    final today = DateTime(now.year, now.month, now.day);
    final storage = MockStorageService();
    final fixed = FinanceProvider(storage: storage, clock: () => now);
    await fixed.loadTransactions();

    final created = await fixed.addRecurring(
      amount: 1,
      type: TransactionType.expense,
      description: 'Ancient monthly',
      frequency: RecurrenceFrequency.monthly,
      startDate: DateTime(1900, 1, 31),
    );

    expect(created.isSuccess, isTrue);
    await fixed.refreshRecurring();

    expect(
      fixed.transactions.where(
        (t) =>
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day,
      ),
      isEmpty,
    );
    final rule = fixed.recurringTransactions.single;
    // November has no 31st, so the series lands on its last day; the anchor
    // is not lost: the next month goes back to 31.
    expect(rule.nextOccurrence, DateTime(2026, 11, 30));
    expect(
      rule.advanceFrom(rule.nextOccurrence, anchor: rule.startDate),
      DateTime(2026, 12, 31),
    );
    fixed.dispose();
  });

  test('two overlapping materializations create one occurrence', () async {
    final storage = MockStorageService();
    final loaded = FinanceProvider(storage: storage);
    await loaded.loadTransactions();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);

    final adding = loaded.addRecurring(
      amount: 10,
      type: TransactionType.expense,
      description: 'Daily coffee',
      frequency: RecurrenceFrequency.daily,
      startDate: start,
    );
    final refreshing = loaded.refreshRecurring();
    final created = await adding;
    await refreshing;

    final rule = created.unwrap();
    expect(
      loaded.transactions.where((t) => t.recurrenceId == rule.id).length,
      1,
    );
    loaded.dispose();
  });

  test('changing the cadence recomputes nextOccurrence immediately', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final created = await provider.addRecurring(
      amount: 5,
      type: TransactionType.expense,
      description: 'Cadence',
      frequency: RecurrenceFrequency.weekly,
      startDate: today,
    );
    expect(created.isSuccess, isTrue);

    final weekly = provider.recurringTransactions.single;
    expect(weekly.nextOccurrence, today.add(const Duration(days: 7)));

    final updated = await provider.updateRecurring(
      weekly.copyWith(frequency: RecurrenceFrequency.monthly),
    );

    expect(updated.isSuccess, isTrue);
    final monthly = provider.recurringTransactions.single;
    final next = monthly.nextOccurrence;
    expect(next.isAfter(today.add(const Duration(days: 27))), isTrue);
    expect(next.isBefore(today.add(const Duration(days: 32))), isTrue);
  });
}
