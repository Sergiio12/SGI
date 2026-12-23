// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../models/diary_entry.dart';
import '../../models/event.dart';
import '../../models/event_type_config.dart';
import '../../models/finance_asset.dart';
import '../../models/finance_category_model.dart';
import '../../models/finance_transaction.dart';
import '../../models/monthly_budget.dart';
import '../../models/patrimony_snapshot.dart';
import '../../models/goal.dart';
import '../../models/note.dart';
import '../../models/notebook_info.dart';
import '../../models/project.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../models/book.dart';
import '../../models/game_item.dart';
import '../../models/gym_entry.dart';
import '../../models/media_item.dart';
import '../../models/medication.dart';
import '../../models/parking_record.dart';
import '../../models/recurring_transaction.dart';
import '../../models/trip.dart';

class AttachmentTooLargeException implements Exception {
  const AttachmentTooLargeException(this.maxBytes);

  final int maxBytes;

  @override
  String toString() => 'Attachment exceeds the $maxBytes byte limit.';
}

/// The attachment total is bounded below the backup archive budget, so a user
/// can always produce a recoverable backup.
class AttachmentStorageLimitException implements Exception {
  const AttachmentStorageLimitException(this.maxBytes);

  final int maxBytes;

  @override
  String toString() => 'Attachments exceed the $maxBytes byte total.';
}

abstract class IStorageService {
  /// Attachments larger than this are rejected before being read into memory.
  static const int maxAttachmentBytes = 64 * 1024 * 1024;

  /// Total attachment bytes per store. Kept below the 128 MiB portable ZIP
  /// budget so the app cannot accept data it is unable to back up.
  static const int maxTotalAttachmentBytes = 96 * 1024 * 1024;

  /// Whole encrypted store budget (documents, attachments, metadata and
  /// trash). The backup also carries the integrity manifest, so this leaves
  /// room inside the 128 MiB expanded ZIP limit.
  static const int maxStoreBytesForBackup = 104 * 1024 * 1024;

  /// Larger attachments can still be shared, but are not decoded in-app.
  static const int maxAttachmentPreviewBytes = 32 * 1024 * 1024;

  Future<void> init();
  Future<void> Function()? onTrashChanged;

  /// Attachments are stored with authenticated encryption inside app storage.
  Future<String> saveAttachment(String fileName, List<int> bytes);

  /// Streams a file from disk into encrypted storage without buffering it.
  Future<String> saveAttachmentFromFile(String fileName, String sourcePath);
  Future<List<int>?> loadAttachment(String securePath);
  Future<List<int>?> loadAttachmentPreview(String securePath);

  /// Decrypts an attachment directly to a temporary file for external viewing,
  /// without buffering the whole attachment in memory.
  Future<void> decryptAttachmentToFile(
    String securePath,
    String destinationPath,
  );

  Future<void> deleteAttachment(String securePath);

  Future<List<Task>> loadTasks();
  Future<void> saveTasks(List<Task> tasks);
  Future<List<Project>> loadProjects();
  Future<void> saveProjects(List<Project> projects);

  /// Persists a newly created project and all of its initial tasks as one
  /// recoverable unit. Implementations must not expose a partial bundle.
  Future<void> saveProjectBundleAtomically(Project project, List<Task> tasks);
  Future<List<Note>> loadNotes();
  Future<void> saveNotes(List<Note> notes);
  Future<List<NotebookInfo>> loadNotebooks();
  Future<void> saveNotebooks(List<NotebookInfo> notebooks);
  Future<List<Goal>> loadGoals();
  Future<void> saveGoals(List<Goal> goals);
  Future<List<Tag>> loadTags();
  Future<void> saveTags(List<Tag> tags);

  Future<List<Task>> loadTrashTasks();
  Future<void> saveTrashTasks(List<Task> tasks);
  Future<List<Project>> loadTrashProjects();
  Future<void> saveTrashProjects(List<Project> projects);
  Future<List<Note>> loadTrashNotes();
  Future<void> saveTrashNotes(List<Note> notes);
  Future<List<Goal>> loadTrashGoals();
  Future<void> saveTrashGoals(List<Goal> goals);
  Future<List<FinanceTransaction>> loadTrashFinanceTransactions();
  Future<void> saveTrashFinanceTransactions(
    List<FinanceTransaction> transactions,
  );
  Future<List<Book>> loadTrashBooks();
  Future<void> saveTrashBooks(List<Book> books);
  Future<List<MediaItem>> loadTrashMediaItems();
  Future<void> saveTrashMediaItems(List<MediaItem> items);
  Future<List<GameItem>> loadTrashGameItems();
  Future<void> saveTrashGameItems(List<GameItem> items);
  Future<List<DiaryEntry>> loadTrashDiaryEntries();
  Future<void> saveTrashDiaryEntries(List<DiaryEntry> entries);

  /// Reads the trash once for every type the trash screen shows.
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
  loadTrashBundle();

  /// Restores one encrypted trash document to the active documents namespace.
  /// Implementations must retain the trash copy until the active document and
  /// its index entry have been committed.
  Future<void> restoreDocumentFromTrash(
    String id, {
    required String expectedType,
  });

  /// Permanently removes one trash document without rewriting the rest.
  Future<void> deleteTrashDocument(String id);

  /// Removes one active document and its index entry. Used only to undo a
  /// generated recurrence that was written just before its rollback.
  Future<void> deleteActiveDocument(String id);

  Future<Map<String, String>> loadDailyIntentions();
  Future<Map<String, String>> loadDailyReflections();
  Future<Map<String, List<String>>> loadDailyPlans();
  Future<Map<String, String>> loadDailyTimeBlocks();

  /// One day of the planner, stored on its own. Returns null when the day has
  /// never been written. The map contains `intention`, `reflection`,
  /// `plannedTaskIds` and `timeBlocks`.
  Future<Map<String, dynamic>?> loadDailyPlan(String dateKey);
  Future<void> saveDailyPlan(String dateKey, Map<String, dynamic> plan);

  Future<List<DiaryEntry>> loadDiaryEntries();
  Future<void> saveDiaryEntries(List<DiaryEntry> entries);

  Future<List<FinanceTransaction>> loadFinanceTransactions();
  Future<void> saveFinanceTransactions(List<FinanceTransaction> transactions);

  Future<List<FinanceCategoryModel>> loadFinanceCategories();
  Future<void> saveFinanceCategories(List<FinanceCategoryModel> categories);

  Future<List<MonthlyBudget>> loadMonthlyBudgets();
  Future<void> saveMonthlyBudgets(List<MonthlyBudget> budgets);

  Future<List<FinanceAsset>> loadFinanceAssets();
  Future<void> saveFinanceAssets(List<FinanceAsset> assets);

  Future<PatrimonySnapshot?> loadPatrimonySnapshot();
  Future<void> savePatrimonySnapshot(PatrimonySnapshot snapshot);

  Future<List<RecurringTransaction>> loadRecurringTransactions();
  Future<void> saveRecurringTransactions(List<RecurringTransaction> recurring);

  Future<List<Event>> loadEvents();
  Future<void> saveEvents(List<Event> events);

  Future<List<EventTypeConfig>> loadEventTypeConfigs();
  Future<void> saveEventTypeConfigs(List<EventTypeConfig> configs);

  Future<List<Trip>> loadTrips();
  Future<void> saveTrips(List<Trip> trips);

  Future<List<ParkingRecord>> loadParkingRecords();
  Future<void> saveParkingRecords(List<ParkingRecord> records);

  Future<List<MediaItem>> loadMediaItems();
  Future<void> saveMediaItems(List<MediaItem> items);

  Future<List<GameItem>> loadGameItems();
  Future<void> saveGameItems(List<GameItem> items);

  Future<List<Book>> loadBooks();
  Future<void> saveBooks(List<Book> items);

  Future<List<Medication>> loadMedications();
  Future<void> saveMedications(List<Medication> items);

  Future<List<GymEntry>> loadGymEntries();
  Future<void> saveGymEntries(List<GymEntry> items);

  Future<void> emptyTrash();
  Future<void> clearAll();
}
