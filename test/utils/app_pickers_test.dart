// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/app_pickers.dart';

Widget _host(Widget child) => MaterialApp(
  theme: BrainTheme.darkTheme,
  locale: const Locale('es'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('date picker uses the same action labels as the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppDatePicker(
              context: context,
              initialDate: DateTime(2026, 11, 5),
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Aceptar'), findsOneWidget);
    expect(find.text('CANCELAR'), findsNothing);
    expect(find.text('ACEPTAR'), findsNothing);
  });

  testWidgets('date picker clamps an out-of-range initial date', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppDatePicker(
              context: context,
              initialDate: DateTime(2010, 1, 1),
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('time picker uses the same action labels as the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppTimePicker(
              context: context,
              initialTime: const TimeOfDay(hour: 9, minute: 30),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Aceptar'), findsOneWidget);
    expect(find.text('CANCELAR'), findsNothing);
    expect(find.text('ACEPTAR'), findsNothing);
  });

  testWidgets('date and time picker keeps the chosen date and time', (
    tester,
  ) async {
    DateTime? result;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showAppDateTimePicker(
                context: context,
                initialDate: DateTime(2026, 11, 5, 9, 30),
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(result, DateTime(2026, 11, 5, 9, 30));
  });
}
