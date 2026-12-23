// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/map_location_picker.dart';

void main() {
  testWidgets('clearing the search drops the previously picked coordinates', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => MapLocationPicker.show(
                  context,
                  initial: 'Madrid',
                  lat: 40.4168,
                  lng: -3.7038,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Tocar para abrir en Google Maps'), findsOneWidget);
    expect(find.text('Madrid'), findsWidgets);
    TextButton confirmButton() =>
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Confirmar'));
    expect(confirmButton().onPressed, isNotNull);

    await tester.tap(find.byTooltip('Limpiar'));
    await tester.pumpAndSettle();

    expect(find.text('Madrid'), findsNothing);
    expect(find.text('Tocar para abrir en Google Maps'), findsNothing);
    expect(find.text('Usar ubicación actual'), findsOneWidget);
    expect(confirmButton().onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
