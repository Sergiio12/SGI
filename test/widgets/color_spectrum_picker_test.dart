// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/color_spectrum_picker.dart';

void main() {
  testWidgets('the spectrum picker returns a colour picked on the field', (
    tester,
  ) async {
    Color? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showColorSpectrumSheet(
                    context,
                    initialColor: Colors.black,
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('color-spectrum-sv'));
    expect(field, findsOneWidget);
    await tester.tapAt(tester.getRect(field).center);
    await tester.pump();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked, isNot(Colors.black));
  });
}
