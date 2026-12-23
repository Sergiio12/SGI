// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';

void main() {
  test('the snapshot survives a JSON round trip', () {
    final valuedAt = DateTime(2026, 6, 1, 12, 30);
    final snapshot = PatrimonySnapshot(
      id: 'patrimony',
      valuedAt: valuedAt,
      createdAt: valuedAt,
      updatedAt: valuedAt,
    );

    final restored = PatrimonySnapshot.fromJson(snapshot.toJson());

    expect(restored.id, 'patrimony');
    expect(restored.valuedAt, valuedAt);
    expect(restored.createdAt, valuedAt);
  });

  test('the valuation is replaced, not soft-deleted', () {
    final valuedAt = DateTime(2026, 6, 1);
    final snapshot = PatrimonySnapshot(
      id: 'patrimony',
      valuedAt: valuedAt,
      createdAt: valuedAt,
      updatedAt: valuedAt,
    );

    expect(snapshot.isDeleted, isFalse);
    expect(snapshot.toJson().containsKey('isDeleted'), isFalse);
    expect(snapshot.copyWith().isDeleted, isFalse);
  });
}
