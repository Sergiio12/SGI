// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';

import '../helpers/memory_secure_value_store.dart';

class _NoopBackupManager extends BackupManager {
  _NoopBackupManager(super.engine);

  @override
  Future<String> createInternalBackup({bool force = false}) async => '';
}

void main() {
  test('bulk encrypted save/load stays within the stress budget', () async {
    final tempDir = await Directory.systemTemp.createTemp('sgi_stress_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final store = MemorySecureValueStore();
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: store),
    );
    await engine.init(rootPath: tempDir.path);
    final service = FileStorageService(
      engine: engine,
      backupManager: _NoopBackupManager(engine),
    );
    await service.init();
    addTearDown(service.flushIndex);

    final now = DateTime(2026, 12, 10);
    final tasks = List<Task>.generate(
      600,
      (i) => Task(
        id: 'stress-task-$i',
        title: 'Tarea de estrés $i',
        description: 'Contenido de prueba para el documento $i.',
        dueDate: now.add(Duration(days: i % 30)),
        tags: const ['estrés', 'lote'],
        createdAt: now,
        updatedAt: now,
      ),
    );
    final notes = List<Note>.generate(
      250,
      (i) => Note(
        id: 'stress-note-$i',
        title: 'Nota de estrés $i',
        content: 'Texto de la nota $i. needle$i.',
        notebook: i.isEven ? 'General' : 'Pruebas',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final transactions = List<FinanceTransaction>.generate(
      200,
      (i) => FinanceTransaction(
        id: 'stress-fin-$i',
        amount: (i + 1) * 1.25,
        type: i.isEven ? TransactionType.income : TransactionType.expense,
        category: i.isEven ? 'Salario' : 'Vivienda',
        description: 'Movimiento $i',
        date: now.subtract(Duration(days: i % 60)),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final stopwatch = Stopwatch()..start();
    await service.saveTasks(tasks);
    await service.saveNotes(notes);
    await service.saveFinanceTransactions(transactions);
    await service.flushIndex();
    final loadedTasks = await service.loadTasks();
    final loadedNotes = await service.loadNotes();
    final loadedTransactions = await service.loadFinanceTransactions();
    stopwatch.stop();

    expect(loadedTasks, hasLength(600));
    expect(loadedNotes, hasLength(250));
    expect(loadedTransactions, hasLength(200));
    expect(loadedTasks.first.title, 'Tarea de estrés 0');
    expect(loadedNotes.last.content, contains('needle249'));
    expect(loadedTransactions.first.id, 'stress-fin-0');
    // Generous ceiling: catches a pathological regression (for example one
    // full index rebuild per document) without making CI timing-flaky.
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 60)));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
