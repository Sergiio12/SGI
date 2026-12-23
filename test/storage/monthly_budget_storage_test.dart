// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';

import '../helpers/memory_secure_value_store.dart';

void main() {
  late Directory tempDir;
  late MemorySecureValueStore secureStore;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_budget_test_');
    secureStore = MemorySecureValueStore();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'a monthly budget with category limits survives the storage engine',
    () async {
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await engine.init(rootPath: tempDir.path);
      final storage = FileStorageService(
        engine: engine,
        backupManager: BackupManager(engine, secureStore: secureStore),
      );
      await storage.init();
      addTearDown(storage.flushIndex);

      final now = DateTime(2026, 10, 1);
      await storage.saveMonthlyBudgets([
        MonthlyBudget(
          id: 'budget-1',
          year: 2026,
          month: 10,
          plannedIncome: 3000,
          plannedExpenses: 1000,
          categoryLimits: const {'Comida': 300, 'Transporte': 200},
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      final reloaded = await storage.loadMonthlyBudgets();

      expect(reloaded, hasLength(1));
      expect(reloaded.single.categoryLimits, {
        'Comida': 300.0,
        'Transporte': 200.0,
      });

      final provider = FinanceProvider(storage: storage);
      await provider.loadTransactions();
      addTearDown(provider.dispose);

      final budget = provider.getBudgetForMonth(2026, 10);
      expect(budget, isNotNull);
      expect(budget!.plannedIncome, 3000);
      expect(budget.categoryLimits, {'Comida': 300.0, 'Transporte': 200.0});
    },
  );
}
