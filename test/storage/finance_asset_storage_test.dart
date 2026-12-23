// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';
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
    tempDir = await Directory.systemTemp.createTemp('sgi_asset_test_');
    secureStore = MemorySecureValueStore();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('holdings survive the storage engine and reach the total', () async {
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

    final now = DateTime(2026, 11, 20);
    await storage.saveFinanceAssets([
      FinanceAsset(
        id: 'asset-bank',
        name: 'Cuenta corriente',
        kind: AssetKind.bank,
        place: 'Santander',
        amount: 1500.25,
        createdAt: now,
        updatedAt: now,
      ),
      FinanceAsset(
        id: 'asset-flat',
        name: 'Piso',
        kind: AssetKind.property,
        amount: 145000,
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    final reloaded = await storage.loadFinanceAssets();

    expect(reloaded, hasLength(2));
    expect(
      reloaded.firstWhere((asset) => asset.id == 'asset-bank').place,
      'Santander',
    );

    final valuedAt = DateTime(2026, 6, 1, 12);
    await storage.savePatrimonySnapshot(
      PatrimonySnapshot(
        id: 'patrimony',
        valuedAt: valuedAt,
        createdAt: valuedAt,
        updatedAt: valuedAt,
      ),
    );
    expect((await storage.loadPatrimonySnapshot())?.valuedAt, valuedAt);

    final provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();
    addTearDown(provider.dispose);

    expect(provider.assets, hasLength(2));
    expect(provider.totalPatrimony, 146500.25);
    expect(provider.patrimonyValuedAt, valuedAt);
  });
}
