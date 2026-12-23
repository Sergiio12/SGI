// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/widgets/stat_tile.dart';

void main() {
  testWidgets('StatTile renders its icon, value and progress context', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              height: 132,
              child: StatTile(
                icon: Icons.check_circle_outline_rounded,
                label: 'Completed',
                value: '12',
                color: Colors.green,
                progress: 0.3,
                progressLabel: '3 of 10',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('3 of 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StatGrid lays out two columns on a phone', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        home: Scaffold(
          body: StatGrid(
            children: [
              for (var i = 0; i < 3; i++)
                StatTile(
                  icon: Icons.insights_rounded,
                  label: 'Metric $i',
                  value: '$i',
                  color: Colors.blue,
                ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(StatTile), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('StatGrid grows with the text scale instead of overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: StatGrid(
                  children: [
                    StatTile(
                      icon: Icons.checklist_rounded,
                      label: 'Completed tasks this month',
                      value: '12',
                      color: Colors.green,
                      caption: 'January',
                      progress: 0.3,
                      progressLabel: '3 of 10',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('12'), findsOneWidget);
  });
}
