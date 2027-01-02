// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/holiday_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';
import 'package:second_brain/widgets/quick_capture_sheet.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('selected day quick-create saves an event from the calendar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final configs = EventTypeConfigsProvider(storage: storage);
    await configs.loadConfigs();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    await projects.loadProjects();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load(verifySecureStore: false);
    await settings.setShowHolidays(false);
    await settings.markSectionTipSeen('calendar');
    final holidays = HolidayProvider(fetch: (year, country) async => const []);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<EventsProvider>.value(value: events),
          ChangeNotifierProvider<EventTypeConfigsProvider>.value(
            value: configs,
          ),
          ChangeNotifierProvider<HolidayProvider>.value(value: holidays),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CalendarScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now();
    await tester.tap(
      find.byKey(
        ValueKey(
          'calendar-day-number-${now.toIso8601String().substring(0, 10)}',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final addButton = find.text('Añadir');
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.text('Nueva tarea'), findsWidgets);
    expect(find.text('Nuevo objetivo'), findsNothing);
    expect(find.text('Nuevo proyecto'), findsOneWidget);
    await tester.tap(find.text('Nuevo evento').last);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      'Dentista',
    );
    await tester.tap(find.byKey(const ValueKey('calendar-quick-create-save')));
    await tester.pumpAndSettle();

    expect(events.events.any((event) => event.title == 'Dentista'), isTrue);
    expect(
      find.byKey(const ValueKey('calendar-quick-create-title')),
      findsNothing,
    );

    // The same day can also create a task or a project, but never a goal.
    final today = DateTime.now();
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva tarea').last);
    await tester.pumpAndSettle();
    expect(find.byType(QuickCaptureSheet), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(QuickCaptureSheet),
        matching: find.byType(TextField),
      ),
      'Comprar pan',
    );
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final createdTask = tasks.tasks.singleWhere(
      (task) => task.title == 'Comprar pan',
    );
    expect(
      createdTask.dueDate,
      DateTime(today.year, today.month, today.day, 23, 59),
    );
    expect(createdTask.isDateOnlyDue, isFalse);

    // An explicit time in the text is respected (not forced to 23:59).
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva tarea').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(QuickCaptureSheet),
        matching: find.byType(TextField),
      ),
      'Dentista 10:00',
    );
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final timedTask = tasks.tasks.singleWhere(
      (task) => task.title == 'Dentista',
    );
    expect(timedTask.dueDate!.hour, 10);
    expect(timedTask.dueDate!.minute, 0);

    // Creating a project from the day preselects its deadline at 23:59:00.
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo proyecto').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Proyecto desde calendario',
    );
    await tester.tap(find.text('Nuevo proyecto').last);
    await tester.pumpAndSettle();

    final createdProject = projects.projects.singleWhere(
      (project) => project.title == 'Proyecto desde calendario',
    );
    expect(
      createdProject.deadline,
      DateTime(today.year, today.month, today.day, 23, 59, 0),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await events.flush();
    settings.dispose();
    holidays.dispose();
    configs.dispose();
    events.dispose();
    tags.dispose();
    tasks.dispose();
    projects.dispose();
    goals.dispose();
  });
}
