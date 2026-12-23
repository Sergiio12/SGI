// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/app_control_service.dart';
import 'package:second_brain/widgets/app_control_gate.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void main() {
  tearDown(() {
    AppControlService.current.value = RemoteAppControl.allowAll;
  });

  testWidgets('maintenance blocks the app with a non-dismissible screen', (
    tester,
  ) async {
    var retries = 0;
    AppControlService.current.value = const RemoteAppControl(
      maintenance: true,
      maintenanceMessage: 'Volvemos en 10 minutos',
    );
    await tester.pumpWidget(
      _app(
        AppControlGate(
          refreshOverride: () async => retries++,
          child: const Scaffold(body: Text('CONTENIDO APP')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Maintenance in progress'), findsOneWidget);
    expect(find.text('Volvemos en 10 minutos'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    await tester.tap(find.text('Check again'));
    await tester.pump();
    expect(retries, greaterThanOrEqualTo(1));
  });

  testWidgets('normal app control lets the app render', (tester) async {
    await tester.pumpWidget(
      _app(
        AppControlGate(
          refreshOverride: () async {},
          child: const Scaffold(body: Text('CONTENIDO APP')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('CONTENIDO APP'), findsOneWidget);
    expect(find.text('Maintenance in progress'), findsNothing);
  });
}
