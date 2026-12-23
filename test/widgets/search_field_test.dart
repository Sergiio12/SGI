// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/widgets/search_field.dart';

void main() {
  testWidgets('reports edits and clears without a second change event', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    var cleared = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppSearchField(
            controller: controller,
            hintText: 'Search tasks',
            onChanged: changes.add,
            onCleared: () => cleared++,
          ),
        ),
      ),
    );

    expect(find.text('Search tasks'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);

    await tester.enterText(find.byType(TextField), 'budget');
    await tester.pump();
    expect(changes, ['budget']);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(cleared, 1);
    expect(changes, ['budget']);
  });

  testWidgets('empty state uses the action icon it is given', (tester) async {
    var tapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppSearchEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No matches',
            message: 'Try another search',
            actionLabel: 'Create task',
            actionIcon: Icons.add_rounded,
            onAction: () => tapped++,
          ),
        ),
      ),
    );

    expect(find.text('No matches'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byIcon(Icons.filter_alt_off_rounded), findsNothing);

    await tester.tap(find.text('Create task'));
    expect(tapped, 1);
  });
}
