// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/trash_provider.dart';

import '../helpers/mock_storage_service.dart';

/// Counts the full trash bundle reads so a test can tell a purge that only
/// cleaned up after itself from a second, avoidable load.
class _CountingTrashStorage extends MockStorageService {
  int bundleLoads = 0;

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
    bundleLoads++;
    return super.loadTrashBundle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'registered trash provider refreshes after storage trash changes',
    () async {
      final storage = MockStorageService();
      final provider = TrashProvider(storage: storage);
      addTearDown(provider.dispose);
      provider.register();
      await provider.loadTrash();

      final now = DateTime.now();
      final task = Task(
        id: 'trash-test-task',
        title: 'Freshly deleted task',
        createdAt: now,
        updatedAt: now,
      );
      await storage.saveTrashTasks([task]);

      expect(provider.items, hasLength(1));
      expect(provider.items.single.title, 'Freshly deleted task');
    },
  );

  test('skips the expired purge after a large forward clock jump', () async {
    final storage = MockStorageService();
    final now = DateTime.now();
    final old = now.subtract(
      const Duration(days: TrashProvider.retentionDays + 1),
    );
    await storage.saveTrashTasks([
      Task(id: 'old-task', title: 'Old', createdAt: old, updatedAt: old),
      Task(id: 'new-task', title: 'New', createdAt: now, updatedAt: now),
    ]);
    final provider = TrashProvider(
      storage: storage,
      forwardClockJump: () =>
          const Duration(days: TrashProvider.retentionDays + 2),
    );
    addTearDown(provider.dispose);

    await provider.loadTrash();

    expect(provider.items.map((item) => item.id), ['old-task', 'new-task']);
    expect((await storage.loadTrashTasks()).map((task) => task.id), [
      'old-task',
      'new-task',
    ]);
  });

  test(
    'projects use deletedAt instead of their last edit time for retention',
    () async {
      final storage = MockStorageService();
      final now = DateTime.now();
      final old = now.subtract(
        const Duration(days: TrashProvider.retentionDays + 1),
      );
      await storage.saveTrashProjects([
        Project(
          id: 'old-project',
          title: 'Old project',
          createdAt: old,
          updatedAt: old,
          deletedAt: now,
        ),
      ]);
      final provider = TrashProvider(storage: storage);
      addTearDown(provider.dispose);

      await provider.loadTrash();

      expect(provider.items.map((item) => item.id), ['old-project']);
      expect((await storage.loadTrashProjects()).map((project) => project.id), [
        'old-project',
      ]);
    },
  );

  test(
    'purges normally when the clock jump is inside the retention window',
    () async {
      final storage = MockStorageService();
      final now = DateTime.now();
      final old = now.subtract(
        const Duration(days: TrashProvider.retentionDays + 1),
      );
      await storage.saveTrashTasks([
        Task(id: 'old-task', title: 'Old', createdAt: old, updatedAt: old),
      ]);
      final provider = TrashProvider(
        storage: storage,
        forwardClockJump: () =>
            const Duration(days: TrashProvider.retentionDays - 1),
      );
      addTearDown(provider.dispose);

      await provider.loadTrash();

      expect(provider.items, isEmpty);
    },
  );

  test('empty all runs the permanent-delete callback for every item', () async {
    final storage = MockStorageService();
    final provider = TrashProvider(storage: storage);
    addTearDown(provider.dispose);
    final now = DateTime.now();
    await storage.saveTrashTasks([
      Task(id: 'empty-task', title: 'Task', createdAt: now, updatedAt: now),
    ]);
    await storage.saveTrashNotes([
      Note(id: 'empty-note', title: 'Note', createdAt: now, updatedAt: now),
    ]);
    await provider.loadTrash();

    final deleted = <String>[];
    provider.onPermanentDelete = (type, id) async {
      deleted.add(id);
      await storage.deleteTrashDocument(id);
    };

    await provider.emptyAll();

    expect(deleted, containsAll(['empty-task', 'empty-note']));
    expect(provider.items, isEmpty);
  });

  test('a single bundle read returns trashed notes too', () async {
    final storage = MockStorageService();
    final provider = TrashProvider(storage: storage);
    addTearDown(provider.dispose);
    final now = DateTime.now();
    await storage.saveTrashTasks([
      Task(id: 'trash-task', title: 'Task', createdAt: now, updatedAt: now),
    ]);
    await storage.saveTrashNotes([
      Note(id: 'trash-note', title: 'Note', createdAt: now, updatedAt: now),
    ]);

    await provider.loadTrash();

    expect(provider.items, hasLength(2));
    expect(
      provider.items.map((item) => item.type),
      containsAll([TrashItemType.task, TrashItemType.note]),
    );
  });

  test('loadTrash purges items older than the retention window', () async {
    final storage = MockStorageService();
    final now = DateTime.now();
    final old = now.subtract(
      const Duration(days: TrashProvider.retentionDays + 1),
    );
    await storage.saveTrashTasks([
      Task(id: 'old-task', title: 'Old', createdAt: old, updatedAt: old),
      Task(id: 'new-task', title: 'New', createdAt: now, updatedAt: now),
    ]);
    final provider = TrashProvider(storage: storage);
    addTearDown(provider.dispose);

    await provider.loadTrash();

    expect(provider.items.map((item) => item.id), ['new-task']);
    expect((await storage.loadTrashTasks()).map((task) => task.id), [
      'new-task',
    ]);
  });

  test('purge completes with the storage listener registered', () async {
    final storage = MockStorageService();
    final old = DateTime.now().subtract(
      const Duration(days: TrashProvider.retentionDays + 1),
    );
    await storage.saveTrashTasks([
      Task(
        id: 'expired-task',
        title: 'Expired',
        createdAt: old,
        updatedAt: old,
      ),
    ]);
    final provider = TrashProvider(storage: storage);
    provider.register();
    addTearDown(provider.dispose);

    await provider.loadTrash().timeout(const Duration(seconds: 2));

    expect(provider.items, isEmpty);
    expect(await storage.loadTrashTasks(), isEmpty);
  });

  test('emptying trash keeps an attachment used by a live note', () async {
    final storage = MockStorageService();
    final path = await storage.saveAttachment('document.pdf', [1, 2, 3]);
    final now = DateTime.now();
    final note = Note(
      id: 'trash-note',
      title: 'Deleted but duplicated',
      attachments: [
        NoteAttachment(
          id: 'attachment',
          fileName: 'document.pdf',
          path: path,
          size: 3,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );
    await storage.saveTrashNotes([note]);
    final provider = TrashProvider(
      storage: storage,
      referencedAttachmentPaths: () => {path},
    );
    addTearDown(provider.dispose);
    await provider.loadTrash();

    await provider.emptyAll();

    expect(await storage.loadAttachment(path), isNotNull);
  });

  test('emptying trash without known references keeps the bytes', () async {
    final storage = MockStorageService();
    final path = await storage.saveAttachment('document.pdf', [1, 2, 3]);
    final now = DateTime.now();
    await storage.saveTrashNotes([
      Note(
        id: 'trash-note',
        title: 'Deleted',
        attachments: [
          NoteAttachment(
            id: 'attachment',
            fileName: 'document.pdf',
            path: path,
            size: 3,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final provider = TrashProvider(storage: storage);
    addTearDown(provider.dispose);
    await provider.loadTrash();

    await provider.emptyAll();

    expect(await storage.loadAttachment(path), isNotNull);
  });

  test(
    'purging expired items does not schedule another full trash load',
    () async {
      final storage = _CountingTrashStorage();
      final now = DateTime.now();
      final old = now.subtract(
        const Duration(days: TrashProvider.retentionDays + 1),
      );
      await storage.saveTrashTasks([
        Task(id: 'old-task', title: 'Old', createdAt: old, updatedAt: old),
        Task(id: 'new-task', title: 'New', createdAt: now, updatedAt: now),
      ]);
      final provider = TrashProvider(storage: storage);
      addTearDown(provider.dispose);
      provider.register();

      await provider.loadTrash().timeout(const Duration(seconds: 2));

      expect(provider.items.map((item) => item.id), ['new-task']);
      expect(storage.bundleLoads, 1);
    },
  );

  test('a delete from outside the purge still refreshes the list', () async {
    final storage = _CountingTrashStorage();
    final now = DateTime.now();
    final old = now.subtract(
      const Duration(days: TrashProvider.retentionDays + 1),
    );
    await storage.saveTrashTasks([
      Task(id: 'old-task', title: 'Old', createdAt: old, updatedAt: old),
      Task(id: 'other-task', title: 'Other', createdAt: now, updatedAt: now),
      Task(id: 'new-task', title: 'New', createdAt: now, updatedAt: now),
    ]);
    final provider = TrashProvider(storage: storage);
    addTearDown(provider.dispose);
    provider.register();
    provider.onPermanentDelete = (type, id) async {
      await storage.deleteTrashDocument(id);
      // Another surface permanently deletes a live trash item mid-purge.
      await storage.deleteTrashDocument('other-task');
    };

    await provider.loadTrash().timeout(const Duration(seconds: 2));

    expect(provider.items.map((item) => item.id), ['new-task']);
    expect(storage.bundleLoads, 2);
  });
}
