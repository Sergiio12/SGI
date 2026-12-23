// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/widgets/settings/settings.dart';

void main() {
  testWidgets('SettingsPage renders title, children and pinned bottom bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          title: 'Settings',
          bottomBar: const SettingsBottomBar(child: Text('Save')),
          children: const [Text('First'), Text('Second')],
        ),
      ),
    );

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('SettingsSheet renders header, body and actions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SettingsSheet(
            title: 'Pick one',
            subtitle: 'Choose an option',
            actions: [Text('Done')],
            child: Text('Body'),
          ),
        ),
      ),
    );

    expect(find.text('Pick one'), findsOneWidget);
    expect(find.text('Choose an option'), findsOneWidget);
    expect(find.text('Body'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });
}
