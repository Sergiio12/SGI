// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_asset.dart';

void main() {
  test('a holding survives a JSON round trip', () {
    final now = DateTime(2026, 11, 20, 10, 30);
    final asset = FinanceAsset(
      id: 'asset-1',
      name: 'Cuenta corriente',
      kind: AssetKind.bank,
      place: 'Santander',
      amount: 1234.56,
      notes: 'Nomina',
      createdAt: now,
      updatedAt: now,
    );

    final restored = FinanceAsset.fromJson(asset.toJson());

    expect(restored.id, 'asset-1');
    expect(restored.name, 'Cuenta corriente');
    expect(restored.kind, AssetKind.bank);
    expect(restored.place, 'Santander');
    expect(restored.amount, 1234.56);
    expect(restored.notes, 'Nomina');
    expect(restored.createdAt, now);
  });

  test('an unknown kind falls back to other and a corrupt amount to zero', () {
    final now = DateTime(2026, 1, 1);
    final restored = FinanceAsset.fromJson({
      'id': 'asset-1',
      'name': 'Cripto',
      'kind': 'crypto',
      'place': '',
      'amount': 'not a number',
      'notes': '',
      'tags': <String>[],
      'isFavorite': false,
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });

    expect(restored.kind, AssetKind.other);
    expect(restored.amount, 0);
  });

  test('holdings are not soft-deleted: isDeleted is not persisted', () {
    final now = DateTime(2026, 11, 20);
    final asset = FinanceAsset(
      id: 'asset-1',
      name: 'Cuenta',
      kind: AssetKind.bank,
      amount: 100,
      isFavorite: true,
      tags: const ['ahorro'],
      createdAt: now,
      updatedAt: now,
    );

    expect(asset.isDeleted, isFalse);
    expect(asset.toJson().containsKey('isDeleted'), isFalse);
    expect(asset.copyWith().isDeleted, isFalse);
  });
}
