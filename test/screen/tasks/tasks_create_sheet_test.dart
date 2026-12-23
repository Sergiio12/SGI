// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/tasks/tasks_create_sheet.dart';

import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets(
    'create sheet survives a rebuild while its route animates out after saving',
    (tester) async {
      final storage = MockStorageService();
      final tasks = TasksProvider(storage: storage);
      await tasks.loadTasks();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () =>
                      showTaskCreateSheet(context, TaskStatus.pending, tasks),
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      final titleField = find.byType(TextField);
      expect(titleField, findsOneWidget);

      await tester.enterText(titleField, 'Comprar pan');
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, 'Nueva tarea'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      tester.view.physicalSize = const Size(2400, 3900);
      addTearDown(tester.view.reset);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);

      final stored = await storage.loadTasks();
      expect(stored.map((task) => task.title), contains('Comprar pan'));

      await tester.pumpWidget(const SizedBox.shrink());
      tasks.dispose();
    },
  );

  testWidgets('a task created from a project keeps the project link', (
    tester,
  ) async {
    final storage = MockStorageService();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showTaskCreateSheet(
                  context,
                  TaskStatus.pending,
                  tasks,
                  projectId: 'p1',
                  linkedGoalIds: const ['g1'],
                ),
                child: const Text('open sheet'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Preparar el lanzamiento');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Nueva tarea'));
    await tester.pumpAndSettle();

    final stored = await storage.loadTasks();
    expect(stored.single.projectId, 'p1');
    expect(stored.single.linkedGoalIds, ['g1']);

    await tester.pumpWidget(const SizedBox.shrink());
    tasks.dispose();
  });
}
