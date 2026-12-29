// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/holiday_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';
import 'package:second_brain/services/holiday_service.dart';
import 'package:second_brain/utils/format_prefs.dart';
import 'package:second_brain/widgets/selectable_card.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

Widget _wrap({
  required MockStorageService storage,
  required SettingsProvider settings,
  required HolidayProvider holidays,
  required EventsProvider events,
  required EventTypeConfigsProvider configs,
  required TasksProvider tasks,
  required ProjectsProvider projects,
  Widget child = const CalendarScreen(),
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TasksProvider>.value(value: tasks),
      ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
      ChangeNotifierProvider<EventsProvider>.value(value: events),
      ChangeNotifierProvider<EventTypeConfigsProvider>.value(value: configs),
      ChangeNotifierProvider<HolidayProvider>.value(value: holidays),
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
    ],
    child: MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets(
    'month grid opens a day sheet with chronological events and switches views',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final storage = MockStorageService();
      await storage.saveEvents([
        Event(
          id: 'all-day',
          title: 'Evento todo el día',
          startDate: today,
          endDate: today,
          allDay: true,
          createdAt: today,
          updatedAt: today,
        ),
        Event(
          id: 'late',
          title: 'Tarde',
          startDate: DateTime(today.year, today.month, today.day, 15),
          createdAt: today,
          updatedAt: today,
        ),
        Event(
          id: 'early',
          title: 'Temprano',
          startDate: DateTime(today.year, today.month, today.day, 9),
          createdAt: today,
          updatedAt: today,
        ),
      ]);
      final events = EventsProvider(storage: storage);
      await events.loadEvents();
      final configs = EventTypeConfigsProvider(storage: storage);
      await configs.loadConfigs();
      final tasks = TasksProvider(storage: storage);
      await tasks.loadTasks();
      final projects = ProjectsProvider(storage: storage);
      await projects.loadProjects();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.setShowHolidays(false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => const [],
      );

      await tester.pumpWidget(
        _wrap(
          storage: storage,
          settings: settings,
          holidays: holidays,
          events: events,
          configs: configs,
          tasks: tasks,
          projects: projects,
        ),
      );
      await tester.pumpAndSettle();

      // No permanent day panel; the month grid shows a real event chip.
      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsNothing);
      expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.byIcon(Icons.calendar_today_outlined),
            matching: find.byType(Container),
          ),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('${today.day}'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsOneWidget);
      expect(find.text('Eventos (3)'), findsOneWidget);

      final allDayY = tester.getTopLeft(find.text('Evento todo el día')).dy;
      final earlyY = tester.getTopLeft(find.text('Temprano')).dy;
      final lateY = tester.getTopLeft(find.text('Tarde')).dy;
      expect(allDayY, lessThan(earlyY));
      expect(earlyY, lessThan(lateY));

      // Multi-selection from the sheet works as before (long press an event).
      await tester.longPress(find.byType(SelectableCard).first);
      await tester.pumpAndSettle();
      final selectionL10n = AppLocalizations.of(
        tester.element(find.byType(CalendarScreen)),
      );
      expect(
        find.text(selectionL10n.selectionHeaderSummary(1)),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(selectionL10n.cancel));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('calendar-day-sheet-handle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsNothing);

      // Dragging all the way down closes the sheet without layout overflow.
      await tester.tap(find.text('${today.day}'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('calendar-day-sheet')),
        const Offset(0, 700),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('calendar-view-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semana').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-time-grid')), findsOneWidget);
      expect(find.text('Temprano'), findsOneWidget);
      expect(find.text('Tarde'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('calendar-view-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agenda').last);
      await tester.pumpAndSettle();
      expect(find.text('Próximos eventos'), findsOneWidget);
      expect(find.text('Temprano'), findsOneWidget);
      expect(find.text('Tarde'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
    },
  );

  testWidgets(
    'holidays, combined micro-chips, overflow and filters fit a narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final month = DateTime(now.year, now.month, 1);
      final day = DateTime(month.year, month.month, 21);
      final storage = MockStorageService();
      await storage.saveEvents([
        Event(
          id: 'meeting',
          title: 'Reunión de equipo - Demo UI',
          location: 'Sala 2',
          startDate: DateTime(day.year, day.month, day.day, 16),
          endDate: DateTime(day.year, day.month, day.day, 17),
          createdAt: day,
          updatedAt: day,
        ),
      ]);
      await storage.saveTasks([
        Task(
          id: 'sprint',
          title: 'Revisar sprint final Second Brain',
          priority: TaskPriority.high,
          dueDate: DateTime(day.year, day.month, day.day, 10),
          dateOnlyDueOverride: false,
          createdAt: day,
          updatedAt: day,
        ),
        Task(
          id: 'other-day',
          title: 'Tarea en otro día',
          dueDate: DateTime(day.year, day.month, day.day + 1, 23, 59),
          dateOnlyDueOverride: false,
          createdAt: day,
          updatedAt: day,
        ),
      ]);
      await storage.saveProjects([
        Project(
          id: 'app',
          title: 'Second Brain',
          deadline: day,
          createdAt: day,
          updatedAt: day,
        ),
      ]);
      final events = EventsProvider(storage: storage);
      await events.loadEvents();
      final configs = EventTypeConfigsProvider(storage: storage);
      await configs.loadConfigs();
      final tasks = TasksProvider(storage: storage);
      await tasks.loadTasks();
      final projects = ProjectsProvider(storage: storage);
      await projects.loadProjects();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => [
          PublicHoliday(
            date: DateTime(year, month.month, 6),
            name: 'Constitution Day',
            localName: 'Día de la Constitución',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
          PublicHoliday(
            date: DateTime(year, month.month, 8),
            name: 'Immaculate Conception',
            localName: 'Inmaculada',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
          PublicHoliday(
            date: DateTime(year, month.month, 25),
            name: 'Christmas Day',
            localName: 'Navidad',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
        ],
      );
      await holidays.loadHolidays('ES', month.year);

      await tester.pumpWidget(
        _wrap(
          storage: storage,
          settings: settings,
          holidays: holidays,
          events: events,
          configs: configs,
          tasks: tasks,
          projects: projects,
        ),
      );
      await tester.pumpAndSettle();

      // Every holiday shares the same red number, icon and Festivo badge.
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.byIcon(Icons.celebration_rounded), findsNWidgets(3));
      expect(find.text('Festivo'), findsNothing);

      // Three active categories overflow into a +N counter on a narrow cell.
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsWidgets);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.byIcon(Icons.folder_rounded), findsWidgets);

      await tester.tap(find.text('${day.day}'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsOneWidget);
      expect(
        find.text(DateFormat('d MMMM yyyy', 'es').format(day)),
        findsOneWidget,
      );
      expect(find.text('Tareas (1)'), findsOneWidget);
      expect(find.text('Revisar sprint final Second Brain'), findsOneWidget);
      expect(find.text('Eventos (1)'), findsOneWidget);
      expect(find.text('Reunión de equipo - Demo UI'), findsOneWidget);
      expect(find.text('Proyectos (1)'), findsOneWidget);

      // Multi-selection must include tasks and projects, not just events.
      await tester.ensureVisible(find.byType(SelectableCard).at(1));
      await tester.pumpAndSettle();
      await tester.longPress(find.byType(SelectableCard).at(1));
      await tester.pumpAndSettle();
      final selL10n = AppLocalizations.of(
        tester.element(find.byType(CalendarScreen)),
      );
      expect(find.text(selL10n.selectionHeaderSummary(1)), findsOneWidget);
      await tester.ensureVisible(find.byType(SelectableCard).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SelectableCard).last);
      await tester.pumpAndSettle();
      expect(find.text(selL10n.selectionHeaderSummary(2)), findsOneWidget);
      await tester.tap(find.text(selL10n.selectAll));
      await tester.pumpAndSettle();
      // Only the three items visible on this day are selectable.
      expect(find.text(selL10n.selectionHeaderSummary(3)), findsOneWidget);
      await tester.tap(find.byTooltip(selL10n.cancel));
      await tester.pumpAndSettle();
      expect(find.text('Festivos del mes (3):'), findsOneWidget);
      expect(
        find.textContaining('6 dic · Día de la Constitución'),
        findsOneWidget,
      );

      // Order: Festivos -> Eventos -> Tareas -> Proyectos relacionados.
      final festivosY = tester
          .getTopLeft(find.text('Festivos del mes (3):'))
          .dy;
      final eventosY = tester.getTopLeft(find.text('Eventos (1)')).dy;
      final tareasY = tester.getTopLeft(find.text('Tareas (1)')).dy;
      final proyectosY = tester.getTopLeft(find.text('Proyectos (1)')).dy;
      expect(festivosY, lessThan(eventosY));
      expect(eventosY, lessThan(tareasY));
      expect(tareasY, lessThan(proyectosY));

      // Due date next to the task and richer metadata in the rows.
      expect(
        find.text(
          FormatPrefs.formatDateTime(
            DateTime(day.year, day.month, day.day, 10),
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Prioridad:'), findsNothing);
      expect(find.textContaining('Estimación:'), findsNothing);
      expect(find.textContaining('Tipo:'), findsNothing);
      expect(find.textContaining('Fecha creación:'), findsNothing);
      expect(find.textContaining('Sala 2'), findsNothing);

      // Expired due date is shown in red.
      final dueText = tester.widget<Text>(
        find.text(
          FormatPrefs.formatDateTime(
            DateTime(day.year, day.month, day.day, 10),
          ),
        ),
      );
      expect(
        dueText.style?.color,
        BrainColors.of(tester.element(find.byType(CalendarScreen))).dangerText,
      );
      expect(
        find.text(
          FormatPrefs.formatDateTime(
            DateTime(day.year, day.month, day.day, 10),
          ),
        ),
        findsOneWidget,
      );

      // Visibility chips are gone; search filters every record and icon.
      expect(find.text('Festivos'), findsNothing);
      expect(find.text('Tareas'), findsNothing);
      expect(find.text('Proyectos'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Reunión de equipo');
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsOneWidget);
      expect(find.text('Limpiar'), findsOneWidget);
      expect(find.text('Eventos (1)'), findsOneWidget);
      expect(find.text('Tareas (1)'), findsNothing);
      expect(find.text('Proyectos (8)'), findsNothing);
      expect(find.byIcon(Icons.folder_rounded), findsNothing);
      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsOneWidget);
      expect(find.text('Diciembre 2026'), findsOneWidget);
      // Holidays never disappear because of a text search.
      expect(find.text('Festivos del mes (3):'), findsOneWidget);
      expect(
        find.textContaining('6 dic · Día de la Constitución'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.celebration_rounded), findsNWidgets(4));

      await tester.ensureVisible(find.text('Limpiar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Limpiar'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNothing);

      // Clearing right after a new keystroke cancels the pending debounce.
      await tester.enterText(find.byType(TextField).first, 'Otro');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'XYZ');
      await tester.tap(find.text('Limpiar'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
    },
  );

  testWidgets(
    'a day packed with many events, tasks and projects scrolls without collapsing',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final day = DateTime(now.year, now.month, 28);
      final storage = MockStorageService();
      await storage.saveEvents([
        for (var i = 0; i < 60; i++)
          Event(
            id: 'event-$i',
            title: i == 0 ? 'X' * 80 : 'Evento de prueba número $i',
            startDate: DateTime(day.year, day.month, day.day, 8 + (i % 10)),
            endDate: DateTime(day.year, day.month, day.day, 9 + (i % 10)),
            createdAt: day,
            updatedAt: day,
          ),
      ]);
      await storage.saveTasks([
        for (var i = 0; i < 120; i++)
          Task(
            id: 'task-$i',
            title: i == 0 ? 'Y' * 80 : 'Tarea de prueba número $i',
            dueDate: DateTime(day.year, day.month, day.day, 10),
            dateOnlyDueOverride: false,
            createdAt: day,
            updatedAt: day,
          ),
      ]);
      await storage.saveProjects([
        for (var i = 0; i < 8; i++)
          Project(
            id: 'project-$i',
            title: 'Proyecto de prueba número $i',
            deadline: day,
            createdAt: day,
            updatedAt: day,
          ),
      ]);
      final events = EventsProvider(storage: storage);
      await events.loadEvents();
      final configs = EventTypeConfigsProvider(storage: storage);
      await configs.loadConfigs();
      final tasks = TasksProvider(storage: storage);
      await tasks.loadTasks();
      final projects = ProjectsProvider(storage: storage);
      await projects.loadProjects();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.setShowHolidays(false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => const [],
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: _wrap(
            storage: storage,
            settings: settings,
            holidays: holidays,
            events: events,
            configs: configs,
            tasks: tasks,
            projects: projects,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The grid cell stays compact with an overflow counter.
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsWidgets);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.byIcon(Icons.folder_rounded), findsWidgets);

      await tester.tap(find.text('${day.day}'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsOneWidget);
      expect(find.text('Tareas (120)'), findsOneWidget);
      expect(find.text('Eventos (60)'), findsOneWidget);
      expect(find.text('Proyectos (8)'), findsOneWidget);

      // Categories above 4 items collapse behind "Ver todos (+X)".
      expect(find.text('Ver todos (+116)'), findsOneWidget);
      expect(find.text('Ver todos (+56)'), findsOneWidget);
      expect(find.text('Ver todos (+4)'), findsOneWidget);

      final sheetWidget = tester.widget<DraggableScrollableSheet>(
        find.byKey(const ValueKey('calendar-day-sheet-scroller')),
      );
      expect(sheetWidget.minChildSize, 0.0);
      expect(sheetWidget.maxChildSize, inInclusiveRange(0.72, 0.78));

      // Dragging the handle up cannot push the sheet past maxChildSize.
      await tester.drag(
        find.byKey(const ValueKey('calendar-day-sheet-handle')),
        const Offset(0, -1200),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('calendar-day-sheet'))).dy,
        greaterThan(560 * (1 - 0.78)),
      );

      // Header stays pinned while the internal list scrolls.
      final scrollable = find.descendant(
        of: find.byKey(const ValueKey('calendar-day-sheet')),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(scrollable, const Offset(0, -600));
      await tester.pumpAndSettle();
      final headerY = tester
          .getTopLeft(find.text(DateFormat('d MMMM yyyy', 'es').format(day)))
          .dy;
      await tester.drag(scrollable, const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(
        tester
            .getTopLeft(find.text(DateFormat('d MMMM yyyy', 'es').format(day)))
            .dy,
        headerY,
      );

      // Expand projects and reach the last item.
      await tester.tap(find.text('Ver todos (+4)'));
      await tester.pumpAndSettle();
      expect(find.text('Mostrar menos'), findsOneWidget);
      await tester.drag(scrollable, const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(find.text('Proyecto de prueba número 7'), findsOneWidget);

      // Fullscreen toggle switches the icon and returns to the capped sheet.
      await tester.tap(
        find.byKey(const ValueKey('calendar-day-fullscreen-toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('calendar-day-fullscreen-toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.fullscreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
    },
  );

  testWidgets('date-only future task stays grey, not expired', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + 1, 9);
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'date-only',
        title: 'Tarea sin hora',
        dueDate: day,
        dateOnlyDueOverride: true,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final configs = EventTypeConfigsProvider(storage: storage);
    await configs.loadConfigs();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load(verifySecureStore: false);
    await settings.setShowHolidays(false);
    await settings.markSectionTipSeen('calendar');
    final holidays = HolidayProvider(fetch: (year, country) async => const []);

    await tester.pumpWidget(
      _wrap(
        storage: storage,
        settings: settings,
        holidays: holidays,
        events: events,
        configs: configs,
        tasks: tasks,
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('${day.day}').last);
    await tester.pumpAndSettle();

    final dateWidget = tester.widget<Text>(
      find.text(FormatPrefs.formatDateTime(day)),
    );
    expect(
      dateWidget.style?.color,
      BrainColors.of(tester.element(find.byType(CalendarScreen))).textSecondary,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await events.flush();
    settings.dispose();
    holidays.dispose();
    configs.dispose();
    events.dispose();
    tasks.dispose();
    projects.dispose();
  });
}
