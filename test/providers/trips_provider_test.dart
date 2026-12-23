// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/trips_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late TripsProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = TripsProvider(storage: storage);
    await provider.loadTrips();
  });

  tearDown(() {
    provider.dispose();
  });

  test('favorite toggle persists', () async {
    final result = await provider.addTrip(title: 'Roma');
    final trip = result.unwrap();
    await provider.flush();

    await provider.toggleFavorite(trip.id);
    expect(provider.getTripById(trip.id)!.isFavorite, isTrue);
    await provider.flush();
    expect((await storage.loadTrips()).single.isFavorite, isTrue);

    await provider.toggleFavorite(trip.id);
    expect(provider.getTripById(trip.id)!.isFavorite, isFalse);
  });

  test('trip deletion persists and undo restores the trip', () async {
    final result = await provider.addTrip(title: 'Madrid weekend');
    final trip = result.unwrap();
    await provider.flush();

    expect(await provider.deleteTrip(trip.id), isTrue);
    expect(provider.trips, isEmpty);
    expect(await provider.restoreTrip(trip), isTrue);
    await provider.flush();

    expect(provider.trips.map((item) => item.id), contains(trip.id));
    expect(
      (await storage.loadTrips()).map((item) => item.id),
      contains(trip.id),
    );
  });
}
