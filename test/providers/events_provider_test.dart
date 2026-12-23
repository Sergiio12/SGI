// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/providers/events_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late EventsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = EventsProvider(storage: storage);
    await provider.loadEvents();
  });

  Future<String> addEvent() async {
    final result = await provider.addEvent(
      title: 'Review appointment',
      startDate: DateTime(2026, 10, 8, 10),
    );
    final event = result.unwrap();
    await provider.flush();
    return event.id;
  }

  test('delete and restore wait for persisted event state', () async {
    final id = await addEvent();

    expect(await provider.deleteEvent(id), isTrue);
    expect(provider.getEventById(id)?.isDeleted, isTrue);
    expect(storage.savedEvents.single.isDeleted, isTrue);
    expect(await provider.restoreEvent(id), isTrue);
    expect(provider.getEventById(id)?.isDeleted, isFalse);
    expect(storage.savedEvents.single.isDeleted, isFalse);
  });

  test(
    'loading drops soft-deleted events left from a previous session',
    () async {
      final id = await addEvent();
      expect(await provider.deleteEvent(id), isTrue);

      final reloaded = EventsProvider(storage: storage);
      await reloaded.loadEvents();

      expect(reloaded.events, isEmpty);
      expect(storage.savedEvents, isEmpty);
    },
  );

  test('failed deletion rolls back in-memory and persisted state', () async {
    final id = await addEvent();
    storage.eventsSaveError = StateError('disk full');

    expect(await provider.deleteEvent(id), isFalse);
    expect(provider.getEventById(id)?.isDeleted, isFalse);
    expect(storage.savedEvents.single.isDeleted, isFalse);
  });

  test('failed undo keeps the event deleted', () async {
    final id = await addEvent();
    expect(await provider.deleteEvent(id), isTrue);
    storage.eventsSaveError = StateError('disk full');

    expect(await provider.restoreEvent(id), isFalse);
    expect(provider.getEventById(id)?.isDeleted, isTrue);
    expect(storage.savedEvents.single.isDeleted, isTrue);
  });

  test('failed permanent deletion keeps the event', () async {
    final id = await addEvent();
    storage.eventsSaveError = StateError('disk full');

    expect(await provider.permanentDeleteEvent(id), isFalse);
    expect(provider.getEventById(id), isNotNull);
    expect(storage.savedEvents.single.id, id);
  });

  test('failed creation is reported and rolled back', () async {
    storage.eventsSaveError = StateError('disk full');

    final result = await provider.addEvent(
      title: 'Never saved',
      startDate: DateTime(2026, 10, 8, 10),
    );

    expect(result.isSuccess, isFalse);
    expect(provider.events, isEmpty);
    expect(storage.savedEvents, isEmpty);
  });

  test('failed update is reported and keeps the persisted event', () async {
    final id = await addEvent();
    final original = provider.getEventById(id)!;
    storage.eventsSaveError = StateError('disk full');

    final result = await provider.updateEvent(
      original.copyWith(title: 'Unsaved title'),
    );

    expect(result.isSuccess, isFalse);
    expect(provider.getEventById(id)?.title, original.title);
    expect(storage.savedEvents.single.title, original.title);
  });

  test('a favourite event survives the round trip to storage', () async {
    final id = await addEvent();
    expect(provider.getEventById(id)?.isFavorite, isFalse);

    await provider.toggleFavorite(id);
    await provider.flush();

    expect(provider.getEventById(id)?.isFavorite, isTrue);
    expect(storage.savedEvents.single.isFavorite, isTrue);

    await provider.toggleFavorite(id);
    await provider.flush();

    expect(provider.getEventById(id)?.isFavorite, isFalse);
    expect(storage.savedEvents.single.isFavorite, isFalse);
  });

  test(
    'events for a day are sorted all-day first then chronologically',
    () async {
      await provider.addEvent(
        title: 'Late',
        startDate: DateTime(2026, 10, 8, 15),
      );
      await provider.addEvent(
        title: 'Early',
        startDate: DateTime(2026, 10, 8, 9),
      );
      await provider.addEvent(
        title: 'All day',
        startDate: DateTime(2026, 10, 8),
        allDay: true,
      );
      await provider.addEvent(
        title: 'Recurring',
        startDate: DateTime(2026, 10, 1, 8),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      );

      final events = provider.getEventsForDate(DateTime(2026, 10, 8));
      expect(events.map((event) => event.title), [
        'All day',
        'Recurring',
        'Early',
        'Late',
      ]);
    },
  );
}
