// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/providers/goals_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late GoalsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = GoalsProvider(storage: storage);
    await provider.loadGoals();
  });

  group('GoalsProvider - CRUD', () {
    test('loadGoals loads empty list by default', () {
      expect(provider.goals, isEmpty);
      expect(provider.isLoaded, isTrue);
    });

    test('addGoal creates a goal', () async {
      final result = await provider.addGoal(title: 'Test Goal');
      expect(result.isSuccess, isTrue);
      final goal = result.unwrap();
      expect(goal.title, 'Test Goal');
      expect(provider.goals.length, 1);
    });

    test('addGoal rolls back when the collection cannot be persisted', () async {
      storage.goalSaveError = StateError('disk full');

      final result = await provider.addGoal(title: 'Lost goal');

      expect(result.isFailure, isTrue);
      expect(provider.goals, isEmpty);
    });

    test('addGoal with all fields', () async {
      final result = await provider.addGoal(
        title: 'Full Goal',
        description: 'A measurable goal',
        horizon: GoalHorizon.yearly,
        metricLabel: 'Sales',
        targetValue: 1000,
        currentValue: 250,
        colorValue: 0xFF00FF00,
        tags: ['business'],
      );
      expect(result.isSuccess, isTrue);
      final goal = result.unwrap();
      expect(goal.description, 'A measurable goal');
      expect(goal.horizon, GoalHorizon.yearly);
      expect(goal.metricLabel, 'Sales');
      expect(goal.targetValue, 1000);
      expect(goal.currentValue, 250);
      expect(goal.tags, ['business']);
    });

    test('updateGoal modifies goal', () async {
      final result = await provider.addGoal(title: 'Original');
      final goal = result.unwrap();
      final updated = goal.copyWith(title: 'Updated');
      expect(await provider.updateGoal(updated), isTrue);
      expect(provider.getGoalById(goal.id)?.title, 'Updated');
    });

    test(
      'updateGoal rolls back when the collection cannot be persisted',
      () async {
        final goal = (await provider.addGoal(title: 'Original')).unwrap();
        await provider.flush();
        storage.goalSaveError = StateError('disk full');

        expect(
          await provider.updateGoal(goal.copyWith(title: 'Lost')),
          isFalse,
        );
        expect(provider.getGoalById(goal.id)?.title, 'Original');
      },
    );

    test('getGoalById returns null for missing id', () {
      expect(provider.getGoalById('missing'), isNull);
    });
  });

  group('GoalsProvider - Horizon filters', () {
    test('goals are filtered by horizon', () async {
      await provider.addGoal(title: 'Monthly', horizon: GoalHorizon.monthly);
      await provider.addGoal(
        title: 'Quarterly',
        horizon: GoalHorizon.quarterly,
      );
      await provider.addGoal(title: 'Yearly', horizon: GoalHorizon.yearly);

      expect(provider.monthlyGoals.length, 1);
      expect(provider.quarterlyGoals.length, 1);
      expect(provider.yearlyGoals.length, 1);
    });
  });

  group('GoalsProvider - Trash Lifecycle', () {
    test('deleteGoal moves to trash', () async {
      final result = await provider.addGoal(title: 'Delete me');
      final goal = result.unwrap();
      await provider.deleteGoal(goal.id);
      expect(provider.goals, isEmpty);
    });

    test('restoreGoal retrieves from trash', () async {
      final result = await provider.addGoal(title: 'Restore me');
      final goal = result.unwrap();
      expect(await provider.deleteGoal(goal.id), isTrue);
      expect(await provider.restoreGoal(goal.id), isTrue);
      expect(await provider.restoreGoal(goal.id), isFalse);
      expect(provider.goals.length, 1);
    });

    test('permanentDeleteGoal removes from trash', () async {
      final result = await provider.addGoal(title: 'Forever');
      final goal = result.unwrap();
      await provider.deleteGoal(goal.id);
      expect(await provider.permanentDeleteGoal(goal.id), isTrue);
    });
  });

  group('GoalsProvider - localized messages', () {
    late String? previousLocale;

    setUp(() {
      previousLocale = Intl.defaultLocale;
    });

    tearDown(() {
      Intl.defaultLocale = previousLocale;
    });

    test('labels the metric of a new goal in the active language', () async {
      Intl.defaultLocale = 'es';
      final spanish = await provider.addGoal(title: 'Sin métrica');
      expect(spanish.unwrap().metricLabel, 'Progreso');

      Intl.defaultLocale = 'en';
      final english = await provider.addGoal(title: 'No metric');
      expect(english.unwrap().metricLabel, 'Progress');
    });

    test('keeps an explicit metric label', () async {
      Intl.defaultLocale = 'en';
      final result = await provider.addGoal(title: 'Sales', metricLabel: 'Ventas');
      expect(result.unwrap().metricLabel, 'Ventas');
    });

    test('marks a duplicate with a localized suffix', () async {
      Intl.defaultLocale = 'es';
      final original = (await provider.addGoal(title: 'Objetivo')).unwrap();
      final spanish = (await provider.duplicateGoal(original.id)).unwrap();
      expect(spanish.title, 'Objetivo (copia)');

      Intl.defaultLocale = 'en';
      final english = (await provider.duplicateGoal(original.id)).unwrap();
      expect(english.title, 'Objetivo (copy)');
    });

    test('reports a missing goal in the active language', () async {
      Intl.defaultLocale = 'en';
      final result = await provider.duplicateGoal('missing-id');
      expect(result.isFailure, isTrue);
      expect(result.errorOrNull?.message, 'Goal not found');

      Intl.defaultLocale = 'es';
      final spanish = await provider.duplicateGoal('missing-id');
      expect(spanish.errorOrNull?.message, 'Objetivo no encontrado');
    });
  });
}
