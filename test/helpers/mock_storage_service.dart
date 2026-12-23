// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/event_type_config.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/notebook_info.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/gym_entry.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/models/medication.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';

class MockStorageService implements IStorageService {
  List<Task> _tasks = [];
  List<Project> _projects = [];
  List<Note> _notes = [];
  List<Goal> _goals = [];
  List<Tag> _tags = [];
  List<Task> _trashTasks = [];
  List<Project> _trashProjects = [];
  List<Note> _trashNotes = [];
  List<Goal> _trashGoals = [];
  List<FinanceTransaction> _trashFinanceTransactions = [];
  List<Book> _trashBooks = [];
  List<MediaItem> _trashMediaItems = [];
  List<GameItem> _trashGameItems = [];
  List<DiaryEntry> _trashDiaryEntries = [];
  List<Task> _archivedTasks = [];
  List<Event> _events = [];
  List<EventTypeConfig> _eventTypeConfigs = [];
  List<NotebookInfo> _notebookInfos = [];
  List<DiaryEntry> _diaryEntries = [];
  List<FinanceTransaction> _financeTransactions = [];
  List<FinanceCategoryModel> _financeCategories = [];
  List<MonthlyBudget> _monthlyBudgets = [];
  List<RecurringTransaction> _recurringTransactions = [];
  List<FinanceAsset> _financeAssets = [];
  PatrimonySnapshot? _patrimonySnapshot;
  List<Trip> _trips = [];
  List<MediaItem> _mediaItems = [];
  List<GameItem> _gameItems = [];
  List<Book> _books = [];
  List<Medication> _medications = [];
  List<GymEntry> _gymEntries = [];
  List<ParkingRecord> _parkingRecords = [];
  Map<String, String> _dailyIntentions = {};
  Map<String, String> _dailyReflections = {};
  Map<String, List<String>> _dailyPlans = {};
  Map<String, String> _dailyTimeBlocks = {};
  final Map<String, Map<String, dynamic>> _dailyPlanDocuments = {};
  final Map<String, List<int>> _attachments = {};
  int _nextAttachmentId = 0;
  Object? taskSaveError;
  final List<String> deletedActiveIds = <String>[];
  Object? noteSaveError;
  Object? notebookSaveError;
  int trashNoteSaveCalls = 0;
  Object? projectSaveError;
  Object? goalSaveError;
  Object? diarySaveError;
  Object? parkingSaveError;
  Object? projectTrashSaveError;
  Object? tagSaveError;
  Object? eventsSaveError;
  Object? eventTypeConfigSaveError;
  Object? financeTransactionSaveError;
  Object? financeRecurringSaveError;
  Object? financeBudgetSaveError;
  Object? financeCategorySaveError;
  Object? financeAssetSaveError;
  Object? patrimonySaveError;
  Object? dailySaveError;
  Object? trashSaveError;
  Object? trashDeleteError;
  Object? bookSaveError;
  Object? mediaSaveError;
  Object? gameSaveError;
  Object? tripSaveError;
  Object? medicationSaveError;
  Object? gymSaveError;

  List<Task> get savedTasks => _tasks;
  List<Tag> get savedTags => _tags;
  List<Event> get savedEvents => _events;
  List<EventTypeConfig> get savedEventTypeConfigs => _eventTypeConfigs;
  List<FinanceTransaction> get savedFinanceTransactions => _financeTransactions;
  List<FinanceCategoryModel> get savedFinanceCategories => _financeCategories;
  List<FinanceAsset> get savedFinanceAssets => _financeAssets;
  List<MonthlyBudget> get savedMonthlyBudgets => _monthlyBudgets;
  List<RecurringTransaction> get savedRecurringTransactions =>
      _recurringTransactions;
  PatrimonySnapshot? get savedPatrimonySnapshot => _patrimonySnapshot;
  List<Task> get trashTasks => _trashTasks;
  List<FinanceTransaction> get trashFinanceTransactions =>
      _trashFinanceTransactions;
  List<Book> get trashBooks => _trashBooks;
  List<MediaItem> get trashMediaItems => _trashMediaItems;
  List<GameItem> get gameItems => _gameItems;
  List<GameItem> get trashGameItems => _trashGameItems;
  List<DiaryEntry> get trashDiaryEntries => _trashDiaryEntries;

  @override
  Future<void> Function()? onTrashChanged;

  @override
  Future<void> init() async {}

  @override
  Future<String> saveAttachment(String fileName, List<int> bytes) async {
    final path = 'secure:test_${_nextAttachmentId++}_$fileName';
    _attachments[path] = List<int>.from(bytes);
    return path;
  }

  @override
  Future<String> saveAttachmentFromFile(
    String fileName,
    String sourcePath,
  ) async {
    return saveAttachment(fileName, await File(sourcePath).readAsBytes());
  }

  @override
  Future<List<int>?> loadAttachment(String securePath) async {
    final bytes = _attachments[securePath];
    return bytes == null ? null : List<int>.from(bytes);
  }

  @override
  Future<List<int>?> loadAttachmentPreview(String securePath) =>
      loadAttachment(securePath);

  @override
  Future<void> decryptAttachmentToFile(
    String securePath,
    String destinationPath,
  ) async {
    final bytes = _attachments[securePath];
    if (bytes == null) {
      throw FileSystemException('Missing attachment', securePath);
    }
    await File(destinationPath).writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> deleteAttachment(String securePath) async {
    _attachments.remove(securePath);
  }

  @override
  Future<List<Task>> loadTasks() async => _tasks;

  @override
  Future<void> saveTasks(List<Task> tasks) async {
    if (taskSaveError != null) throw taskSaveError!;
    _tasks = List<Task>.from(tasks);
  }

  @override
  Future<List<Project>> loadProjects() async => _projects;

  @override
  Future<void> saveProjects(List<Project> projects) async {
    if (projectSaveError != null) throw projectSaveError!;
    _projects = List<Project>.from(projects);
  }

  @override
  Future<void> saveProjectBundleAtomically(
    Project project,
    List<Task> tasks,
  ) async {
    final ids = [project.id, ...tasks.map((task) => task.id)];
    if (ids.toSet().length != ids.length ||
        tasks.any((task) => task.projectId != project.id) ||
        tasks.any((task) => !project.taskIds.contains(task.id))) {
      throw ArgumentError('Invalid project task bundle.');
    }
    if (_projects.any((item) => ids.contains(item.id)) ||
        _tasks.any((item) => ids.contains(item.id))) {
      throw StateError('Project bundle identifiers already exist.');
    }

    // Replace both collections only after validation so test doubles preserve
    // the same all-or-nothing contract as file storage.
    _projects = [..._projects, project];
    _tasks = [..._tasks, ...tasks];
  }

  @override
  Future<List<Note>> loadNotes() async => _notes;

  @override
  Future<void> saveNotes(List<Note> notes) async {
    if (noteSaveError != null) throw noteSaveError!;
    _notes = List<Note>.from(notes);
  }

  @override
  Future<List<Goal>> loadGoals() async => _goals;

  @override
  Future<void> saveGoals(List<Goal> goals) async {
    if (goalSaveError != null) throw goalSaveError!;
    _goals = List<Goal>.from(goals);
  }

  @override
  Future<List<Tag>> loadTags() async => _tags;

  @override
  Future<void> saveTags(List<Tag> tags) async {
    if (tagSaveError != null) {
      final error = tagSaveError!;
      tagSaveError = null;
      throw error;
    }
    _tags = List<Tag>.from(tags);
  }

  @override
  Future<List<Task>> loadTrashTasks() async => _trashTasks;

  @override
  Future<void> saveTrashTasks(List<Task> tasks) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashTasks = List<Task>.from(tasks);
    final trashIds = tasks.map((task) => task.id).toSet();
    _tasks.removeWhere((task) => trashIds.contains(task.id));
    _archivedTasks.removeWhere((task) => trashIds.contains(task.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<Project>> loadTrashProjects() async => _trashProjects;

  @override
  Future<void> saveTrashProjects(List<Project> projects) async {
    if (projectTrashSaveError != null) {
      final error = projectTrashSaveError!;
      projectTrashSaveError = null;
      throw error;
    }
    if (trashSaveError != null) throw trashSaveError!;
    _trashProjects = List<Project>.from(projects);
    final trashIds = projects.map((project) => project.id).toSet();
    _projects.removeWhere((project) => trashIds.contains(project.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<Note>> loadTrashNotes() async => _trashNotes;

  @override
  Future<void> saveTrashNotes(List<Note> notes) async {
    if (trashSaveError != null) throw trashSaveError!;
    trashNoteSaveCalls++;
    _trashNotes = List<Note>.from(notes);
    final trashIds = notes.map((note) => note.id).toSet();
    _notes.removeWhere((note) => trashIds.contains(note.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<Goal>> loadTrashGoals() async => _trashGoals;

  @override
  Future<void> saveTrashGoals(List<Goal> goals) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashGoals = List<Goal>.from(goals);
    final trashIds = goals.map((goal) => goal.id).toSet();
    _goals.removeWhere((goal) => trashIds.contains(goal.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<FinanceTransaction>> loadTrashFinanceTransactions() async =>
      _trashFinanceTransactions;

  @override
  Future<void> saveTrashFinanceTransactions(
    List<FinanceTransaction> transactions,
  ) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashFinanceTransactions = List<FinanceTransaction>.from(transactions);
    final ids = transactions.map((item) => item.id).toSet();
    _financeTransactions.removeWhere((item) => ids.contains(item.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<Book>> loadTrashBooks() async => _trashBooks;

  @override
  Future<void> saveTrashBooks(List<Book> books) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashBooks = List<Book>.from(books);
    final ids = books.map((item) => item.id).toSet();
    _books.removeWhere((item) => ids.contains(item.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<MediaItem>> loadTrashMediaItems() async => _trashMediaItems;

  @override
  Future<void> saveTrashMediaItems(List<MediaItem> items) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashMediaItems = List<MediaItem>.from(items);
    final ids = items.map((item) => item.id).toSet();
    _mediaItems.removeWhere((item) => ids.contains(item.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<GameItem>> loadGameItems() async => _gameItems;

  @override
  Future<void> saveGameItems(List<GameItem> items) async {
    if (gameSaveError != null) throw gameSaveError!;
    _gameItems = List<GameItem>.from(items);
  }

  @override
  Future<List<GameItem>> loadTrashGameItems() async => _trashGameItems;

  @override
  Future<void> saveTrashGameItems(List<GameItem> items) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashGameItems = List<GameItem>.from(items);
    final ids = items.map((item) => item.id).toSet();
    _gameItems.removeWhere((item) => ids.contains(item.id));
    await onTrashChanged?.call();
  }

  @override
  Future<List<DiaryEntry>> loadTrashDiaryEntries() async => _trashDiaryEntries;

  @override
  Future<void> saveTrashDiaryEntries(List<DiaryEntry> entries) async {
    if (trashSaveError != null) throw trashSaveError!;
    _trashDiaryEntries = List<DiaryEntry>.from(entries);
    final ids = entries.map((item) => item.id).toSet();
    _diaryEntries.removeWhere((item) => ids.contains(item.id));
    await onTrashChanged?.call();
  }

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
  loadTrashBundle() async => (
    tasks: _trashTasks,
    projects: _trashProjects,
    notes: _trashNotes,
    goals: _trashGoals,
    financeTransactions: _trashFinanceTransactions,
    books: _trashBooks,
    mediaItems: _trashMediaItems,
    gameItems: _trashGameItems,
    diaryEntries: _trashDiaryEntries,
  );

  @override
  Future<void> deleteActiveDocument(String id) async {
    deletedActiveIds.add(id);
    _tasks.removeWhere((item) => item.id == id);
    _archivedTasks.removeWhere((item) => item.id == id);
    _projects.removeWhere((item) => item.id == id);
    _notes.removeWhere((item) => item.id == id);
    _goals.removeWhere((item) => item.id == id);
    _tags.removeWhere((item) => item.id == id);
    _events.removeWhere((item) => item.id == id);
    _diaryEntries.removeWhere((item) => item.id == id);
    _financeTransactions.removeWhere((item) => item.id == id);
    _trips.removeWhere((item) => item.id == id);
    _parkingRecords.removeWhere((item) => item.id == id);
    _mediaItems.removeWhere((item) => item.id == id);
    _books.removeWhere((item) => item.id == id);
    _gameItems.removeWhere((item) => item.id == id);
    _medications.removeWhere((item) => item.id == id);
    _gymEntries.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> deleteTrashDocument(String id) async {
    if (trashDeleteError != null) {
      final error = trashDeleteError!;
      trashDeleteError = null;
      throw error;
    }
    _trashTasks.removeWhere((item) => item.id == id);
    _trashProjects.removeWhere((item) => item.id == id);
    _trashNotes.removeWhere((item) => item.id == id);
    _trashGoals.removeWhere((item) => item.id == id);
    _trashFinanceTransactions.removeWhere((item) => item.id == id);
    _trashBooks.removeWhere((item) => item.id == id);
    _trashMediaItems.removeWhere((item) => item.id == id);
    _trashGameItems.removeWhere((item) => item.id == id);
    _trashDiaryEntries.removeWhere((item) => item.id == id);
    await onTrashChanged?.call();
  }

  @override
  Future<void> restoreDocumentFromTrash(
    String id, {
    required String expectedType,
  }) async {
    switch (expectedType) {
      case 'task':
        final index = _trashTasks.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_tasks.any((item) => item.id == id)) return;
          throw StateError('Task is not in the mock trash.');
        }
        final item = _trashTasks.removeAt(index);
        if (!_tasks.any((candidate) => candidate.id == id)) _tasks.add(item);
        break;
      case 'project':
        final index = _trashProjects.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_projects.any((item) => item.id == id)) return;
          throw StateError('Project is not in the mock trash.');
        }
        final item = _trashProjects.removeAt(index);
        if (!_projects.any((candidate) => candidate.id == id)) {
          _projects.add(item);
        }
        break;
      case 'note':
        final index = _trashNotes.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_notes.any((item) => item.id == id)) return;
          throw StateError('Note is not in the mock trash.');
        }
        final item = _trashNotes.removeAt(index);
        if (!_notes.any((candidate) => candidate.id == id)) _notes.add(item);
        break;
      case 'goal':
        final index = _trashGoals.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_goals.any((item) => item.id == id)) return;
          throw StateError('Goal is not in the mock trash.');
        }
        final item = _trashGoals.removeAt(index);
        if (!_goals.any((candidate) => candidate.id == id)) _goals.add(item);
        break;
      case 'finance_transaction':
        final index = _trashFinanceTransactions.indexWhere(
          (item) => item.id == id,
        );
        if (index == -1) {
          if (_financeTransactions.any((item) => item.id == id)) return;
          throw StateError('Finance transaction is not in the mock trash.');
        }
        final item = _trashFinanceTransactions.removeAt(index);
        if (!_financeTransactions.any((candidate) => candidate.id == id)) {
          _financeTransactions.add(item);
        }
        break;
      case 'book':
        final index = _trashBooks.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_books.any((item) => item.id == id)) return;
          throw StateError('Book is not in the mock trash.');
        }
        final item = _trashBooks.removeAt(index);
        if (!_books.any((candidate) => candidate.id == id)) _books.add(item);
        break;
      case 'media_item':
        final index = _trashMediaItems.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_mediaItems.any((item) => item.id == id)) return;
          throw StateError('Media item is not in the mock trash.');
        }
        final item = _trashMediaItems.removeAt(index);
        if (!_mediaItems.any((candidate) => candidate.id == id)) {
          _mediaItems.add(item);
        }
        break;
      case 'game_item':
        final index = _trashGameItems.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_gameItems.any((item) => item.id == id)) return;
          throw StateError('Game item is not in the mock trash.');
        }
        final item = _trashGameItems.removeAt(index);
        if (!_gameItems.any((candidate) => candidate.id == id)) {
          _gameItems.add(item);
        }
        break;
      case 'diary_entry':
        final index = _trashDiaryEntries.indexWhere((item) => item.id == id);
        if (index == -1) {
          if (_diaryEntries.any((item) => item.id == id)) return;
          throw StateError('Diary entry is not in the mock trash.');
        }
        final item = _trashDiaryEntries.removeAt(index);
        if (!_diaryEntries.any((candidate) => candidate.id == id)) {
          _diaryEntries.add(item);
        }
        break;
      default:
        throw ArgumentError.value(expectedType, 'expectedType');
    }
    await onTrashChanged?.call();
  }

  @override
  Future<List<NotebookInfo>> loadNotebooks() async => _notebookInfos;

  @override
  Future<void> saveNotebooks(List<NotebookInfo> notebooks) async {
    if (notebookSaveError != null) {
      final error = notebookSaveError!;
      notebookSaveError = null;
      throw error;
    }
    _notebookInfos = List<NotebookInfo>.from(notebooks);
  }

  @override
  Future<Map<String, String>> loadDailyIntentions() async => _dailyIntentions;

  @override
  Future<Map<String, String>> loadDailyReflections() async => _dailyReflections;

  @override
  Future<Map<String, List<String>>> loadDailyPlans() async => _dailyPlans;

  @override
  Future<List<DiaryEntry>> loadDiaryEntries() async => _diaryEntries;

  @override
  Future<void> saveDiaryEntries(List<DiaryEntry> entries) async {
    if (diarySaveError != null) throw diarySaveError!;
    _diaryEntries = List<DiaryEntry>.from(entries);
  }

  @override
  Future<List<FinanceTransaction>> loadFinanceTransactions() async =>
      _financeTransactions;

  @override
  Future<void> saveFinanceTransactions(
    List<FinanceTransaction> transactions,
  ) async {
    if (financeTransactionSaveError != null) {
      final error = financeTransactionSaveError!;
      financeTransactionSaveError = null;
      throw error;
    }
    _financeTransactions = List<FinanceTransaction>.from(transactions);
  }

  @override
  Future<Map<String, String>> loadDailyTimeBlocks() async => _dailyTimeBlocks;

  @override
  Future<Map<String, dynamic>?> loadDailyPlan(String dateKey) async {
    final direct = _dailyPlanDocuments[dateKey];
    if (direct != null) return Map<String, dynamic>.from(direct);
    final hasData =
        _dailyIntentions.containsKey(dateKey) ||
        _dailyReflections.containsKey(dateKey) ||
        _dailyPlans.containsKey(dateKey) ||
        _dailyTimeBlocks.containsKey(dateKey);
    if (!hasData) return null;
    var timeBlocks = const <dynamic>[];
    final rawBlocks = _dailyTimeBlocks[dateKey];
    if (rawBlocks != null && rawBlocks.isNotEmpty) {
      final decoded = jsonDecode(rawBlocks);
      if (decoded is List) timeBlocks = decoded;
    }
    return <String, dynamic>{
      'intention': _dailyIntentions[dateKey] ?? '',
      'reflection': _dailyReflections[dateKey] ?? '',
      'plannedTaskIds': (_dailyPlans[dateKey] ?? const <String>[]).toList(),
      'timeBlocks': timeBlocks,
    };
  }

  @override
  Future<void> saveDailyPlan(String dateKey, Map<String, dynamic> plan) async {
    if (dailySaveError != null) {
      final error = dailySaveError!;
      dailySaveError = null;
      throw error;
    }
    _dailyPlanDocuments[dateKey] = Map<String, dynamic>.from(plan);
    // Keep the legacy maps in sync so existing tests and fixtures still see
    // the same data through either API.
    _dailyIntentions[dateKey] = plan['intention'] as String? ?? '';
    _dailyReflections[dateKey] = plan['reflection'] as String? ?? '';
    _dailyPlans[dateKey] =
        (plan['plannedTaskIds'] as List?)?.whereType<String>().toList() ??
        <String>[];
    _dailyTimeBlocks[dateKey] = jsonEncode(plan['timeBlocks'] ?? const []);
  }

  @override
  Future<List<FinanceCategoryModel>> loadFinanceCategories() async =>
      _financeCategories;

  @override
  Future<void> saveFinanceCategories(
    List<FinanceCategoryModel> categories,
  ) async {
    if (financeCategorySaveError != null) {
      final error = financeCategorySaveError!;
      financeCategorySaveError = null;
      throw error;
    }
    _financeCategories = List<FinanceCategoryModel>.from(categories);
  }

  @override
  Future<List<MonthlyBudget>> loadMonthlyBudgets() async => _monthlyBudgets;

  @override
  Future<void> saveMonthlyBudgets(List<MonthlyBudget> budgets) async {
    if (financeBudgetSaveError != null) {
      final error = financeBudgetSaveError!;
      financeBudgetSaveError = null;
      throw error;
    }
    _monthlyBudgets = List<MonthlyBudget>.from(budgets);
  }

  @override
  Future<List<FinanceAsset>> loadFinanceAssets() async => _financeAssets;

  @override
  Future<void> saveFinanceAssets(List<FinanceAsset> assets) async {
    if (financeAssetSaveError != null) {
      final error = financeAssetSaveError!;
      financeAssetSaveError = null;
      throw error;
    }
    _financeAssets = List<FinanceAsset>.from(assets);
  }

  @override
  Future<PatrimonySnapshot?> loadPatrimonySnapshot() async =>
      _patrimonySnapshot;

  @override
  Future<void> savePatrimonySnapshot(PatrimonySnapshot snapshot) async {
    if (patrimonySaveError != null) {
      final error = patrimonySaveError!;
      patrimonySaveError = null;
      throw error;
    }
    _patrimonySnapshot = snapshot;
  }

  @override
  Future<List<RecurringTransaction>> loadRecurringTransactions() async =>
      _recurringTransactions;

  @override
  Future<void> saveRecurringTransactions(
    List<RecurringTransaction> recurring,
  ) async {
    if (financeRecurringSaveError != null) {
      final error = financeRecurringSaveError!;
      financeRecurringSaveError = null;
      throw error;
    }
    _recurringTransactions = List<RecurringTransaction>.from(recurring);
  }

  @override
  Future<List<Event>> loadEvents() async => _events;

  @override
  Future<void> saveEvents(List<Event> events) async {
    if (eventsSaveError != null) {
      final error = eventsSaveError!;
      eventsSaveError = null;
      throw error;
    }
    _events = List<Event>.from(events);
  }

  @override
  Future<List<EventTypeConfig>> loadEventTypeConfigs() async =>
      _eventTypeConfigs;

  @override
  Future<void> saveEventTypeConfigs(List<EventTypeConfig> configs) async {
    if (eventTypeConfigSaveError != null) {
      final error = eventTypeConfigSaveError!;
      eventTypeConfigSaveError = null;
      throw error;
    }
    _eventTypeConfigs = List<EventTypeConfig>.from(configs);
  }

  @override
  Future<List<Trip>> loadTrips() async => _trips;

  @override
  Future<void> saveTrips(List<Trip> trips) async {
    if (tripSaveError != null) throw tripSaveError!;
    _trips = List<Trip>.from(trips);
  }

  @override
  Future<List<MediaItem>> loadMediaItems() async => _mediaItems;

  @override
  Future<void> saveMediaItems(List<MediaItem> items) async {
    if (mediaSaveError != null) throw mediaSaveError!;
    _mediaItems = List<MediaItem>.from(items);
  }

  @override
  Future<List<Book>> loadBooks() async => _books;

  @override
  Future<void> saveBooks(List<Book> items) async {
    if (bookSaveError != null) throw bookSaveError!;
    _books = List<Book>.from(items);
  }

  @override
  Future<List<ParkingRecord>> loadParkingRecords() async => _parkingRecords;

  @override
  Future<void> saveParkingRecords(List<ParkingRecord> records) async {
    if (parkingSaveError != null) throw parkingSaveError!;
    _parkingRecords = List<ParkingRecord>.from(records);
  }

  @override
  Future<List<Medication>> loadMedications() async => _medications;

  @override
  Future<void> saveMedications(List<Medication> items) async {
    if (medicationSaveError != null) throw medicationSaveError!;
    _medications = List<Medication>.from(items);
  }

  @override
  Future<List<GymEntry>> loadGymEntries() async => _gymEntries;

  @override
  Future<void> saveGymEntries(List<GymEntry> items) async {
    if (gymSaveError != null) throw gymSaveError!;
    _gymEntries = List<GymEntry>.from(items);
  }

  @override
  Future<void> emptyTrash() async {
    _trashTasks = [];
    _trashProjects = [];
    _trashNotes = [];
    _trashGoals = [];
    await onTrashChanged?.call();
  }

  @override
  Future<void> clearAll() async {
    _tasks = [];
    _projects = [];
    _notes = [];
    _goals = [];
    _events = [];
    _eventTypeConfigs = [];
    _tags = [];
    _trashTasks = [];
    _trashProjects = [];
    _trashNotes = [];
    _trashGoals = [];
    _archivedTasks = [];
    _notebookInfos = [];
    _diaryEntries = [];
    _financeTransactions = [];
    _financeCategories = [];
    _monthlyBudgets = [];
    _recurringTransactions = [];
    _financeAssets = [];
    _patrimonySnapshot = null;
    _dailyIntentions = {};
    _dailyReflections = {};
    _dailyPlans = {};
    _dailyTimeBlocks = {};
    _dailyPlanDocuments.clear();
    _trips = [];
    _mediaItems = [];
    _gameItems = [];
    _books = [];
    _parkingRecords = [];
    _medications = [];
    _gymEntries = [];
    await onTrashChanged?.call();
  }
}
