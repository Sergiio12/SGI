// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/gym_entry.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/utils/json_numbers.dart';

void main() {
  group('jsonDouble', () {
    test('accepts finite numbers and numeric strings', () {
      expect(jsonDouble(2), 2.0);
      expect(jsonDouble(1.5), 1.5);
      expect(jsonDouble('3.25'), 3.25);
      expect(jsonDouble(null), isNull);
      expect(jsonDouble('not a number'), isNull);
    });

    test('rejects NaN and Infinity from numbers and strings', () {
      expect(jsonDouble(double.nan), isNull);
      expect(jsonDouble(double.infinity), isNull);
      expect(jsonDouble('Infinity'), isNull);
      expect(jsonDouble('-Infinity'), isNull);
      expect(jsonDouble('NaN'), isNull);
      expect(jsonDouble('1e400'), isNull);
    });
  });

  test('models drop non-finite stored values like malformed text', () {
    final now = DateTime(2026, 12, 17);
    final task = Task.fromJson({
      'id': 't',
      'title': 'Task',
      'estimatedHours': 'Infinity',
      'actualHours': 'NaN',
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });
    expect(task.estimatedHours, 1);
    expect(task.actualHours, isNull);

    final event = Event.fromJson({
      'id': 'e',
      'title': 'Event',
      'startDate': now.toIso8601String(),
      'latitude': 'Infinity',
      'longitude': '1e400',
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });
    expect(event.latitude, isNull);
    expect(event.longitude, isNull);

    final goal = Goal.fromJson({
      'id': 'g',
      'title': 'Goal',
      'targetValue': '1e400',
      'currentValue': 'Infinity',
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });
    expect(goal.targetValue, 100);
    expect(goal.currentValue, 0);
  });

  test('remaining models accept numeric strings from older exports', () {
    final now = DateTime(2026, 12, 17);
    final stamp = now.toIso8601String();

    final asset = FinanceAsset.fromJson({
      'id': 'asset',
      'name': 'Bank',
      'kind': 'bank',
      'amount': '1234.56',
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(asset.amount, 1234.56);

    final transaction = FinanceTransaction.fromJson({
      'id': 'tx',
      'amount': '10.5',
      'type': 'expense',
      'date': stamp,
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(transaction.amount, 10.5);

    final recurring = RecurringTransaction.fromJson({
      'id': 'rule',
      'amount': '99.99',
      'type': 'expense',
      'frequency': 'monthly',
      'interval': '2',
      'startDate': stamp,
      'nextOccurrence': stamp,
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(recurring.amount, 99.99);
    expect(recurring.interval, 2);

    final budget = MonthlyBudget.fromJson({
      'id': 'budget',
      'year': 2026,
      'month': 12,
      'plannedIncome': '1000',
      'plannedExpenses': '500',
      'categoryLimits': {'Comida': '300'},
      'categoryLimitsById': {'cat_expense_food': '250'},
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(budget.plannedIncome, 1000);
    expect(budget.plannedExpenses, 500);
    expect(budget.categoryLimits['Comida'], 300);
    expect(budget.categoryLimitsById['cat_expense_food'], 250);

    final exercise = GymExercise.fromJson({
      'name': 'Squat',
      'sets': '4',
      'reps': '8',
      'weightKg': '60.5',
    });
    expect(exercise.sets, 4);
    expect(exercise.reps, 8);
    expect(exercise.weightKg, 60.5);

    final parking = ParkingRecord.fromJson({
      'id': 'parking',
      'latitude': '40.4',
      'longitude': '-3.7',
      'parkedAt': stamp,
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(parking.latitude, 40.4);
    expect(parking.longitude, -3.7);

    final trip = Trip.fromJson({
      'id': 'trip',
      'title': 'Trip',
      'latitude': '41.5',
      'longitude': '2.1',
      'createdAt': stamp,
      'updatedAt': stamp,
    });
    expect(trip.latitude, 41.5);
    expect(trip.longitude, 2.1);
  });
}
