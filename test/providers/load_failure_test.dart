// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/event_type_config.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/daily_planner_provider.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/media_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/parking_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/trips_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/trash_provider.dart';

import '../helpers/mock_storage_service.dart';

/// A storage that fails to read, like a store whose documents cannot be
/// deserialized. The providers used to let the exception through and never set
/// `isLoaded`, which left the app on a spinner with no way to retry (and no
/// safe way out: the first save would have deleted the stored documents).
class _FailingStorage extends MockStorageService {
  final String failure;

  _FailingStorage(this.failure);

  Never _throw() => throw StateError(failure);

  @override
  Future<List<Task>> loadTasks() async => _throw();

  @override
  Future<List<Project>> loadProjects() async => _throw();

  @override
  Future<List<Note>> loadNotes() async => _throw();

  @override
  Future<List<Goal>> loadGoals() async => _throw();
}

class _FailingDiaryStorage extends MockStorageService {
  @override
  Future<List<DiaryEntry>> loadDiaryEntries() async =>
      throw StateError('diary read failure');
}

class _FailingEventsStorage extends MockStorageService {
  @override
  Future<List<Event>> loadEvents() async =>
      throw StateError('events read failure');
}

class _FailingTagsStorage extends MockStorageService {
  @override
  Future<List<Tag>> loadTags() async => throw StateError('tags read failure');
}

class _CountingTagsStorage extends _FailingTagsStorage {
  int saveCalls = 0;

  @override
  Future<void> saveTags(List<Tag> tags) async => saveCalls++;
}

/// The remaining whole-collection reads: books, media, trips, parking, the
/// event type configs and the planner's day.
class _FailingCollectionsStorage extends MockStorageService {
  @override
  Future<List<Book>> loadBooks() async =>
      throw StateError('books read failure');

  @override
  Future<List<MediaItem>> loadMediaItems() async =>
      throw StateError('media read failure');

  @override
  Future<List<Trip>> loadTrips() async =>
      throw StateError('trips read failure');

  @override
  Future<List<ParkingRecord>> loadParkingRecords() async =>
      throw StateError('parking read failure');

  @override
  Future<List<EventTypeConfig>> loadEventTypeConfigs() async =>
      throw StateError('configs read failure');

  @override
  Future<Map<String, String>> loadDailyIntentions() async =>
      throw StateError('planner read failure');

  @override
  Future<Map<String, dynamic>?> loadDailyPlan(String dateKey) async =>
      throw StateError('planner read failure');
}

class _CountingBooksStorage extends _FailingCollectionsStorage {
  int saveCalls = 0;

  @override
  Future<void> saveBooks(List<Book> items) async => saveCalls++;
}

class _CountingEventsStorage extends _FailingEventsStorage {
  int saveCalls = 0;

  @override
  Future<void> saveEvents(List<Event> events) async => saveCalls++;
}

/// The trash had the same gap: a failing read left `isLoaded` false and the
/// screen spinning, while an empty trash is a meaningful (and dangerous) thing
/// to show when the documents were never read.
class _FailingTrashStorage extends MockStorageService {
  @override
  Future<
    ({
      List<Task> tasks,
      List<Project> projects,
      List<Note> notes,
      List<Goal> goals,
      List<FinanceTransaction> financeTransactions,
      List<Book> books,
      List<MediaItem> mediaItems,
      List<GameItem> gameItems,
      List<DiaryEntry> diaryEntries,
    })
  >
  loadTrashBundle() async => throw StateError('trash read failure');
}

/// Recovers on the second call, to check that retrying clears the error.
class _FlakyStorage extends MockStorageService {
  bool healed = false;

  @override
  Future<List<Task>> loadTasks() async {
    if (!healed) throw StateError('read failure');
    return [];
  }
}

class _FailAfterFirstTasksStorage extends MockStorageService {
  int calls = 0;

  @override
  Future<List<Task>> loadTasks() async {
    calls++;
    if (calls > 1) throw StateError('reload failure');
    final now = DateTime.utc(2026, 11, 17);
    return [
      Task(id: 'stale-task', title: 'Stale', createdAt: now, updatedAt: now),
    ];
  }
}

class _ControlledTasksStorage extends MockStorageService {
  final Completer<List<Task>> first = Completer<List<Task>>();
  int calls = 0;

  @override
  Future<List<Task>> loadTasks() {
    calls++;
    if (calls == 1) return first.future;
    final now = DateTime.utc(2026, 11, 17);
    return Future.value([
      Task(
        id: 'restored-task',
        title: 'Restored',
        createdAt: now,
        updatedAt: now,
      ),
    ]);
  }
}

class _FlakyTrashStorage extends MockStorageService {
  bool healed = false;

  @override
  Future<
    ({
      List<Task> tasks,
      List<Project> projects,
      List<Note> notes,
      List<Goal> goals,
      List<FinanceTransaction> financeTransactions,
      List<Book> books,
      List<MediaItem> mediaItems,
      List<GameItem> gameItems,
      List<DiaryEntry> diaryEntries,
    })
  >
  loadTrashBundle() async {
    if (!healed) throw StateError('trash read failure');
    return (
      tasks: const <Task>[],
      projects: const <Project>[],
      notes: const <Note>[],
      goals: const <Goal>[],
      financeTransactions: const <FinanceTransaction>[],
      books: const <Book>[],
      mediaItems: const <MediaItem>[],
      gameItems: const <GameItem>[],
      diaryEntries: const <DiaryEntry>[],
    );
  }
}

void main() {
  group('provider load failures are reported, not thrown', () {
    test('TasksProvider', () async {
      final provider = TasksProvider(storage: _FailingStorage('tasks'));
      await provider.loadTasks();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.tasks, isEmpty);
    });

    test('ProjectsProvider', () async {
      final provider = ProjectsProvider(storage: _FailingStorage('projects'));
      await provider.loadProjects();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.projects, isEmpty);
    });

    test('NotesProvider', () async {
      final provider = NotesProvider(storage: _FailingStorage('notes'));
      await provider.loadNotes();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.notes, isEmpty);
    });

    test('GoalsProvider', () async {
      final provider = GoalsProvider(storage: _FailingStorage('goals'));
      await provider.loadGoals();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.goals, isEmpty);
    });

    test('DiaryProvider', () async {
      final provider = DiaryProvider(storage: _FailingDiaryStorage());
      await provider.loadEntries();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.entries, isEmpty);
    });

    test('EventsProvider', () async {
      final provider = EventsProvider(storage: _FailingEventsStorage());
      await provider.loadEvents();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.events, isEmpty);
    });

    test('TagsProvider', () async {
      final provider = TagsProvider(storage: _FailingTagsStorage());
      await provider.loadTags();

      expect(provider.loadFailed, isTrue);
      // The defaults must not be seeded on top of tags that were never read:
      // the first save would replace the stored ones.
      expect(provider.isLoaded, isFalse);
      expect(provider.tags, isEmpty);
    });

    test('BooksProvider', () async {
      final provider = BooksProvider(storage: _FailingCollectionsStorage());
      await provider.loadItems();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.items, isEmpty);
    });

    test('MediaProvider', () async {
      final provider = MediaProvider(storage: _FailingCollectionsStorage());
      await provider.loadItems();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.items, isEmpty);
    });

    test('TripsProvider', () async {
      final provider = TripsProvider(storage: _FailingCollectionsStorage());
      await provider.loadTrips();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.trips, isEmpty);
    });

    test('ParkingProvider', () async {
      final provider = ParkingProvider(storage: _FailingCollectionsStorage());
      await provider.loadRecords();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.records, isEmpty);
    });

    test('EventTypeConfigsProvider', () async {
      final provider = EventTypeConfigsProvider(
        storage: _FailingCollectionsStorage(),
      );
      await provider.loadConfigs();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      // The built-ins must not be seeded on top of configs that were never
      // read: readers already fall back to them, and seeding plus saving
      // would replace the stored ones.
      expect(provider.configs, isEmpty);
    });

    test('DailyPlannerProvider', () async {
      final storage = _FailingCollectionsStorage();
      final provider = DailyPlannerProvider(
        tasksProvider: TasksProvider(storage: storage),
        storage: storage,
      );
      // `load()` runs inside `AppBootstrap`: it must report the failure, not
      // throw it and stop the app from starting.
      await provider.load();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
    });

    test('TrashProvider', () async {
      final provider = TrashProvider(storage: _FailingTrashStorage());
      await provider.loadTrash();

      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
      expect(provider.items, isEmpty);
      expect(provider.totalItems, 0);
    });

    test('listeners are notified so the UI can react', () async {
      final provider = TasksProvider(storage: _FailingStorage('tasks'));
      var notified = 0;
      provider.addListener(() => notified++);

      await provider.loadTasks();

      expect(notified, 1);
    });
  });

  group('a failed read never turns into a destructive save', () {
    test(
      'saving tags after a failed read leaves the storage untouched',
      () async {
        final storage = _CountingTagsStorage();
        final provider = TagsProvider(storage: storage);

        await provider.loadTags();
        expect(provider.loadFailed, isTrue);

        await expectLater(
          provider.addTag(name: 'nueva', colorValue: 0xFF00FF00),
          throwsStateError,
        );

        expect(provider.tags, isEmpty);
        expect(
          storage.saveCalls,
          0,
          reason:
              'the stored tags were never read, so they must not be '
              'replaced by the in-memory list',
        );
      },
    );

    test(
      'adding a book after a failed read is refused, not lost later',
      () async {
        final storage = _CountingBooksStorage();
        final provider = BooksProvider(storage: storage);

        await provider.loadItems();
        expect(provider.loadFailed, isTrue);

        final result = await provider.addItem(title: 'Unreadable');
        expect(result.isSuccess, isFalse);
        expect(provider.items, isEmpty);

        await Future.delayed(const Duration(milliseconds: 250));

        expect(
          storage.saveCalls,
          0,
          reason:
              'the stored books were never read, so they must not be '
              'replaced by the in-memory list',
        );
      },
    );

    test(
      'adding an event after a failed read is refused, not lost later',
      () async {
        final storage = _CountingEventsStorage();
        final provider = EventsProvider(storage: storage);

        await provider.loadEvents();
        expect(provider.loadFailed, isTrue);

        final result = await provider.addEvent(
          title: 'Unreadable',
          startDate: DateTime(2026, 9, 26, 10),
        );
        expect(result.isSuccess, isFalse);
        expect(provider.events, isEmpty);

        await Future.delayed(const Duration(milliseconds: 250));

        expect(
          storage.saveCalls,
          0,
          reason:
              'the stored events were never read, so they must not be '
              'replaced by the in-memory list',
        );
      },
    );
  });

  group('retrying after a failure', () {
    test(
      'a successful retry clears loadFailed and marks the data as loaded',
      () async {
        final storage = _FlakyStorage();
        final provider = TasksProvider(storage: storage);

        await provider.loadTasks();
        expect(provider.loadFailed, isTrue);
        expect(provider.isLoaded, isFalse);

        storage.healed = true;
        await provider.loadTasks();

        expect(provider.loadFailed, isFalse);
        expect(provider.isLoaded, isTrue);
        expect(provider.tasks, isEmpty);
      },
    );

    test('the trash screen gets its items back after a retry', () async {
      final storage = _FlakyTrashStorage();
      final provider = TrashProvider(storage: storage);

      await provider.loadTrash();
      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);

      storage.healed = true;
      await provider.loadTrash();

      expect(provider.loadFailed, isFalse);
      expect(provider.isLoaded, isTrue);
    });

    test('a healthy load does not report a failure', () async {
      final provider = TasksProvider(storage: MockStorageService());
      await provider.loadTasks();

      expect(provider.loadFailed, isFalse);
      expect(provider.isLoaded, isTrue);
    });
  });

  group('a forced reload cannot reuse data from before it', () {
    test('a failed force reload blocks later saves', () async {
      final storage = _FailAfterFirstTasksStorage();
      final provider = TasksProvider(storage: storage);

      await provider.loadTasks();
      expect(provider.isLoaded, isTrue);

      await provider.loadTasks(force: true);
      expect(provider.loadFailed, isTrue);
      expect(provider.isLoaded, isFalse);
    });

    test('a slow older load cannot replace the newer result', () async {
      final storage = _ControlledTasksStorage();
      final provider = TasksProvider(storage: storage);

      final older = provider.loadTasks();
      final newer = provider.loadTasks(force: true);
      await newer;
      expect(provider.tasks.single.id, 'restored-task');

      storage.first.complete(const <Task>[]);
      await older;
      expect(provider.tasks.single.id, 'restored-task');
    });
  });
}
