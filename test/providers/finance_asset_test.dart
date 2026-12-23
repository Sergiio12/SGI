// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockStorageService storage;
  late FinanceProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();
  });

  tearDown(() {
    provider.dispose();
  });

  test('adds a holding, rounds cents and persists it', () async {
    final result = await provider.addAsset(
      name: '  Cuenta corriente  ',
      kind: AssetKind.bank,
      place: '  Santander  ',
      amount: 1000.555,
      notes: '  Nomina  ',
    );

    expect(result.isSuccess, isTrue);
    final asset = provider.assets.single;
    expect(asset.name, 'Cuenta corriente');
    expect(asset.place, 'Santander');
    expect(asset.notes, 'Nomina');
    expect(asset.amount, 1000.56);
    expect(provider.totalPatrimony, 1000.56);
    expect(storage.savedFinanceAssets.single.id, asset.id);
  });

  test('totals holdings of every kind', () async {
    await provider.addAsset(
      name: 'Efectivo',
      kind: AssetKind.cash,
      amount: 50.25,
    );
    await provider.addAsset(
      name: 'Fondo',
      kind: AssetKind.investment,
      amount: 2000,
    );

    expect(provider.totalPatrimony, 2050.25);
  });

  test('updates a holding in place', () async {
    final created = await provider.addAsset(
      name: 'Cuenta',
      kind: AssetKind.bank,
      amount: 100,
    );
    final asset = created.valueOrNull!;

    final updated = await provider.updateAsset(
      asset.copyWith(name: 'Cuenta ahorro', amount: 250.5),
    );

    expect(updated.isSuccess, isTrue);
    expect(provider.assets.single.name, 'Cuenta ahorro');
    expect(provider.totalPatrimony, 250.5);
    expect(storage.savedFinanceAssets.single.name, 'Cuenta ahorro');
  });

  test('loads stored holdings and totals them', () async {
    final now = DateTime(2026, 11, 20);
    await storage.saveFinanceAssets([
      FinanceAsset(
        id: 'asset-1',
        name: 'Piso',
        kind: AssetKind.property,
        amount: 150000,
        createdAt: now,
        updatedAt: now,
      ),
      FinanceAsset(
        id: 'asset-2',
        name: 'Metálico',
        kind: AssetKind.cash,
        amount: 120.4,
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    await provider.loadTransactions(force: true);

    expect(provider.assets, hasLength(2));
    expect(provider.totalPatrimony, 150120.4);
  });

  test('deletes a holding and persists the removal', () async {
    await provider.addAsset(name: 'Cuenta', kind: AssetKind.bank, amount: 100);

    final deleted = await provider.deleteAsset(provider.assets.single.id);

    expect(deleted, isTrue);
    expect(provider.assets, isEmpty);
    expect(storage.savedFinanceAssets, isEmpty);
  });

  test('an add before loading is refused and never written', () async {
    final fresh = FinanceProvider(storage: MockStorageService());
    addTearDown(fresh.dispose);

    final result = await fresh.addAsset(
      name: 'Cuenta',
      kind: AssetKind.bank,
      amount: 100,
    );

    expect(result.isSuccess, isFalse);
    expect(fresh.assets, isEmpty);
  });

  test('a failed save rolls the add back', () async {
    storage.financeAssetSaveError = StateError('disk full');

    final result = await provider.addAsset(
      name: 'Cuenta',
      kind: AssetKind.bank,
      amount: 100,
    );

    expect(result.isSuccess, isFalse);
    expect(provider.assets, isEmpty);
    expect(storage.savedFinanceAssets, isEmpty);
  });

  test('a failed delete keeps the holding', () async {
    await provider.addAsset(name: 'Cuenta', kind: AssetKind.bank, amount: 100);
    storage.financeAssetSaveError = StateError('disk full');

    final deleted = await provider.deleteAsset(provider.assets.single.id);

    expect(deleted, isFalse);
    expect(provider.assets, hasLength(1));
    expect(provider.totalPatrimony, 100);
  });
}
