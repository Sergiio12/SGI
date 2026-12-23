// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/screen/trips/trip_form_sheet.dart';
import 'package:second_brain/screen/trips/trips_screen.dart';

void main() {
  Trip trip() => Trip(
    id: 'trip-1',
    title: 'Escapada',
    destination: 'Madrid',
    photos: const ['https://example.com/photo.jpg'],
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  Widget app(double textScale) => MaterialApp(
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: TripFormSheet(trip: trip())),
    ),
  );

  testWidgets('photo strip fits at the maximum text scale', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(1.5));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Portada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the photo search dialog does not dispose its field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(1.0));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byTooltip('Buscar más'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancelar'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(TripFormSheet), findsOneWidget);
  });

  test('warns when the service or the permission is unavailable', () {
    expect(
      tripsLocationUnavailable(
        serviceEnabled: false,
        permission: LocationPermission.always,
      ),
      isTrue,
    );
    expect(
      tripsLocationUnavailable(
        serviceEnabled: true,
        permission: LocationPermission.denied,
      ),
      isTrue,
    );
    expect(
      tripsLocationUnavailable(
        serviceEnabled: true,
        permission: LocationPermission.whileInUse,
      ),
      isFalse,
    );
    expect(
      tripsLocationUnavailable(
        serviceEnabled: true,
        permission: LocationPermission.always,
      ),
      isFalse,
    );
  });
}
