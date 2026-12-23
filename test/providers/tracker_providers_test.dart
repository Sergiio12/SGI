// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/gym_entry.dart';
import 'package:second_brain/models/medication.dart';
import 'package:second_brain/providers/gym_provider.dart';
import 'package:second_brain/providers/medications_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('medication intakes persist, filter by day and delete', () async {
    final storage = MockStorageService();
    final provider = MedicationsProvider(storage: storage);
    await provider.loadItems();

    final now = DateTime.now();
    final intakeResult = await provider.addIntake(
      name: 'Ibuprofeno',
      dose: '400 mg',
      method: MedicationMethod.oral,
      takenAt: now,
    );
    await provider.addIntake(
      name: 'Vitamina D',
      kind: MedicationKind.supplement,
      method: MedicationMethod.oral,
      takenAt: now.subtract(const Duration(days: 1)),
    );
    final intake = intakeResult.unwrap();
    await provider.flush();

    final reloaded = MedicationsProvider(storage: storage);
    await reloaded.loadItems();
    expect(reloaded.items, hasLength(2));
    expect(reloaded.entriesForDay(now).single.name, 'Ibuprofeno');
    expect(reloaded.todayCount, 1);
    expect(reloaded.daysWithEntries, hasLength(2));

    await reloaded.updateIntake(intake.copyWith(notes: 'Después de comer'));
    expect(reloaded.getById(intake.id)?.notes, 'Después de comer');

    expect(await reloaded.deleteIntake(intake.id), isTrue);
    expect(reloaded.entriesForDay(now), isEmpty);

    provider.dispose();
    reloaded.dispose();
  });

  test('a medication plan creates pending doses and checks them off', () async {
    final storage = MockStorageService();
    final provider = MedicationsProvider(storage: storage);
    await provider.loadItems();
    final day = DateTime(2026, 1, 5);

    final planResult = await provider.addPlan(
      name: 'Levotiroxina',
      dose: '50 µg',
      times: ['20:00', '08:00'],
      weekdays: const [],
    );
    final plan = planResult.unwrap();
    expect(provider.plans, hasLength(1));
    expect(provider.intakes, isEmpty);

    final doses = provider.scheduledDosesForDay(day);
    expect(doses.map((dose) => dose.time), ['08:00', '20:00']);
    expect(doses.every((dose) => !dose.taken), isTrue);

    expect(await provider.markDoseTaken(plan, '08:00', day), isTrue);
    expect(provider.intakes, hasLength(1));
    expect(provider.intakes.single.planId, plan.id);
    expect(provider.scheduledDosesForDay(day).first.taken, isTrue);
    expect(await provider.markDoseTaken(plan, '08:00', day), isTrue);
    expect(provider.intakes, hasLength(1));

    await provider.clearDose(plan, '08:00', day);
    expect(provider.intakes, isEmpty);

    await provider.togglePlanActive(plan);
    expect(provider.plans.single.planActive, isFalse);
    expect(provider.scheduledDosesForDay(day), isEmpty);

    provider.dispose();
  });

  test('favorites toggle for intakes, plans and gym entries', () async {
    final storage = MockStorageService();
    final meds = MedicationsProvider(storage: storage);
    await meds.loadItems();
    final intake = (await meds.addIntake(
      name: 'Ibuprofeno',
      method: MedicationMethod.oral,
      takenAt: DateTime.now(),
    )).unwrap();
    await meds.toggleFavorite(intake.id);
    expect(meds.getById(intake.id)!.isFavorite, isTrue);
    await meds.toggleFavorite(intake.id);
    expect(meds.getById(intake.id)!.isFavorite, isFalse);

    final gym = GymProvider(storage: storage);
    await gym.loadEntries();
    final entry = (await gym.addEntry(
      title: 'Push',
      activity: GymActivity.strength,
      date: DateTime.now(),
      durationMinutes: 45,
    )).unwrap();
    await gym.toggleFavorite(entry.id);
    expect(gym.getById(entry.id)!.isFavorite, isTrue);
    await gym.toggleFavorite(entry.id);
    expect(gym.getById(entry.id)!.isFavorite, isFalse);

    meds.dispose();
    gym.dispose();
  });

  test(
    'gym entries stay sorted, count the week and aggregate volume',
    () async {
      final storage = MockStorageService();
      final provider = GymProvider(storage: storage);
      await provider.loadEntries();

      final now = DateTime.now();
      final weekStart = now.subtract(
        Duration(days: now.weekday - DateTime.monday),
      );
      await provider.addEntry(
        title: 'Push',
        activity: GymActivity.strength,
        date: weekStart.add(const Duration(days: 6)),
        durationMinutes: 50,
        intensity: 4,
        exercises: const [
          GymExercise(name: 'Press banca', sets: 3, reps: 10, weightKg: 60),
        ],
      );
      await provider.addEntry(
        title: 'Run',
        activity: GymActivity.cardio,
        date: weekStart.add(const Duration(days: 5)),
        durationMinutes: 30,
      );
      await provider.addEntry(
        title: 'Old session',
        activity: GymActivity.mobility,
        date: now.subtract(const Duration(days: 30)),
        durationMinutes: 20,
      );
      await provider.flush();

      expect(provider.entries.first.title, 'Push');
      expect(provider.entries.last.title, 'Old session');
      expect(provider.thisWeekEntries.length, 2);
      expect(provider.minutesThisWeek, 80);
      expect(provider.totalVolume, 1800);
      expect(provider.topExercisesByVolume.single.key, 'Press banca');
      expect(provider.activityCounts[GymActivity.strength], 1);
      expect(provider.mostRecentEntry?.title, 'Push');
      expect(provider.recentExercises.single.name, 'Press banca');
      expect(provider.topPersonalRecords.single.value, 60);

      provider.dispose();
    },
  );

  test(
    'gym update failure restores by id after the list is re-sorted',
    () async {
      final storage = MockStorageService();
      final provider = GymProvider(storage: storage);
      await provider.loadEntries();

      final now = DateTime.now();
      final today = (await provider.addEntry(
        title: 'Today',
        activity: GymActivity.strength,
        date: now,
      )).unwrap();
      final yesterday = (await provider.addEntry(
        title: 'Yesterday',
        activity: GymActivity.cardio,
        date: now.subtract(const Duration(days: 1)),
      )).unwrap();
      await provider.flush();

      storage.gymSaveError = StateError('disk full');
      await provider.updateEntry(
        today.copyWith(date: now.subtract(const Duration(days: 2))),
      );

      expect(provider.entries, hasLength(2));
      expect(provider.entries.map((entry) => entry.id).toSet(), {
        today.id,
        yesterday.id,
      });
      provider.dispose();
    },
  );

  test(
    'medication update failure restores by id after the list is re-sorted',
    () async {
      final storage = MockStorageService();
      final provider = MedicationsProvider(storage: storage);
      await provider.loadItems();

      final now = DateTime.now();
      final today = (await provider.addIntake(
        name: 'Today',
        method: MedicationMethod.oral,
        takenAt: now,
      )).unwrap();
      final yesterday = (await provider.addIntake(
        name: 'Yesterday',
        method: MedicationMethod.oral,
        takenAt: now.subtract(const Duration(days: 1)),
      )).unwrap();
      await provider.flush();

      storage.medicationSaveError = StateError('disk full');
      await provider.updateIntake(
        today.copyWith(takenAt: now.subtract(const Duration(days: 2))),
      );

      expect(provider.items, hasLength(2));
      expect(provider.items.map((item) => item.id).toSet(), {
        today.id,
        yesterday.id,
      });
      provider.dispose();
    },
  );
}
