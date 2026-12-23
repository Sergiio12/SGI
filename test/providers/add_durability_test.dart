// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/gym_provider.dart';
import 'package:second_brain/providers/media_provider.dart';
import 'package:second_brain/providers/medications_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/trips_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  test('a failed book write is not reported as created', () async {
    final storage = MockStorageService()..bookSaveError = StateError('full');
    final provider = BooksProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadItems();

    final result = await provider.addItem(title: 'Lost');

    expect(result.isSuccess, isFalse);
    expect(provider.items, isEmpty);
  });

  test('a failed media write is not reported as created', () async {
    final storage = MockStorageService()..mediaSaveError = StateError('full');
    final provider = MediaProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadItems();

    final result = await provider.addItem(
      title: 'Lost',
      mediaType: MediaType.movie,
      externalId: 1,
    );

    expect(result.isSuccess, isFalse);
    expect(provider.items, isEmpty);
  });

  test('a failed trip write is not reported as created', () async {
    final storage = MockStorageService()..tripSaveError = StateError('full');
    final provider = TripsProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadTrips();

    final result = await provider.addTrip(title: 'Lost');

    expect(result.isSuccess, isFalse);
    expect(provider.trips, isEmpty);
  });

  test('a failed gym write is not reported as created', () async {
    final storage = MockStorageService()..gymSaveError = StateError('full');
    final provider = GymProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadEntries();

    final result = await provider.addEntry(
      title: 'Lost',
      date: DateTime(2026, 10, 1),
    );

    expect(result.isSuccess, isFalse);
    expect(provider.entries, isEmpty);
  });

  test('a failed medication write is not reported as created', () async {
    final storage = MockStorageService()
      ..medicationSaveError = StateError('full');
    final provider = MedicationsProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadItems();

    final result = await provider.addIntake(
      name: 'Lost',
      takenAt: DateTime(2026, 10, 1),
    );

    expect(result.isSuccess, isFalse);
    expect(provider.items, isEmpty);
  });

  test('adds are refused before the collection was ever read', () async {
    final storage = MockStorageService();

    final notes = NotesProvider(storage: storage);
    addTearDown(notes.dispose);
    final noteResult = await notes.addNote(title: 'Lost note');
    expect(noteResult.isSuccess, isFalse);
    expect(notes.notes, isEmpty);

    final goals = GoalsProvider(storage: storage);
    addTearDown(goals.dispose);
    final goalResult = await goals.addGoal(title: 'Lost goal');
    expect(goalResult.isSuccess, isFalse);
    expect(goals.goals, isEmpty);

    final finance = FinanceProvider(storage: storage);
    addTearDown(finance.dispose);
    final transactionResult = await finance.addTransaction(
      amount: 1,
      type: TransactionType.expense,
      date: DateTime(2026, 10, 1),
    );
    expect(transactionResult.isSuccess, isFalse);
    expect(finance.transactions, isEmpty);

    final diary = DiaryProvider(storage: storage);
    addTearDown(diary.dispose);
    final diaryResult = await diary.addEntry(
      title: 'Lost diary',
      date: DateTime(2026, 10, 1),
    );
    expect(diaryResult.isSuccess, isFalse);
    expect(diary.entries, isEmpty);

    final tags = TagsProvider(storage: storage);
    addTearDown(tags.dispose);
    await expectLater(
      tags.addTag(name: 'lost', colorValue: 0xFF000000),
      throwsStateError,
    );
    expect(tags.tags, isEmpty);
  });
}
