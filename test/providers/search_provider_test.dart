// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/gym_entry.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/models/medication.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/providers/search_provider.dart';
import 'package:second_brain/utils/format_prefs.dart';

void main() {
  final now = DateTime(2026, 10, 4);

  Task task(
    String id,
    String title, {
    String description = '',
    List<String> tags = const [],
    DateTime? dueDate,
    TaskStatus status = TaskStatus.pending,
    String? projectId,
    List<String> linkedNoteIds = const [],
    List<String> linkedGoalIds = const [],
  }) => Task(
    id: id,
    title: title,
    description: description,
    tags: tags,
    dueDate: dueDate,
    status: status,
    projectId: projectId,
    linkedNoteIds: linkedNoteIds,
    linkedGoalIds: linkedGoalIds,
    createdAt: now,
    updatedAt: now,
  );

  test('inverted index keeps substring and short queries working', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'road',
      tasks: [
        task('roadmap', 'Product roadmap', description: 'lanzamiento'),
        task('road', 'Otro asunto', description: 'road trip'),
      ],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((r) => r.id).toSet(), {'roadmap', 'road'});
    expect(provider.results.first.id, 'roadmap');

    provider.search(
      query: 'la',
      tasks: [task('roadmap', 'Product roadmap', description: 'lanzamiento')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.single.id, 'roadmap');
  });

  test('search snippets are bounded to a single preview line', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    final longBody = List.filled(5000, 'palabra').join(' ');
    provider.search(
      query: 'palabra',
      tasks: [task('big', 'Big note', description: longBody)],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final snippet = provider.results.single.snippet;
    expect(snippet.runes.length, lessThanOrEqualTo(241));
    expect(snippet.endsWith('…'), isTrue);
  });

  test('debounces rapid queries and indexes the latest dataset only', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'obsolete',
      tasks: [task('obsolete', 'Obsolete launch note')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    provider.search(
      query: 'current',
      tasks: [task('current', 'Current launch plan')],
      projects: const [],
      notes: const [],
      goals: const [],
    );

    expect(provider.results, isEmpty);
    expect(provider.isSearching, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results.map((result) => result.id), ['current']);
    expect(provider.recentSearches, ['current']);
    expect(provider.isSearching, isFalse);
  });

  test('changing filters flushes the latest pending search index', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'plan',
      tasks: [task('stale', 'Plan from an earlier snapshot')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    provider.search(
      query: 'plan',
      tasks: [task('latest', 'Plan from the latest snapshot')],
      projects: [
        Project(
          id: 'project',
          title: 'Plan project',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      notes: const [],
      goals: const [],
    );

    provider.setFilter(SearchFilter.tasks);

    expect(provider.results.map((result) => result.id), ['latest']);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((result) => result.id), ['latest']);
  });

  test('reuses the corpus until it is invalidated', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'plan',
      tasks: [task('first', 'Plan from the first snapshot')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((result) => result.id), ['first']);

    // A second query must not rebuild the corpus on every keystroke.
    provider.search(
      query: 'plan',
      tasks: [task('second', 'Plan from the second snapshot')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((result) => result.id), ['first']);

    provider.invalidateIndex();
    provider.search(
      query: 'plan',
      tasks: [task('second', 'Plan from the second snapshot')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((result) => result.id), ['second']);

    provider.releaseIndex();
    expect(provider.results, isEmpty);
    expect(provider.query, isEmpty);
  });

  test('clear cancels a pending index rebuild and search result', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'secret',
      tasks: [task('secret', 'Secret entry')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    provider.clear();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.query, isEmpty);
    expect(provider.results, isEmpty);
    expect(provider.recentSearches, isEmpty);
  });

  test('removeRecentSearch removes only the selected query', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    final tasks = [task('a', 'Plan alpha'), task('b', 'Plan beta')];
    provider.search(
      query: 'alpha',
      tasks: tasks,
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    provider.search(
      query: 'beta',
      tasks: tasks,
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.recentSearches, ['beta', 'alpha']);

    provider.removeRecentSearch('alpha');
    expect(provider.recentSearches, ['beta']);

    provider.removeRecentSearch('missing');
    expect(provider.recentSearches, ['beta']);
  });

  test('clearQuery keeps recent searches and clears active results', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    provider.search(
      query: 'secret',
      tasks: [task('secret', 'Secret entry')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    provider.setFilter(SearchFilter.tasks);
    expect(provider.recentSearches, ['secret']);

    provider.clearQuery();
    expect(provider.query, isEmpty);
    expect(provider.results, isEmpty);
    expect(provider.filter, SearchFilter.all);
    expect(provider.recentSearches, ['secret']);
  });

  test('browses a category filter without a text query', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    final note = Note(
      id: 'note-1',
      title: 'Nota de proyecto',
      content: 'Contenido de prueba',
      notebook: 'General',
      createdAt: now,
      updatedAt: now,
    );
    final diary = DiaryEntry(
      id: 'diary-1',
      title: 'Entrada',
      content: 'Reflexión',
      date: now,
      createdAt: now,
      updatedAt: now,
    );
    final tasks = [task('task-1', 'Tarea')];

    provider.setFilter(SearchFilter.diaryNotes);
    provider.search(
      query: '',
      tasks: tasks,
      projects: const [],
      notes: [note],
      goals: const [],
      diaryEntries: [diary],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results.map((r) => r.type).toSet(), {'note', 'diary'});
    expect(provider.recentSearches, isEmpty);

    provider.setFilter(SearchFilter.all);
    provider.search(
      query: '',
      tasks: tasks,
      projects: const [],
      notes: [note],
      goals: const [],
      diaryEntries: [diary],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results, isEmpty);
  });

  test('accepts quoted values and spaces after the operator colon', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    provider.search(
      query: 'tipo: tarea etiqueta: "project launch"',
      tasks: [
        task('task-1', 'Lanzamiento', tags: const ['tag-1']),
      ],
      projects: const [],
      notes: const [],
      goals: const [],
      tagNames: const {'tag-1': 'project launch'},
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results.map((r) => r.id), ['task-1']);
  });

  test('incomplete operators return no results', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    provider.search(
      query: 'tipo:',
      tasks: [task('task-1', 'Tipo de tarea')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, isEmpty);
  });

  test(
    'recent searches notify listeners and skip operator-only queries',
    () async {
      final provider = SearchProvider();
      addTearDown(provider.dispose);
      final changes = <List<String>>[];
      provider.onRecentSearchesChanged = changes.add;

      provider.search(
        query: 'tipo:tarea',
        tasks: [task('task-1', 'Alpha')],
        projects: const [],
        notes: const [],
        goals: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(provider.results, isNotEmpty);
      expect(provider.recentSearches, isEmpty);
      expect(changes, isEmpty);

      provider.search(
        query: 'alpha',
        tasks: [task('task-1', 'Alpha')],
        projects: const [],
        notes: const [],
        goals: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(provider.recentSearches, ['alpha']);
      expect(changes.last, ['alpha']);

      provider.removeRecentSearch('alpha');
      expect(provider.recentSearches, isEmpty);
      expect(changes.last, isEmpty);
    },
  );

  test('a newer search replaces the pending corpus', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'refresh',
      tasks: [task('stale', 'Refresh from pending data')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    provider.search(
      query: 'refresh',
      tasks: [task('fresh', 'Refresh from rebuilt data')],
      projects: const [],
      notes: const [],
      goals: const [],
    );

    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results.map((result) => result.id), ['fresh']);
  });

  test('normalizes whitespace and searches indexed items', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: '  roadmap  ',
      tasks: [task('one', 'Product roadmap')],
      projects: const [],
      notes: const [],
      goals: const [],
    );

    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.query, 'roadmap');
    expect(provider.results, hasLength(1));
    expect(provider.results.single.title, 'Product roadmap');
  });

  test('a blank query clears the previous results', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'task',
      tasks: [task('one', 'A task')],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(provider.results, isNotEmpty);

    provider.search(
      query: '   ',
      tasks: const [],
      projects: const [],
      notes: const [],
      goals: const [],
    );

    expect(provider.query, isEmpty);
    expect(provider.results, isEmpty);
  });

  test('supports type, tag and date query operators', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    final oldTask = task(
      'old',
      'Plan the sprint',
      tags: ['work'],
      dueDate: DateTime(2026, 10, 3),
    );
    final futureTask = task(
      'future',
      'Plan the weekend',
      tags: ['personal'],
      dueDate: DateTime(2026, 10, 5),
    );
    final book = Book(
      id: 'book',
      title: 'Plan reading',
      createdAt: now,
      updatedAt: now,
    );

    provider.search(
      query: 'tipo:tarea etiqueta:work plan',
      tasks: [oldTask, futureTask],
      projects: const [],
      notes: const [],
      goals: const [],
      books: [book],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'old');

    provider.search(
      query: 'before:2026-10-04 plan',
      tasks: [oldTask, futureTask],
      projects: const [],
      notes: const [],
      goals: const [],
      books: [book],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'old');

    provider.search(
      query: 'on:2026-10-05',
      tasks: [oldTask, futureTask],
      projects: const [],
      notes: const [],
      goals: const [],
      books: [book],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'future');
  });

  test(
    'indexes parking, medications and gym entries in the global search',
    () async {
      final provider = SearchProvider();
      addTearDown(provider.dispose);

      final parking = ParkingRecord(
        id: 'parking',
        latitude: 40.4,
        longitude: -3.7,
        address: 'Garaje Sol',
        parkedAt: now,
        vehiclePlate: '1234ABC',
        createdAt: now,
        updatedAt: now,
      );
      final medication = Medication(
        id: 'medication',
        name: 'Ibuprofeno',
        dose: '400 mg',
        method: MedicationMethod.oral,
        takenAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final gym = GymEntry(
        id: 'gym',
        title: 'Pierna',
        activity: GymActivity.strength,
        date: now,
        durationMinutes: 60,
        createdAt: now,
        updatedAt: now,
      );

      provider.search(
        query: 'garaje',
        tasks: const [],
        projects: const [],
        notes: const [],
        goals: const [],
        parkingRecords: [parking],
        medications: [medication],
        gymEntries: [gym],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(provider.parkingResults.single.id, 'parking');

      provider.search(
        query: 'ibuprofeno',
        tasks: const [],
        projects: const [],
        notes: const [],
        goals: const [],
        parkingRecords: [parking],
        medications: [medication],
        gymEntries: [gym],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(provider.medicationsResults.single.id, 'medication');

      provider.search(
        query: 'pierna',
        tasks: const [],
        projects: const [],
        notes: const [],
        goals: const [],
        parkingRecords: [parking],
        medications: [medication],
        gymEntries: [gym],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(provider.gymResults.single.id, 'gym');
    },
  );

  test('finds accented diary text and shows readable snippets', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    final entry = DiaryEntry(
      id: 'diary',
      title: 'Verano',
      content: '[{"insert":"Canción del verano\\n"}]',
      date: now,
      createdAt: now,
      updatedAt: now,
    );

    provider.search(
      query: 'cancion',
      tasks: const [],
      projects: const [],
      notes: const [],
      goals: const [],
      diaryEntries: [entry],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'diary');
    expect(provider.results.single.snippet, 'Canción del verano');
    expect(provider.results.single.snippet, isNot(contains('insert')));
  });

  test('reads a date operator in the configured date format', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);
    addTearDown(FormatPrefs.resetToDefaults);

    final oldTask = task(
      'old',
      'Plan the sprint',
      dueDate: DateTime(2026, 10, 3),
    );
    final futureTask = task(
      'future',
      'Plan the weekend',
      dueDate: DateTime(2026, 10, 5),
    );

    FormatPrefs.update(dateFormat: 'dayFirst');
    provider.search(
      query: 'before:04/10/2026 plan',
      tasks: [oldTask, futureTask],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'old');
  });

  test('reads a date operator written with slashes', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    final oldTask = task(
      'old',
      'Plan the sprint',
      dueDate: DateTime(2026, 10, 3),
    );
    final futureTask = task(
      'future',
      'Plan the weekend',
      dueDate: DateTime(2026, 10, 5),
    );

    provider.search(
      query: 'before:2026/10/04 plan',
      tasks: [oldTask, futureTask],
      projects: const [],
      notes: const [],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'old');
  });

  test(
    'supports localized status operators without matching status text loosely',
    () async {
      final provider = SearchProvider();
      addTearDown(provider.dispose);

      provider.search(
        query: 'estado:pendiente tipo:tarea',
        tasks: [
          task('pending', 'Prepare launch'),
          task('done', 'Prepare archive', status: TaskStatus.completed),
        ],
        projects: const [],
        notes: const [],
        goals: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(provider.results, hasLength(1));
      expect(provider.results.single.id, 'pending');

      provider.search(
        query: 'status:done',
        tasks: [
          task('pending', 'Prepare launch'),
          task('done', 'Prepare archive', status: TaskStatus.completed),
        ],
        projects: const [],
        notes: const [],
        goals: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(provider.results, hasLength(1));
      expect(provider.results.single.id, 'done');
    },
  );

  test('filters by relationship type without exposing internal ids', () async {
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    provider.search(
      query: 'linked:note',
      tasks: [
        task('linked', 'Task with context', linkedNoteIds: ['note-id']),
        task('standalone', 'Standalone task'),
      ],
      projects: const [],
      notes: [
        Note(
          id: 'note-id',
          title: 'Context note',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'linked');

    provider.search(
      query: 'linked:task',
      tasks: [
        task('linked', 'Task with context', linkedNoteIds: ['note-id']),
        task('standalone', 'Standalone task'),
      ],
      projects: const [],
      notes: [
        Note(
          id: 'note-id',
          title: 'Context note',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'note-id');
    expect(provider.results.single.type, 'note');
  });

  test(
    'supports project and any relationship operators through backlinks',
    () async {
      final provider = SearchProvider();
      addTearDown(provider.dispose);

      final linkedTask = task(
        'task-id',
        'Project task',
        projectId: 'project-id',
        linkedGoalIds: ['goal-id'],
      );
      final project = Project(
        id: 'project-id',
        title: 'Project context',
        taskIds: ['task-id'],
        noteIds: ['note-id'],
        goalIds: ['goal-id'],
        createdAt: now,
        updatedAt: now,
      );
      final note = Note(
        id: 'note-id',
        title: 'Project note',
        projectId: 'project-id',
        createdAt: now,
        updatedAt: now,
      );
      final goal = Goal(
        id: 'goal-id',
        title: 'Project goal',
        createdAt: now,
        updatedAt: now,
      );

      provider.search(
        query: 'linked:project',
        tasks: [linkedTask],
        projects: [project],
        notes: [note],
        goals: [goal],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      // `linked:project` returns the items linked to a project, not the project
      // itself (same rule as linked:note/linked:task above).
      expect(
        provider.results.map((result) => result.id),
        containsAll(<String>{'task-id', 'note-id', 'goal-id'}),
      );

      provider.search(
        query: 'linked:any',
        tasks: [linkedTask],
        projects: [project],
        notes: [note],
        goals: [goal],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(
        provider.results.map((result) => result.id),
        containsAll(<String>{'task-id', 'project-id', 'note-id', 'goal-id'}),
      );
    },
  );

  test(
    'indexes every second-brain module and keeps duplicate ids isolated',
    () async {
      final provider = SearchProvider();
      addTearDown(provider.dispose);

      provider.search(
        query: 'needle',
        tasks: [task('shared-id', 'Needle task')],
        projects: const [],
        notes: const [],
        goals: const [],
        diaryEntries: [
          DiaryEntry(
            id: 'diary-id',
            title: 'Needle journal',
            content: 'A reflection',
            date: now,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        events: [
          Event(
            id: 'event-id',
            title: 'Needle event',
            startDate: now,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        books: [
          Book(
            id: 'shared-id',
            title: 'Needle book',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        mediaItems: [
          MediaItem(
            id: 'media-id',
            title: 'Needle film',
            mediaType: MediaType.movie,
            externalId: 1,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        trips: [
          Trip(
            id: 'trip-id',
            title: 'Needle trip',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        financeTransactions: [
          FinanceTransaction(
            id: 'finance-id',
            amount: 12,
            type: TransactionType.expense,
            category: 'Needle category',
            description: 'Needle purchase',
            date: now,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(
        provider.results.map((result) => result.type).toSet(),
        containsAll(<String>{
          'task',
          'diary',
          'event',
          'book',
          'media',
          'trip',
          'finance',
        }),
      );
      expect(provider.results, hasLength(7));

      provider.setFilter(SearchFilter.books);
      expect(provider.results, hasLength(1));
      expect(provider.results.single.type, 'book');
      expect(provider.results.single.id, 'shared-id');
    },
  );
}
