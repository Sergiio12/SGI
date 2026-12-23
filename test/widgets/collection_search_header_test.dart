// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/collection_ui.dart';
import 'package:second_brain/widgets/search_field.dart';

void main() {
  testWidgets('search and filters stay above the screen selector', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CollectionSearchHeader(
            controller: controller,
            hintText: 'Search',
            onChanged: (_) {},
            onCleared: () {},
            activeFilters: const [Text('Active filter')],
            onClearFilters: () {},
            clearLabel: 'Clear',
            selector: const Text('Screen selector'),
          ),
        ),
      ),
    );
    await tester.pump();

    final searchTop = tester.getTopLeft(find.byType(AppSearchField)).dy;
    final filterTop = tester.getTopLeft(find.text('Active filter')).dy;
    final selectorTop = tester.getTopLeft(find.text('Screen selector')).dy;
    expect(searchTop, lessThan(filterTop));
    expect(filterTop, lessThan(selectorTop));
  });

  testWidgets('keeps breathing space below the search field without selector', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CollectionSearchHeader(
            controller: controller,
            hintText: 'Search',
            onChanged: (_) {},
            onCleared: () {},
            onClearFilters: () {},
            clearLabel: 'Clear',
          ),
        ),
      ),
    );
    await tester.pump();

    final searchBottom = tester.getBottomLeft(find.byType(AppSearchField)).dy;
    final headerBottom = tester
        .getBottomLeft(find.byType(CollectionSearchHeader))
        .dy;
    expect(headerBottom - searchBottom, greaterThanOrEqualTo(8));
  });

  testWidgets('search header does not host the select-all action', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CollectionSearchHeader(
            controller: controller,
            hintText: 'Search',
            onChanged: (_) {},
            onCleared: () {},
            onClearFilters: () {},
            clearLabel: 'Clear',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.select_all_rounded), findsNothing);
    expect(find.byTooltip('Select all'), findsNothing);
  });
}
