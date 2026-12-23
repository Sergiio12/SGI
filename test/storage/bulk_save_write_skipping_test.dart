// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/document_envelope.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/services/storage/storage_config.dart';

import '../helpers/memory_secure_value_store.dart';

class _NoopBackupManager extends BackupManager {
  _NoopBackupManager(super.engine);

  @override
  Future<String> createInternalBackup({bool force = false}) async => '';
}

class _CountingEngine extends StorageEngine {
  _CountingEngine({required super.cipher});

  final List<String> writtenIds = [];

  @override
  Future<bool> saveDocument(DocumentEnvelope envelope) async {
    final wrote = await super.saveDocument(envelope);
    if (wrote) writtenIds.add(envelope.id);
    return wrote;
  }
}

class _FailingSaveEngine extends _CountingEngine {
  _FailingSaveEngine({required super.cipher, required this.failId});

  String? failId;

  @override
  Future<bool> saveDocument(DocumentEnvelope envelope) async {
    if (envelope.id == failId) throw StateError('disk full');
    return super.saveDocument(envelope);
  }
}

List<Goal> makeGoals(int count) {
  final now = DateTime.utc(2026, 10, 7);
  return List.generate(count, (index) {
    return Goal(
      id: 'goal-$index',
      title: 'Goal number $index',
      createdAt: now,
      updatedAt: now,
    );
  });
}

void main() {
  late Directory tempDir;
  late SecureDataCipher cipher;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_bulk_save_test_');
    cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<({FileStorageService service, _CountingEngine engine})>
  makeService() async {
    final engine = _CountingEngine(cipher: cipher);
    await engine.init(rootPath: tempDir.path);
    final service = FileStorageService(
      engine: engine,
      backupManager: _NoopBackupManager(engine),
    );
    await service.init();
    addTearDown(service.flushIndex);
    return (service: service, engine: engine);
  }

  test(
    'a bulk save only rewrites the documents whose payload changed',
    () async {
      final first = await makeService();
      await first.service.saveGoals(makeGoals(40));

      // A new session has no write cache: the load has to warm it up so the
      // first save does not rewrite every goal on disk.
      final second = await makeService();
      final loaded = await second.service.loadGoals();
      expect(loaded, hasLength(40));

      // The load order depends on whether the debounced index write landed,
      // so select the goal by id instead of by position.
      final renamed = loaded.singleWhere((goal) => goal.id == 'goal-13');
      final changed = [...loaded];
      changed[changed.indexWhere((goal) => goal.id == renamed.id)] = Goal(
        id: renamed.id,
        title: 'Renamed goal',
        createdAt: renamed.createdAt,
        updatedAt: DateTime.utc(2026, 10, 7, 12),
      );

      await second.service.saveGoals(changed);
      expect(second.engine.writtenIds, ['goal-13']);

      await second.service.saveGoals(changed);
      expect(second.engine.writtenIds, ['goal-13']);

      final reloaded = await second.service.loadGoals();
      expect(
        reloaded.singleWhere((item) => item.id == 'goal-13').title,
        'Renamed goal',
      );
    },
  );

  test(
    'initialization records the legacy attachment migration marker',
    () async {
      final session = await makeService();

      expect(
        await session.engine.readString(
          '${StorageConfig.metadataDir}/legacy_attachments_migrated_v1',
        ),
        '1',
      );
    },
  );

  test(
    'a document whose trash copy was read is still rewritten live',
    () async {
      final session = await makeService();
      final goal = makeGoals(1).single;
      await session.service.saveGoals([goal]);

      await session.engine.saveTrashDocument(
        DocumentEnvelope(
          id: goal.id,
          type: 'goal',
          createdAt: goal.createdAt,
          updatedAt: goal.updatedAt,
          data: goal.toJson(),
        ),
      );
      await session.engine.deleteDocument(goal.id);
      expect(await session.engine.loadDocument(goal.id), isNull);

      // Reading the trash copy must not claim the live document is up to date.
      expect(await session.engine.loadAllTrash(), hasLength(1));

      await session.service.saveGoals([goal]);
      final live = await session.engine.loadDocument(goal.id);
      expect(live, isNotNull);
      expect(await session.service.loadGoals(), hasLength(1));
    },
  );

  test(
    'a failed write does not delete the records omitted from the list',
    () async {
      final engine = _FailingSaveEngine(cipher: cipher, failId: null);
      await engine.init(rootPath: tempDir.path);
      final service = FileStorageService(
        engine: engine,
        backupManager: _NoopBackupManager(engine),
      );
      await service.init();
      addTearDown(service.flushIndex);
      await service.saveGoals(makeGoals(2));

      final changed = makeGoals(2).first;
      engine.failId = changed.id;

      await expectLater(
        service.saveGoals([changed]),
        throwsA(isA<StateError>()),
      );

      // The omitted goal must still be on disk: deletion happens after writes.
      final reloaded = await service.loadGoals();
      expect(
        reloaded.map((goal) => goal.id),
        containsAll(['goal-0', 'goal-1']),
      );
    },
  );
}
