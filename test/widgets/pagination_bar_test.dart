// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/pagination_bar.dart';

Future<void> _pump(
  WidgetTester tester, {
  required int totalItems,
  required int totalPages,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PaginationControls(
          currentPage: 0,
          totalPages: totalPages,
          totalItems: totalItems,
          pageSize: 10,
          onPageChanged: (_) {},
          onPageSizeChanged: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('shows the pager with more than one item on a single page', (
    tester,
  ) async {
    await _pump(tester, totalItems: 2, totalPages: 1);

    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.text('1-2 de 2'), findsOneWidget);
  });

  testWidgets('hides the pager with one item', (tester) async {
    await _pump(tester, totalItems: 1, totalPages: 1);

    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.textContaining('de 1'), findsNothing);
  });
}
