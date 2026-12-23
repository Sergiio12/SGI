// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/event_type_config.dart';
import 'package:second_brain/models/notebook_info.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/document_envelope.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/storage_config.dart';
import 'package:second_brain/services/storage/storage_recovery_exception.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';

import '../helpers/memory_secure_value_store.dart';

class _NoopBackupManager extends BackupManager {
  _NoopBackupManager(super.engine);

  @override
  Future<String> createInternalBackup({bool force = false}) async => '';
}

class _CountingBackupManager extends BackupManager {
  _CountingBackupManager(super.engine);

  int calls = 0;

  @override
  Future<String> createInternalBackup({bool force = false}) async {
    calls++;
    return '';
  }
}

class _BlockingTrashWriteEngine extends StorageEngine {
  _BlockingTrashWriteEngine({required super.cipher});

  final trashWriteStarted = Completer<void>();
  final releaseTrashWrite = Completer<void>();
  String? blockedId;

  @override
  Future<void> saveTrashDocument(DocumentEnvelope envelope) async {
    if (envelope.id == blockedId && !trashWriteStarted.isCompleted) {
      trashWriteStarted.complete();
      await releaseTrashWrite.future;
    }
    await super.saveTrashDocument(envelope);
  }
}

class _FaultInjectingStorageEngine extends StorageEngine {
  _FaultInjectingStorageEngine({required super.cipher});

  int? failOnTaskWriteNumber;
  int _taskWriteCount = 0;
  int get taskWriteCount => _taskWriteCount;
  int _tagWriteCount = 0;
  int get tagWriteCount => _tagWriteCount;
  bool failDocumentDeletes = false;
  bool failCommitJournalWrite = false;

  @override
  Future<void> writeString(String relativePath, String content) async {
    if (failCommitJournalWrite &&
        relativePath ==
            '${StorageConfig.tempDir}/project_bundle_transaction.json' &&
        content.contains('"state":"committed"')) {
      throw FileSystemException('Simulated commit marker failure.');
    }
    await super.writeString(relativePath, content);
  }

  @override
  Future<bool> saveDocument(DocumentEnvelope envelope) async {
    if (envelope.type == 'task') {
      _taskWriteCount++;
      if (_taskWriteCount == failOnTaskWriteNumber) {
        throw FileSystemException('Simulated task document write failure.');
      }
    } else if (envelope.type == 'tag') {
      _tagWriteCount++;
    }
    return super.saveDocument(envelope);
  }

  @override
  Future<bool> deleteDocument(String id) async {
    if (failDocumentDeletes) return false;
    return super.deleteDocument(id);
  }
}

void main() {
  late Directory tempDir;
  late MemorySecureValueStore secureStore;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_storage_test_');
    secureStore = MemorySecureValueStore();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<FileStorageService> makeService({StorageEngine? engine}) async {
    final storageEngine =
        engine ??
        StorageEngine(cipher: SecureDataCipher(secureStore: secureStore));
    await storageEngine.init(rootPath: tempDir.path);
    final service = FileStorageService(
      engine: storageEngine,
      backupManager: _NoopBackupManager(storageEngine),
    );
    await service.init();
    addTearDown(service.flushIndex);
    return service;
  }

  test('a parking photo is not pruned while its record exists', () async {
    final service = await makeService();
    const relative = '${StorageConfig.attachmentsDir}/parking-photo.jpg';
    await service.engine.writeString(relative, 'photo bytes');
    await service.saveParkingRecords([
      ParkingRecord(
        id: 'parking-1',
        latitude: 40.4,
        longitude: -3.7,
        address: 'A1',
        parkedAt: DateTime(2026, 11, 15),
        photoUrl: 'secure:parking-photo.jpg',
        createdAt: DateTime(2026, 11, 15),
        updatedAt: DateTime(2026, 11, 15),
      ),
    ]);

    final removed = await service.pruneUnreferencedAttachments();

    expect(removed, 0);
    expect(await service.engine.exists(relative), isTrue);
  });

  test(
    'old daily plan files are pruned without touching recent days',
    () async {
      final service = await makeService();
      await service.engine.writeString(
        '${StorageConfig.metadataDir}/daily_plans/2020-01-01.json',
        '{}',
      );
      await service.engine.writeString(
        '${StorageConfig.metadataDir}/daily_plans/2026-11-15.json',
        '{}',
      );
      // Simulate the next day's maintenance pass.
      await File(
        '${tempDir.path}/${StorageConfig.metadataDir}/daily_plans_pruned_at',
      ).delete();

      final restarted = await makeService(
        engine: StorageEngine(
          cipher: SecureDataCipher(secureStore: secureStore),
        ),
      );
      expect(
        await restarted.engine.exists(
          '${StorageConfig.metadataDir}/daily_plans/2020-01-01.json',
        ),
        isFalse,
      );
      expect(
        await restarted.engine.exists(
          '${StorageConfig.metadataDir}/daily_plans/2026-11-15.json',
        ),
        isTrue,
      );
    },
  );

  test(
    'daily plans migrate from the legacy maps to one file per day',
    () async {
      final service = await makeService();
      const key = '2026-11-15';
      final now = DateTime.utc(2026, 11, 15);
      await service.engine.saveDocument(
        DocumentEnvelope(
          id: 'daily_intentions',
          type: 'daily_planner',
          createdAt: now,
          updatedAt: now,
          data: {key: 'Focus'},
        ),
      );
      await service.engine.saveDocument(
        DocumentEnvelope(
          id: 'daily_plans',
          type: 'daily_planner',
          createdAt: now,
          updatedAt: now,
          data: {
            key: ['task-1'],
          },
        ),
      );

      final plan = await service.loadDailyPlan(key);

      expect(plan?['intention'], 'Focus');
      expect(plan?['plannedTaskIds'], ['task-1']);
      expect(
        await File(
          '${tempDir.path}/${StorageConfig.metadataDir}/daily_plans/$key.json',
        ).exists(),
        isTrue,
      );
    },
  );

  test(
    'trash restore commits the active document before purging trash',
    () async {
      final service = await makeService();
      final now = DateTime.utc(2026, 10, 6);
      final task = Task(
        id: 'restore-task',
        title: 'Keep me recoverable',
        createdAt: now,
        updatedAt: now,
      );

      await service.saveTasks([task]);
      await service.saveTrashTasks([task.copyWith()]);
      expect(await service.loadTasks(), isEmpty);
      expect(
        (await service.loadTrashTasks()).single.title,
        'Keep me recoverable',
      );

      await service.restoreDocumentFromTrash(task.id, expectedType: 'task');

      expect((await service.loadTasks()).single.title, 'Keep me recoverable');
      expect(await service.loadTrashTasks(), isEmpty);
    },
  );

  test('trash index keeps each item type after the cache resets', () async {
    final service = await makeService();
    final now = DateTime.utc(2026, 10, 6);
    final task = Task(
      id: 'trash-index-task',
      title: 'Task in trash',
      createdAt: now,
      updatedAt: now,
    );
    final goal = Goal(
      id: 'trash-index-goal',
      title: 'Goal in trash',
      createdAt: now,
      updatedAt: now,
    );
    await service.saveTasks([task]);
    await service.saveTrashTasks([task.copyWith()]);
    await service.reloadIndex();

    // Saving another type first must not relabel the task already in trash.
    await service.saveTrashGoals([goal.copyWith()]);

    final tasks = await service.loadTrashTasks();
    expect(tasks.map((item) => item.id), contains('trash-index-task'));
    await service.restoreDocumentFromTrash(
      'trash-index-task',
      expectedType: 'task',
    );
    expect((await service.loadTasks()).single.id, 'trash-index-task');
  });

  test(
    'a very long notebook name still saves without exceeding the filename limit',
    () async {
      final service = await makeService();
      final name = 'a' * 300;

      await service.saveNotebooks([
        NotebookInfo(name: name, colorHex: '8B5CF6'),
      ]);

      final loaded = await service.loadNotebooks();
      expect(loaded.single.name, name);
    },
  );

  test(
    'a duplicate trash copy with the same timestamp does not undo a restore',
    () async {
      final service = await makeService();
      final now = DateTime.utc(2026, 10, 6);
      final task = Task(
        id: 'restored-tie',
        title: 'Restored copy',
        createdAt: now,
        updatedAt: now,
      );
      await service.saveTasks([task]);
      // Simulate a crash after the active copy was written by a restore and
      // before the trash copy was deleted: both files carry the same stamp.
      await service.engine.saveTrashDocument(
        DocumentEnvelope(
          id: task.id,
          type: 'task',
          createdAt: task.createdAt,
          updatedAt: task.updatedAt,
          data: task.toJson(),
        ),
      );

      await service.init();

      expect((await service.loadTasks()).single.id, task.id);
      expect(await service.loadTrashTasks(), isEmpty);
    },
  );

  test('pruning with provider paths keeps their attachments', () async {
    final service = await makeService();
    final securePath = await service.saveAttachment('photo.png', [1, 2, 3]);

    final removed = await service.pruneUnreferencedAttachments(
      liveReferencedPaths: {securePath},
    );

    expect(removed, 0);
    expect(await service.loadAttachment(securePath), isNotNull);
  });

  test('pruning skips attachments created after the launch cutoff', () async {
    final service = await makeService();
    final securePath = await service.saveAttachment('new.png', [1, 2, 3]);

    expect(
      await service.pruneUnreferencedAttachments(
        createdBefore: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      0,
    );
    expect(await service.loadAttachment(securePath), isNotNull);

    expect(
      await service.pruneUnreferencedAttachments(
        createdBefore: DateTime.now().add(const Duration(minutes: 1)),
      ),
      1,
    );
    expect(await service.loadAttachment(securePath), isNull);
  });

  test(
    'pruning attachments after documents are cleared frees the bytes',
    () async {
      final service = await makeService();
      final securePath = await service.saveAttachment('photo.png', [1, 2, 3]);
      expect(await service.loadAttachment(securePath), isNotNull);

      await service.engine.clearDirectory(StorageConfig.documentsDir);
      expect(await service.pruneUnreferencedAttachments(), 1);
      expect(await service.loadAttachment(securePath), isNull);
    },
  );

  test('moving to trash writes only the trash namespace', () async {
    final engine = _FaultInjectingStorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    final service = await makeService(engine: engine);
    final now = DateTime.utc(2026, 10, 6);
    final task = Task(
      id: 'trash-direct',
      title: 'Move me once',
      createdAt: now,
      updatedAt: now,
    );

    await service.saveTasks([task]);
    final writesBeforeTrash = engine.taskWriteCount;
    await service.saveTrashTasks([task.copyWith()]);

    expect(engine.taskWriteCount, writesBeforeTrash);
    expect(await service.loadTasks(), isEmpty);
    expect((await service.loadTrashTasks()).single.id, 'trash-direct');
  });

  test(
    'saving one trash item does not delete another caller\'s item',
    () async {
      final service = await makeService();
      final now = DateTime.utc(2026, 10, 6);
      final first = Task(
        id: 'trash-first',
        title: 'First',
        createdAt: now,
        updatedAt: now,
      );
      final second = Task(
        id: 'trash-second',
        title: 'Second',
        createdAt: now,
        updatedAt: now,
      );

      await service.saveTrashTasks([first.copyWith()]);
      await service.saveTrashTasks([second.copyWith()]);

      expect((await service.loadTrashTasks()).map((task) => task.id), [
        'trash-first',
        'trash-second',
      ]);
    },
  );

  test('a permanent delete waits for an in-flight trash save', () async {
    final engine = _BlockingTrashWriteEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    final service = await makeService(engine: engine);
    final now = DateTime.utc(2026, 10, 6);
    final first = Task(
      id: 'race-a',
      title: 'A',
      createdAt: now,
      updatedAt: now,
    );
    final second = Task(
      id: 'race-b',
      title: 'B',
      createdAt: now,
      updatedAt: now,
    );
    await service.saveTrashTasks([first, second]);

    engine.blockedId = first.id;
    final saving = service.saveTrashTasks([
      Task(
        id: first.id,
        title: 'A edited',
        createdAt: now,
        updatedAt: now.add(const Duration(minutes: 1)),
      ),
      second,
    ]);
    await engine.trashWriteStarted.future;
    final deleting = service.deleteTrashDocument(first.id);

    engine.releaseTrashWrite.complete();
    await saving;
    await deleting;

    // Without the trash queue the save resumed after the delete and wrote the
    // permanently deleted item back.
    expect((await service.loadTrashTasks()).map((task) => task.id), ['race-b']);
  });

  test('deleting one trash document leaves the rest untouched', () async {
    final service = await makeService();
    final now = DateTime.utc(2026, 10, 6);
    final first = Task(
      id: 'trash-one',
      title: 'First',
      createdAt: now,
      updatedAt: now,
    );
    final second = Task(
      id: 'trash-two',
      title: 'Second',
      createdAt: now,
      updatedAt: now,
    );

    await service.saveTasks([first, second]);
    await service.saveTrashTasks([first.copyWith(), second.copyWith()]);
    await service.deleteTrashDocument(first.id);

    expect(await service.loadTasks(), isEmpty);
    expect((await service.loadTrashTasks()).map((task) => task.id), [
      'trash-two',
    ]);
  });

  test('startup keeps the trash copy when a move was interrupted', () async {
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    final service = await makeService(engine: engine);
    final now = DateTime.utc(2026, 10, 6);
    final task = Task(
      id: 'interrupted-move',
      title: 'Only once',
      createdAt: now,
      updatedAt: now,
    );

    await service.saveTasks([task]);
    await engine.saveTrashDocument(
      DocumentEnvelope(
        id: task.id,
        type: 'task',
        createdAt: task.createdAt,
        // Moving to trash stamps a newer updatedAt in the real providers.
        updatedAt: task.updatedAt.add(const Duration(seconds: 1)),
        data: task.toJson(),
      ),
    );

    final reloaded = await makeService();
    expect(await reloaded.loadTasks(), isEmpty);
    expect((await reloaded.loadTrashTasks()).single.id, task.id);
  });

  test(
    'daily backup waits for the caller to finish settings migration',
    () async {
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await engine.init(rootPath: tempDir.path);
      final backupManager = _CountingBackupManager(engine);
      final service = FileStorageService(
        engine: engine,
        backupManager: backupManager,
      );

      await service.init();
      expect(backupManager.calls, 0);

      await service.createDailyInternalBackup();
      expect(backupManager.calls, 1);
    },
  );

  group('FileStorageService - encrypted attachments', () {
    test(
      'attachments are opaque at rest and readable only through the service',
      () async {
        final service = await makeService();
        final original = [0x89, 0x50, 0x4e, 0x47, 0x00, 0x01, 0x02];

        final reference = await service.saveAttachment('photo.png', original);

        expect(reference, startsWith('secure:'));
        expect(reference, isNot(contains('photo.png')));
        final fileName = reference.substring('secure:'.length);
        final stored = await File(
          '${tempDir.path}/${StorageConfig.attachmentsDir}/$fileName',
        ).readAsBytes();
        expect(
          utf8.decode(stored, allowMalformed: true),
          isNot(contains('photo.png')),
        );
        expect(stored.take(8).toList(), utf8.encode('SGIENC03'));
        expect(await service.loadAttachment(reference), original);

        await service.deleteAttachment(reference);
        expect(await service.loadAttachment(reference), isNull);
      },
    );

    test('decrypts an attachment directly to a destination file', () async {
      final service = await makeService();
      final original = List<int>.generate(70000, (index) => index % 251);
      final reference = await service.saveAttachment('doc.pdf', original);
      final destination = File('${tempDir.path}/restored.pdf');

      await service.decryptAttachmentToFile(reference, destination.path);

      expect(await destination.readAsBytes(), original);
    });
  });

  group('FileStorageService - active and archived tasks coexist', () {
    test('both survive saveTasks across a reload', () async {
      final service = await makeService();
      final now = DateTime.now();
      final active = Task(
        id: 'active-1',
        title: 'Activa',
        createdAt: now,
        updatedAt: now,
      );
      final archived = Task(
        id: 'archived-1',
        title: 'Archivada',
        createdAt: now,
        updatedAt: now,
        isArchived: true,
      );
      await service.saveTasks([active, archived]);

      final reloaded = await makeService();
      final loaded = await reloaded.loadTasks();
      expect(loaded.map((t) => t.id), containsAll(['active-1', 'archived-1']));
      expect(loaded.where((t) => t.isArchived).length, 1);
    });

    test('saveTasks with only active tasks does not erase archived', () async {
      final service = await makeService();
      final now = DateTime.now();
      final active = Task(
        id: 'active-1',
        title: 'Activa',
        createdAt: now,
        updatedAt: now,
      );
      final archived = Task(
        id: 'archived-1',
        title: 'Archivada',
        createdAt: now,
        updatedAt: now,
        isArchived: true,
      );
      await service.saveTasks([active, archived]);
      await service.saveTasks([active]);

      final loaded = await service.loadTasks();
      expect(loaded.map((t) => t.id), containsAll(['active-1', 'archived-1']));
    });
  });

  group('FileStorageService - goals', () {
    test(
      'goals are encrypted documents and reload after service restart',
      () async {
        final service = await makeService();
        final now = DateTime.now();
        final goal = Goal(
          id: 'goal-reading',
          title: 'Read every day',
          description: 'Read for twenty minutes',
          createdAt: now,
          updatedAt: now,
        );

        await service.saveGoals([goal]);

        final envelope = await service.engine.loadDocument(goal.id);
        expect(envelope?.type, 'goal');
        final restarted = await makeService();
        final loaded = await restarted.loadGoals();
        expect(loaded.single.title, goal.title);
        expect(loaded.single.description, goal.description);
      },
    );
  });

  group('FileStorageService - deleteMissing retained for other types', () {
    test('saveProjects still deletes missing projects', () async {
      final service = await makeService();
      final now = DateTime.now();
      final p1 = Project(
        id: 'p1',
        title: 'Proyecto 1',
        createdAt: now,
        updatedAt: now,
      );
      final p2 = Project(
        id: 'p2',
        title: 'Proyecto 2',
        createdAt: now,
        updatedAt: now,
      );
      await service.saveProjects([p1, p2]);
      await service.saveProjects([p2]);

      final loaded = await service.loadProjects();
      expect(loaded.map((p) => p.id), ['p2']);
    });
  });

  group('FileStorageService - atomic project bundles', () {
    Project projectFor(List<Task> tasks, DateTime now) => Project(
      id: 'bundle-project',
      title: 'Bundle project',
      taskIds: tasks.map((task) => task.id).toList(),
      createdAt: now,
      updatedAt: now,
    );

    List<Task> tasksFor(DateTime now) => [
      Task(
        id: 'bundle-task-1',
        title: 'First task',
        projectId: 'bundle-project',
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: 'bundle-task-2',
        title: 'Milestone task',
        projectId: 'bundle-project',
        isMilestone: true,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    test('persists project and all initial tasks for reload', () async {
      final service = await makeService();
      final now = DateTime.now();
      final tasks = tasksFor(now);

      await service.saveProjectBundleAtomically(projectFor(tasks, now), tasks);

      final reopened = await makeService();
      expect((await reopened.loadProjects()).single.title, 'Bundle project');
      final loadedTasks = await reopened.loadTasks();
      expect(
        loadedTasks.map((task) => task.id),
        containsAll(['bundle-task-1', 'bundle-task-2']),
      );
      expect(
        loadedTasks
            .singleWhere((task) => task.id == 'bundle-task-2')
            .isMilestone,
        isTrue,
      );
    });

    test('rolls back every document after a partial write failure', () async {
      final engine = _FaultInjectingStorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      final service = await makeService(engine: engine);
      engine.failOnTaskWriteNumber = 2;
      final now = DateTime.now();
      final tasks = tasksFor(now);

      await expectLater(
        service.saveProjectBundleAtomically(projectFor(tasks, now), tasks),
        throwsA(isA<FileSystemException>()),
      );

      expect(await service.loadProjects(), isEmpty);
      expect(await service.loadTasks(), isEmpty);
      expect(
        await engine.exists(
          '${StorageConfig.tempDir}/project_bundle_transaction.json',
        ),
        isFalse,
      );
    });

    test(
      'rolls back documents when the commit marker cannot be written',
      () async {
        final engine = _FaultInjectingStorageEngine(
          cipher: SecureDataCipher(secureStore: secureStore),
        );
        final service = await makeService(engine: engine);
        engine.failCommitJournalWrite = true;
        final now = DateTime.now();
        final tasks = tasksFor(now);

        await expectLater(
          service.saveProjectBundleAtomically(projectFor(tasks, now), tasks),
          throwsA(isA<FileSystemException>()),
        );

        expect(await service.loadProjects(), isEmpty);
        expect(await service.loadTasks(), isEmpty);
      },
    );

    test(
      'startup rolls back a transaction left by an interrupted rollback',
      () async {
        final engine = _FaultInjectingStorageEngine(
          cipher: SecureDataCipher(secureStore: secureStore),
        );
        final service = await makeService(engine: engine);
        engine
          ..failOnTaskWriteNumber = 2
          ..failDocumentDeletes = true;
        final now = DateTime.now();
        final tasks = tasksFor(now);

        await expectLater(
          service.saveProjectBundleAtomically(projectFor(tasks, now), tasks),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );
        expect(
          await engine.exists(
            '${StorageConfig.tempDir}/project_bundle_transaction.json',
          ),
          isTrue,
        );

        final recovered = await makeService();
        expect(await recovered.loadProjects(), isEmpty);
        expect(await recovered.loadTasks(), isEmpty);
        expect(
          await recovered.engine.exists(
            '${StorageConfig.tempDir}/project_bundle_transaction.json',
          ),
          isFalse,
        );
      },
    );
  });

  group('FileStorageService - unreadable documents', () {
    // A document that cannot be deserialized (a hand-edited backup, a file
    // written by a newer schema, a truncated write...) used to abort the whole
    // load. The provider then never reached `isLoaded`, and the app stayed on
    // the loading screen forever: no message, no retry, no way to reach the
    // settings to restore a backup.
    String documentPath(String id) =>
        '${tempDir.path}/${StorageConfig.documentsDir}/$id.json';

    Future<FileStorageService> serviceWithBrokenDocument() async {
      final service = await makeService();
      final now = DateTime.now();
      await service.saveTasks([
        Task(id: 'good-1', title: 'Legible', createdAt: now, updatedAt: now),
        Task(id: 'broken-1', title: 'Rota', createdAt: now, updatedAt: now),
      ]);

      // Keep the envelope valid (so the index still points at the document)
      // but drop a field the model requires: Task.fromJson throws.
      final payload =
          jsonDecode(
                (await service.engine.readString(
                  '${StorageConfig.documentsDir}/broken-1.json',
                ))!,
              )
              as Map<String, dynamic>;
      (payload['data'] as Map<String, dynamic>).remove('createdAt');
      await service.engine.writeString(
        '${StorageConfig.documentsDir}/broken-1.json',
        jsonEncode(payload),
      );

      final reopened = await makeService();
      return reopened;
    }

    test('a broken document is skipped and the rest still loads', () async {
      final service = await serviceWithBrokenDocument();

      final loaded = await service.loadTasks();

      expect(loaded.map((t) => t.title), contains('Legible'));
      expect(loaded.map((t) => t.title), isNot(contains('Rota')));
    });

    test('other types are unaffected', () async {
      final service = await serviceWithBrokenDocument();

      expect(await service.loadProjects(), isEmpty);
      expect(await service.loadNotes(), isEmpty);
    });

    test('a broken trash document does not hide the rest', () async {
      final service = await makeService();
      final now = DateTime.now();
      await service.saveTrashTasks([
        Task(
          id: 'good-trash',
          title: 'Legible',
          createdAt: now,
          updatedAt: now,
        ),
        Task(id: 'broken-trash', title: 'Rota', createdAt: now, updatedAt: now),
      ]);
      final file = File(
        '${tempDir.path}/${StorageConfig.trashDir}/broken-trash.json',
      );
      final bytes = await file.readAsBytes();
      bytes[bytes.length - 1] ^= 1;
      await file.writeAsBytes(bytes, flush: true);

      final reopened = await makeService();
      final trash = await reopened.loadTrashTasks();

      expect(trash.map((task) => task.title), contains('Legible'));
      expect(trash.map((task) => task.title), isNot(contains('Rota')));
      expect(reopened.unreadableDocumentIds, contains('broken-trash'));
    });

    test(
      'a document whose ciphertext fails authentication is skipped',
      () async {
        final service = await makeService();
        final now = DateTime.now();
        await service.saveTasks([
          Task(id: 'good-1', title: 'Legible', createdAt: now, updatedAt: now),
          Task(id: 'broken-1', title: 'Rota', createdAt: now, updatedAt: now),
        ]);
        final file = File(documentPath('broken-1'));
        final bytes = await file.readAsBytes();
        bytes[bytes.length - 1] ^= 1;
        await file.writeAsBytes(bytes, flush: true);

        final loaded = await service.loadTasks();

        expect(loaded.map((t) => t.title), contains('Legible'));
        expect(loaded.map((t) => t.title), isNot(contains('Rota')));
        expect(service.unreadableDocumentIds, contains('broken-1'));
      },
    );

    test(
      'a document that could not be read is not deleted by the next save',
      () async {
        final service = await serviceWithBrokenDocument();
        // Unreadable ids are discovered lazily as each type is loaded, which
        // is what registers the broken document before the next save.
        final loaded = await service.loadTasks();
        expect(service.unreadableDocumentIds, contains('broken-1'));

        // The user edits the document that did load: the save diff must not treat
        // the unreadable one as missing and delete it.
        await service.saveTasks([
          ...loaded,
          Task(
            id: 'new-1',
            title: 'Nueva',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ]);

        expect(await File(documentPath('broken-1')).exists(), isTrue);
        expect(await File(documentPath('new-1')).exists(), isTrue);
      },
    );

    test(
      'index reload clears unreadable ids after a restored document is repaired',
      () async {
        final service = await serviceWithBrokenDocument();
        await service.loadTasks();
        expect(service.unreadableDocumentIds, contains('broken-1'));

        final now = DateTime.now();
        await service.saveTasks([
          Task(
            id: 'broken-1',
            title: 'Reparada',
            createdAt: now,
            updatedAt: now,
          ),
        ]);
        expect(service.unreadableDocumentIds, contains('broken-1'));

        await service.reloadIndex();

        expect(service.unreadableDocumentIds, isEmpty);
        expect(
          (await service.loadTasks()).map((task) => task.title),
          contains('Reparada'),
        );
      },
    );

    test('one tag change writes one document and keeps timestamps', () async {
      final engine = _FaultInjectingStorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      final service = await makeService(engine: engine);
      final tags = [
        const Tag(id: 'tag-a', name: 'A', type: TagType.note),
        const Tag(id: 'tag-b', name: 'B', type: TagType.note),
        const Tag(id: 'tag-c', name: 'C', type: TagType.note),
      ];
      await service.saveTags(tags);
      final writesAfterFirstSave = engine.tagWriteCount;
      final firstCreatedAt = service.index.get('tag-a')!.createdAt;

      await service.saveTags([tags[0].copyWith(name: 'A2'), tags[1], tags[2]]);

      expect(writesAfterFirstSave, 3);
      expect(engine.tagWriteCount, writesAfterFirstSave + 1);
      expect(service.index.get('tag-b')!.createdAt, firstCreatedAt);
    });

    test(
      'unreadable tags, notebooks and event configs survive a save',
      () async {
        final service = await makeService();
        const tag = Tag(id: 'broken-tag', name: 'Rota', type: TagType.note);
        const notebook = NotebookInfo(name: 'Rota', colorHex: 'EF4444');
        const config = EventTypeConfig(id: 'broken-config', name: 'Rota');
        await service.saveTags([tag]);
        await service.saveNotebooks([notebook]);
        await service.saveEventTypeConfigs([config]);
        final notebookId = service.index.getIdsByType('notebook_info').single;

        Future<void> corrupt(
          String id,
          void Function(Map<String, dynamic> data) edit,
        ) async {
          final path = '${StorageConfig.documentsDir}/$id.json';
          final payload =
              jsonDecode((await service.engine.readString(path))!)
                  as Map<String, dynamic>;
          edit(payload['data'] as Map<String, dynamic>);
          await service.engine.writeString(path, jsonEncode(payload));
        }

        await corrupt('broken-tag', (data) => data.remove('color'));
        await corrupt(notebookId, (data) => data['name'] = 42);
        await corrupt('broken-config', (data) => data.remove('id'));

        final reopened = await makeService();
        expect(await reopened.loadTags(), isEmpty);
        expect(await reopened.loadNotebooks(), isEmpty);
        expect(await reopened.loadEventTypeConfigs(), isEmpty);
        expect(
          reopened.unreadableDocumentIds,
          containsAll(['broken-tag', notebookId, 'broken-config']),
        );

        await reopened.saveTags([
          const Tag(id: 'new-tag', name: 'Nueva', type: TagType.note),
        ]);
        await reopened.saveNotebooks([
          const NotebookInfo(name: 'Nueva', colorHex: '3B82F6'),
        ]);
        await reopened.saveEventTypeConfigs([
          const EventTypeConfig(id: 'new-config', name: 'Nuevo'),
        ]);

        for (final id in ['broken-tag', notebookId, 'broken-config']) {
          expect(await File(documentPath(id)).exists(), isTrue);
        }
      },
    );

    test('trash documents are skipped the same way', () async {
      final service = await makeService();
      final now = DateTime.now();
      await service.saveTrashTasks([
        Task(
          id: 'trash-1',
          title: 'En papelera',
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      await service.engine.writeString(
        '${StorageConfig.trashDir}/broken-trash.json',
        jsonEncode({
          'id': 'broken-trash',
          'type': 'task',
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          'data': {'id': 'broken-trash', 'title': 'Sin fecha'},
        }),
      );

      final loaded = await service.loadTrashTasks();

      expect(loaded.map((t) => t.title), contains('En papelera'));
      expect(loaded.map((t) => t.title), isNot(contains('Sin fecha')));
    });
  });

  test(
    'a reload seeds the persisted cache so an unchanged save is a no-op',
    () async {
      final engine = _FaultInjectingStorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      final service = await makeService(engine: engine);
      final now = DateTime.now();
      final task = Task(
        id: 'seed-task',
        title: 'Sin cambios',
        createdAt: now,
        updatedAt: now,
      );
      await service.saveTasks([task]);
      expect(engine.taskWriteCount, 1);

      // loadTasks parses fresh instances. Without seeding them as persisted,
      // the next save would build and hash an envelope for every unchanged
      // document again even though nothing changed on disk.
      final loaded = await service.loadTasks();
      await service.saveTasks(loaded);
      expect(engine.taskWriteCount, 1);

      // The seed must not suppress a real change.
      await service.saveTasks([loaded.first.copyWith(title: 'Editada')]);
      expect(engine.taskWriteCount, 2);
    },
  );
}
