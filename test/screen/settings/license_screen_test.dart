// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/settings/license_screen.dart';

Future<void> _pumpLicense(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  // Each test has its own async zone; a future cached by the previous one
  // never resolves here.
  rootBundle.evict('LICENSE');

  await tester.pumpWidget(
    const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LicenseScreen(),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the real license and its official sections', (
    tester,
  ) async {
    await _pumpLicense(tester);

    expect(find.text('PolyForm Noncommercial License 1.0.0'), findsOneWidget);
    expect(find.text('PolyForm-Noncommercial-1.0.0'), findsOneWidget);
    expect(find.text('Permitted'), findsOneWidget);
    expect(find.text('Not permitted'), findsOneWidget);
    expect(find.text('OFFICIAL TEXT'), findsOneWidget);

    expect(find.text('Acceptance'), findsOneWidget);
    expect(find.text('Copyright License'), findsOneWidget);
    expect(find.text('No Liability'), findsOneWidget);
    expect(find.text('Definitions'), findsOneWidget);
  });

  testWidgets('keeps the legal wording intact', (tester) async {
    await _pumpLicense(tester);

    expect(
      find.text(
        'The licensor grants you a copyright license for the software to do '
        'everything you might do with the software that would otherwise '
        "infringe the licensor's copyright in it for any permitted purpose. "
        'However, you may only distribute the software according to '
        '[Distribution License](#distribution-license) and make changes or new '
        'works based on the software according to [Changes and New Works '
        'License](#changes-and-new-works-license).',
      ),
      findsOneWidget,
    );
    expect(find.text('Required Notice'), findsOneWidget);
  });

  testWidgets('has no action buttons to compete with the document', (
    tester,
  ) async {
    await _pumpLicense(tester);

    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
  });
}
