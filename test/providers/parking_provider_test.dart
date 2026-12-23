// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/parking_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late ParkingProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = ParkingProvider(storage: storage);
    await provider.loadRecords();
  });

  tearDown(() {
    provider.dispose();
  });

  test(
    'addRecord rolls back when the collection cannot be persisted',
    () async {
      storage.parkingSaveError = StateError('disk full');

      final result = await provider.addRecord(
        latitude: 40.4168,
        longitude: -3.7038,
        address: 'Madrid',
      );

      expect(result.isFailure, isTrue);
      expect(provider.records, isEmpty);
    },
  );

  test(
    'updateRecord rolls back the in-memory edit when the save fails',
    () async {
      final record = (await provider.addRecord(
        latitude: 40.4168,
        longitude: -3.7038,
        address: 'Original',
      )).unwrap();
      storage.parkingSaveError = StateError('disk full');

      await provider.updateRecord(record.copyWith(address: 'Lost'));

      expect(provider.getRecordById(record.id)?.address, 'Original');
    },
  );

  test('favorite toggle persists', () async {
    final record = (await provider.addRecord(
      latitude: 40.4168,
      longitude: -3.7038,
      address: 'Madrid',
    )).unwrap();
    await provider.flush();

    await provider.toggleFavorite(record.id);
    expect(provider.getRecordById(record.id)!.isFavorite, isTrue);
    await provider.flush();
    expect((await storage.loadParkingRecords()).single.isFavorite, isTrue);
  });

  test(
    'replacing a photo keeps it when another module references it',
    () async {
      final photoPath = await storage.saveAttachment('shared.jpg', [1, 2, 3]);
      final withReferences = ParkingProvider(
        storage: storage,
        referencedAttachmentPaths: () => {photoPath},
      );
      addTearDown(withReferences.dispose);
      await withReferences.loadRecords();
      final record = (await withReferences.addRecord(
        latitude: 40.4168,
        longitude: -3.7038,
        address: 'Madrid',
        photoUrl: photoPath,
      )).unwrap();

      await withReferences.updateRecord(
        record.copyWith(photoUrl: 'secure:replacement.jpg'),
      );

      expect(await storage.loadAttachment(photoPath), [1, 2, 3]);
    },
  );

  test('delete can be undone without losing the record photo', () async {
    final photoPath = await storage.saveAttachment('parking.jpg', [1, 2, 3]);
    final result = await provider.addRecord(
      latitude: 40.4168,
      longitude: -3.7038,
      address: 'Madrid',
      photoUrl: photoPath,
    );
    final record = result.unwrap();
    await provider.flush();

    expect(await provider.deleteRecord(record.id), isTrue);
    expect(await storage.loadAttachment(photoPath), [1, 2, 3]);

    expect(await provider.restoreRecord(record), isTrue);
    await provider.flush();
    expect(provider.activeRecords.map((item) => item.id), contains(record.id));
    expect(await storage.loadAttachment(photoPath), [1, 2, 3]);
  });
}
