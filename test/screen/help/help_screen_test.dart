// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/help/help_screen.dart';
import 'package:second_brain/screen/help/help_tour_dialog.dart';

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.dragUntilVisible(
    target,
    find.byType(ListView),
    const Offset(0, -300),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpHelp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HelpScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('help center brings search, quick start, answers and the tour', (
    tester,
  ) async {
    await _pumpHelp(tester);

    expect(find.text('Help center'), findsWidgets);
    expect(find.byKey(const Key('help-search')), findsOneWidget);
    expect(find.text('Quick start'), findsOneWidget);
    expect(find.text('Module guides'), findsNothing);

    await _scrollTo(tester, find.text('Guided tour'));
    expect(find.text('Guided tour'), findsOneWidget);

    await _scrollTo(tester, find.text('Frequently asked questions'));
    expect(find.text('Frequently asked questions'), findsOneWidget);
    expect(find.text('Why did a notification arrive late?'), findsOneWidget);
  });

  testWidgets('search filters FAQ without leaving the screen', (tester) async {
    await _pumpHelp(tester);

    await tester.enterText(
      find.byKey(const Key('help-search')),
      'notification',
    );
    await tester.pumpAndSettle();

    expect(find.text('Quick start'), findsNothing);
    expect(find.text('Guided tour'), findsNothing);
    expect(find.textContaining('in help'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('help-search')), 'zzzz');
    await tester.pumpAndSettle();

    expect(find.textContaining('No results for'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('help-search')),
      'notification',
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Why did a notification arrive late?'));
    expect(find.text('Why did a notification arrive late?'), findsOneWidget);
  });

  testWidgets('suggested searches stay inside the help section', (
    tester,
  ) async {
    await _pumpHelp(tester);

    expect(find.text('Help section only'), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-suggestion-reminders')));
    await tester.pumpAndSettle();

    expect(find.textContaining('in help'), findsOneWidget);
    await _scrollTo(tester, find.text('Why did a notification arrive late?'));
    expect(find.text('Why did a notification arrive late?'), findsOneWidget);
  });

  testWidgets('the permissions suggestion finds the permissions answer', (
    tester,
  ) async {
    await _pumpHelp(tester);

    await tester.tap(find.byKey(const Key('help-suggestion-permissions')));
    await tester.pumpAndSettle();

    await _scrollTo(
      tester,
      find.text('What permissions does SGI need and why?'),
    );
    expect(
      find.text('What permissions does SGI need and why?'),
      findsOneWidget,
    );
  });

  testWidgets('new answers cover sync, widgets, legal documents and offline use', (
    tester,
  ) async {
    await _pumpHelp(tester);

    expect(find.byKey(const Key('help-suggestion-offline')), findsOneWidget);
    expect(find.byKey(const Key('help-suggestion-sync')), findsOneWidget);

    await tester.tap(find.byKey(const Key('help-suggestion-sync')));
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.text('Does SGI sync between devices or need an account?'),
    );
    expect(
      find.text('Does SGI sync between devices or need an account?'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('help-search')), 'legal');
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.text('Where can I read the privacy policy and legal terms?'),
    );
    expect(
      find.text('Where can I read the privacy policy and legal terms?'),
      findsOneWidget,
    );
  });
  testWidgets('the guided tour is one tap away', (tester) async {
    await _pumpHelp(tester);

    await _scrollTo(tester, find.text('Start tour'));
    await tester.tap(find.text('Start tour'));
    await tester.pumpAndSettle();

    expect(find.byType(HelpTourDialog), findsOneWidget);
  });
}
