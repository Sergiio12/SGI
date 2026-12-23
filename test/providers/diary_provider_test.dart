// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/providers/diary_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late DiaryProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = DiaryProvider(storage: storage);
    await provider.loadEntries();
  });

  tearDown(() {
    provider.dispose();
  });

  test('addEntry reports failure and rolls back when it cannot be persisted',
      () async {
    storage.diarySaveError = StateError('disk full');

    final result = await provider.addEntry(
      title: 'Lost entry',
      date: DateTime(2026, 10, 7),
    );

    expect(result.isFailure, isTrue);
    expect(provider.entries, isEmpty);
  });

  test('updateEntry reports success only after the collection is persisted', () async {
    final created = await provider.addEntry(
      title: 'Entry',
      date: DateTime(2026, 10, 7),
    );
    final entry = created.unwrap();
    await provider.flush();

    final updated = await provider.updateEntry(entry.copyWith(title: 'Updated'));

    expect(updated, isTrue);
    final persisted = await storage.loadDiaryEntries();
    expect(persisted.single.title, 'Updated');
  });

  test('updateEntry rolls back the in-memory edit when the save fails',
      () async {
    final created = await provider.addEntry(
      title: 'Original',
      date: DateTime(2026, 10, 7),
    );
    final entry = created.unwrap();
    storage.diarySaveError = StateError('disk full');

    final saved = await provider.updateEntry(entry.copyWith(title: 'Lost'));

    expect(saved, isFalse);
    expect(provider.getEntryById(entry.id)?.title, 'Original');
  });

  test('updateEntry returns false for an entry that is no longer present', () async {
    final missing = DiaryEntry(
      id: 'missing',
      title: 'Missing',
      date: DateTime(2026, 10, 7),
      createdAt: DateTime(2026, 10, 7),
      updatedAt: DateTime(2026, 10, 7),
    );

    expect(await provider.updateEntry(missing), isFalse);
  });

  test('delete and undo preserve entry photos until the undo window expires', () async {
    final photoPath = await storage.saveAttachment('diary.jpg', [4, 5, 6]);
    final created = await provider.addEntry(
      title: 'Photo entry',
      date: DateTime(2026, 10, 7),
      imagePaths: [photoPath],
    );
    final entry = created.unwrap();
    await provider.flush();

    expect(await provider.deleteEntry(entry.id), isTrue);
    expect(await storage.loadAttachment(photoPath), [4, 5, 6]);
    expect(await provider.restoreEntry(entry), isTrue);
    expect(await storage.loadAttachment(photoPath), [4, 5, 6]);
  });

  test('week starts on the current week and its bounds match the filter',
      () async {
    expect(provider.selectedWeek, diaryWeekNumber(DateTime.now()));

    provider.setSelectedYear(2026);
    provider.setSelectedWeek(2);
    expect(provider.weekStart, DateTime(2026, 1, 5));
    expect(provider.weekEnd, DateTime(2026, 1, 11));

    provider.setSelectedWeek(1);
    expect(provider.weekStart, DateTime(2026, 1, 1));
    expect(provider.weekEnd, DateTime(2026, 1, 4));
  });

  test('the selected week and the period filter agree on their days',
      () async {
    provider.setSelectedYear(2026);
    await provider.addEntry(title: 'Sunday', date: DateTime(2026, 1, 11));
    await provider.addEntry(title: 'Monday', date: DateTime(2026, 1, 12));
    await provider.flush();

    provider.setViewMode(DiaryViewMode.week);
    provider.setSelectedWeek(2);

    expect(
      provider.entriesForSelectedPeriod.map((entry) => entry.title),
      ['Sunday'],
    );
    expect(provider.weekStart, DateTime(2026, 1, 5));
    expect(provider.weekEnd, DateTime(2026, 1, 11));
  });

  test('week 1 can be a full week when the year starts on Monday', () {
    provider.setSelectedYear(2024);
    provider.setSelectedWeek(1);
    expect(provider.weekStart, DateTime(2024, 1, 1));
    expect(provider.weekEnd, DateTime(2024, 1, 7));

    provider.setSelectedWeek(2);
    expect(provider.weekStart, DateTime(2024, 1, 8));
    expect(provider.weekEnd, DateTime(2024, 1, 14));
  });
}
