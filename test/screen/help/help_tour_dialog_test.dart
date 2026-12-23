// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/help/help_tour_dialog.dart';

Future<void> _openTour(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open-help'),
              onPressed: () => showHelpTour(context),
              child: const Text('Help'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-help')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opens a modal tour with a real screenshot and tab icon', (
    tester,
  ) async {
    await _openTour(tester);

    expect(find.byType(HelpTourDialog), findsOneWidget);
    expect(find.byKey(const Key('help-tour-progress')), findsOneWidget);
    expect(find.text('Step 1 of 16'), findsOneWidget);
    expect(find.text('START HERE'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.byIcon(Icons.dashboard_outlined), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(find.byKey(const Key('help-tour-dots')), findsOneWidget);
  });

  testWidgets('next and back move through the zones', (tester) async {
    await _openTour(tester);

    await tester.tap(find.byKey(const Key('help-tour-next')));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 16'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.byIcon(Icons.checklist_rounded), findsOneWidget);

    await tester.tap(find.byKey(const Key('help-tour-prev')));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 16'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('the settings screenshot scrolls with a hint', (tester) async {
    await _openTour(tester);

    for (var i = 0; i < 15; i++) {
      await tester.tap(find.byKey(const Key('help-tour-next')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Step 16 of 16'), findsOneWidget);
    expect(find.text('SETTINGS AND PRIVACY'), findsOneWidget);
    expect(
      find.text('Scroll the screenshot to see the whole screen'),
      findsOneWidget,
    );
    final scroll = find.byKey(const Key('help-tour-scroll'));
    expect(scroll, findsOneWidget);

    await tester.drag(scroll, const Offset(0, -320));
    await tester.pumpAndSettle();

    final view = tester.widget<SingleChildScrollView>(scroll);
    expect(view.controller!.offset, greaterThan(0));
  });

  testWidgets('lays the slide out in two columns on wide screens', (
    tester,
  ) async {
    await _openTour(tester, size: const Size(1280, 800));

    expect(find.byType(HelpTourDialog), findsOneWidget);
    expect(find.text('Step 1 of 16'), findsOneWidget);
    final image = tester.getCenter(find.byType(Image).first).dx;
    final title = tester.getCenter(find.text('Dashboard')).dx;
    expect(title, greaterThan(image));
  });

  testWidgets('the tour covers every module and settings in order', (
    tester,
  ) async {
    await _openTour(tester);
    const expected = <(String, String)>[
      ('Dashboard', 'START HERE'),
      ('Tasks', 'START HERE'),
      ('Projects', 'ORGANIZE YOUR WORK'),
      ('Goals', 'ORGANIZE YOUR WORK'),
      ('Notes', 'ORGANIZE YOUR WORK'),
      ('Diary', 'ORGANIZE YOUR WORK'),
      ('Calendar', 'PLAN AND REVIEW'),
      ('Finance', 'MONEY'),
      ('Trips', 'COLLECTIONS'),
      ('Parking', 'COLLECTIONS'),
      ('TV & Movies', 'COLLECTIONS'),
      ('Games', 'COLLECTIONS'),
      ('Books', 'COLLECTIONS'),
      ('Medications', 'HEALTH AND WELLBEING'),
      ('Gym', 'HEALTH AND WELLBEING'),
      ('Settings', 'SETTINGS AND PRIVACY'),
    ];
    for (var i = 0; i < expected.length; i++) {
      expect(find.text('Step ${i + 1} of ${expected.length}'), findsOneWidget);
      expect(find.text(expected[i].$1), findsOneWidget);
      expect(find.text(expected[i].$2), findsOneWidget);
      await tester.tap(find.byKey(const Key('help-tour-next')));
      await tester.pumpAndSettle();
    }
    expect(find.byType(HelpTourDialog), findsNothing);
  });
  testWidgets('the last step finishes the tour', (tester) async {
    await _openTour(tester);

    for (var i = 0; i < 16; i++) {
      await tester.tap(find.byKey(const Key('help-tour-next')));
      await tester.pumpAndSettle();
    }

    expect(find.byType(HelpTourDialog), findsNothing);
  });

  testWidgets('the close button dismisses the tour', (tester) async {
    await _openTour(tester);

    await tester.tap(find.byKey(const Key('help-tour-skip')));
    await tester.pumpAndSettle();

    expect(find.byType(HelpTourDialog), findsNothing);
  });
}
