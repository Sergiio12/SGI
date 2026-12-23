// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/collection_filter_sheet.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('date field shows the placeholder and clears its date', (
    tester,
  ) async {
    DateTime? selected = DateTime(2026, 1, 2);
    await tester.pumpWidget(
      _wrap(
        CollectionFilterDateField(
          date: null,
          placeholder: 'Start',
          color: Colors.blue,
          onChanged: (value) => selected = value,
        ),
      ),
    );
    expect(find.text('Start'), findsOneWidget);

    selected = DateTime(2026, 1, 2);
    await tester.pumpWidget(
      _wrap(
        CollectionFilterDateField(
          date: selected,
          placeholder: 'Start',
          color: Colors.blue,
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(selected, isNull);
  });

  testWidgets('option chip renders its emoji', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CollectionFilterOptionChip(
          label: 'Birthday',
          color: Colors.blue,
          selected: false,
          emoji: '🎉',
          onTap: () {},
        ),
      ),
    );

    expect(find.text('🎉'), findsOneWidget);
    expect(find.text('Birthday'), findsOneWidget);
  });
}
