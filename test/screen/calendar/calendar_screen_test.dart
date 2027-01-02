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
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/holiday_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';
import 'package:second_brain/services/holiday_service.dart';
import 'package:second_brain/utils/calendar_day.dart';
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
  required GoalsProvider goals,
  Widget child = const CalendarScreen(),
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TasksProvider>.value(value: tasks),
      ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
      ChangeNotifierProvider<GoalsProvider>.value(value: goals),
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
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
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
          goals: goals,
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

      await tester.tap(
        find.byKey(
          ValueKey(
            'calendar-day-number-${today.toIso8601String().substring(0, 10)}',
          ),
        ),
      );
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
      await tester.tap(
        find.byKey(
          ValueKey(
            'calendar-day-number-${today.toIso8601String().substring(0, 10)}',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('calendar-day-sheet')),
        const Offset(0, 700),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsNothing);

      // Segmented selector offers Mes / Semana / Día (no Agenda).
      expect(find.text('Mes'), findsOneWidget);
      expect(find.text('Agenda'), findsNothing);
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-time-grid')), findsOneWidget);
      expect(find.text('Temprano'), findsOneWidget);
      expect(find.text('Tarde'), findsOneWidget);

      // Day view shows a 7-day indicator strip centred on the selected day.
      await tester.tap(find.text('Día'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-time-grid')), findsOneWidget);
      final dayLabel = DateFormat.MMMMEEEEd('es').format(today);
      final capitalized =
          '${dayLabel.substring(0, 1).toUpperCase()}${dayLabel.substring(1)} ${today.year}';
      expect(find.text(capitalized), findsOneWidget);
      String headerKey(DateTime d) =>
          'calendar-day-header-${d.year}-${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
      for (var offset = -3; offset <= 3; offset++) {
        final header = find.byKey(
          ValueKey(headerKey(today.add(Duration(days: offset)))),
        );
        expect(header, findsOneWidget);
        // Day view's 7-day strip matches week view: no category icons.
        expect(
          find.descendant(
            of: header,
            matching: find.byIcon(Icons.calendar_today_outlined),
          ),
          findsNothing,
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
      goals.dispose();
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
          estimatedHours: 0.75,
          projectId: 'app',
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
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      await storage.saveGoals([
        Goal(
          id: 'beta',
          title: 'Lanzar beta de Second Brain',
          horizon: GoalHorizon.monthly,
          currentValue: 60,
          targetValue: 100,
          projectIds: const ['app'],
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
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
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
          goals: goals,
        ),
      );
      await tester.pumpAndSettle();

      // Every holiday shares the same red number, icon and Festivo badge.
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.byIcon(Icons.celebration_rounded), findsNWidgets(3));
      expect(find.text('Festivo'), findsNothing);

      // Events, tasks and projects show their own untruncated micro-chips.
      expect(find.byIcon(Icons.check_rounded), findsWidgets);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.byIcon(Icons.folder_rounded), findsWidgets);
      expect(find.byIcon(Icons.flag_rounded), findsNothing);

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
      // Project is a calendar category and also a metadata tag on the task.
      expect(find.text('Second Brain'), findsNWidgets(2));
      expect(find.text('Alta'), findsOneWidget);
      expect(find.text('Est. 45 min'), findsOneWidget);
      // Every sheet card shares the same surface; only the leading icon differs.
      final cardSurface = BrainColors.of(
        tester.element(find.byType(CalendarScreen)),
      ).cardElevated;
      for (final element in find.byType(SelectableCard).evaluate()) {
        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(material.color, cardSurface);
      }
      final palette = BrainColors.of(
        tester.element(find.byType(CalendarScreen)),
      );
      // Category color on title and icon (blue tasks, purple projects,
      // gray events); tags stay neutral and there is no side bar.
      expect(
        tester
            .widget<Text>(find.text('Revisar sprint final Second Brain'))
            .style
            ?.color,
        palette.readableText(palette.blue),
      );
      expect(
        tester
            .widget<Text>(find.text('Reunión de equipo - Demo UI'))
            .style
            ?.color,
        palette.readableText(palette.textSecondary),
      );
      expect(find.byIcon(Icons.edit_note_rounded), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.byIcon(Icons.folder_rounded), findsWidgets);
      expect(find.text('Otro'), findsOneWidget);
      expect(find.text('16:00 – 17:00 (1 h)'), findsOneWidget);
      expect(find.textContaining('Sala 2'), findsOneWidget);
      // All card tags (events, tasks, projects) are transparent inline
      // icon+label rows, not decorated background pills.
      for (final label in ['Otro', 'Est. 45 min', 'Progreso 0%']) {
        expect(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (w) => w is Padding && w.child is Row,
            ),
          ),
          findsWidgets,
        );
      }
      // Project deadline includes the time, like task due dates.
      expect(find.text(FormatPrefs.formatDateTime(day)), findsWidgets);
      expect(find.text('Proyectos (1)'), findsOneWidget);
      // Section headers share their category colour (gray / blue / purple).

      expect(
        tester.widget<Text>(find.text('Eventos (1)')).style?.color,
        palette.readableText(palette.textSecondary),
      );
      expect(
        tester.widget<Text>(find.text('Tareas (1)')).style?.color,
        palette.readableText(palette.blue),
      );
      expect(
        tester.widget<Text>(find.text('Proyectos (1)')).style?.color,
        palette.readableText(palette.purple),
      );

      // Multi-selection must include events, tasks and projects.
      await tester.ensureVisible(find.byType(SelectableCard).at(1));
      await tester.pumpAndSettle();
      await tester.longPress(find.byType(SelectableCard).at(1));
      await tester.pumpAndSettle();
      final selL10n = AppLocalizations.of(
        tester.element(find.byType(CalendarScreen)),
      );
      expect(find.text(selL10n.selectionHeaderSummary(1)), findsOneWidget);
      await tester.ensureVisible(find.byType(SelectableCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SelectableCard).first);
      await tester.pumpAndSettle();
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
      // Holiday chips keep a red tint with luminance-driven black/white ink.
      final holidayChip = tester.widget<Container>(
        find
            .ancestor(
              of: find.textContaining('6 dic · Día de la Constitución'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (holidayChip.decoration! as BoxDecoration).color,
        isNot(Colors.transparent),
      );
      final holidayInk = tester.widget<Text>(
        find.textContaining('6 dic · Día de la Constitución'),
      );
      expect(holidayInk.style?.color, Colors.white);

      // Order: Festivos -> Eventos -> Tareas -> Proyectos.
      final festivosY = tester
          .getTopLeft(find.text('Festivos del mes (3):'))
          .dy;
      final eventosY = tester.getTopLeft(find.text('Eventos (1)')).dy;
      final tareasY = tester.getTopLeft(find.text('Tareas (1)')).dy;
      final proyectosY = tester.getTopLeft(find.text('Proyectos (1)')).dy;
      expect(festivosY, lessThan(eventosY));
      expect(eventosY, lessThan(tareasY));
      expect(tareasY, lessThan(proyectosY));

      // All tags share the same neutral color (white in dark mode).
      final dueText = tester.widget<Text>(
        find.text(
          FormatPrefs.formatDateTime(
            DateTime(day.year, day.month, day.day, 10),
          ),
        ),
      );
      expect(dueText.style?.color, Colors.white);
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
      expect(find.text('Objetivos (1)'), findsNothing);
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

      // Goals belong to their horizon closing day with progress and links.
      await tester.tap(find.byKey(const ValueKey('calendar-day-sheet-handle')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('${monthEnd.day}').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('${monthEnd.day}').first);
      await tester.pumpAndSettle();
      expect(find.text('Objetivos (1)'), findsOneWidget);
      expect(find.text('Lanzar beta de Second Brain'), findsOneWidget);
      expect(find.text('Progreso 60%'), findsOneWidget);
      expect(find.text('Mensual'), findsOneWidget);
      expect(find.text('Second Brain'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
      goals.dispose();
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
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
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
            goals: goals,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The grid cell stays compact with an overflow counter.
      expect(find.byIcon(Icons.check_rounded), findsWidgets);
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
      goals.dispose();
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
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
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
        goals: goals,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('${day.day}').last);
    await tester.pumpAndSettle();

    final dateWidget = tester.widget<Text>(
      find.text(FormatPrefs.formatDateTime(day)),
    );
    expect(dateWidget.style?.color, Colors.white);

    await tester.pumpWidget(const SizedBox.shrink());
    await events.flush();
    settings.dispose();
    holidays.dispose();
    configs.dispose();
    events.dispose();
    tasks.dispose();
    projects.dispose();
  });
  testWidgets('repeating and non-repeating events share one calendar icon', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, 21);
    final storage = MockStorageService();
    await storage.saveEvents([
      Event(
        id: 'daily',
        title: 'Reunión diaria',
        startDate: DateTime(day.year, day.month, day.day, 9),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.daily,
          count: 3,
        ),
        createdAt: day,
        updatedAt: day,
      ),
      Event(
        id: 'once',
        title: 'Evento puntual',
        startDate: DateTime(day.year, day.month, day.day + 1, 12),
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
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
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
        goals: goals,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.repeat_rounded), findsNothing);
    // All events use the same icon; the chip shows the combined count.
    Finder cellOf(DateTime d) => find.ancestor(
      of: find.text('${d.day}').first,
      matching: find.byType(AnimatedContainer),
    );
    Finder eventChip(DateTime d) => find.descendant(
      of: cellOf(d),
      matching: find.byIcon(Icons.calendar_today_outlined),
    );
    expect(eventChip(day), findsOneWidget);
    expect(eventChip(day.add(const Duration(days: 1))), findsOneWidget);
    expect(eventChip(day.add(const Duration(days: 2))), findsOneWidget);
    final mixedDay = day.add(const Duration(days: 1));
    expect(
      find.descendant(of: cellOf(mixedDay), matching: find.text('2')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await events.flush();
    settings.dispose();
    holidays.dispose();
    configs.dispose();
    events.dispose();
    tasks.dispose();
    projects.dispose();
    goals.dispose();
  });

  testWidgets(
    'month grid with 3 chips, holiday today and narrow phone has no overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final storage = MockStorageService();
      await storage.saveEvents([
        Event(
          id: 'once',
          title: 'Puntual',
          startDate: DateTime(today.year, today.month, today.day, 9),
          createdAt: today,
          updatedAt: today,
        ),
        Event(
          id: 'daily',
          title: 'Diaria',
          startDate: DateTime(today.year, today.month, 1, 9),
          recurrence: const RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
          ),
          createdAt: today,
          updatedAt: today,
        ),
      ]);
      await storage.saveTasks([
        Task(
          id: 't',
          title: 'Tarea',
          dueDate: today,
          createdAt: today,
          updatedAt: today,
        ),
      ]);
      await storage.saveProjects([
        Project(
          id: 'p',
          title: 'Proyecto',
          deadline: today,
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
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => [
          PublicHoliday(
            date: today,
            name: 'Today Holiday',
            localName: 'Hoy festivo',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
        ],
      );
      await holidays.loadHolidays('ES', today.year);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: _wrap(
            storage: storage,
            settings: settings,
            holidays: holidays,
            events: events,
            configs: configs,
            tasks: tasks,
            projects: projects,
            goals: goals,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final todayCell = find.ancestor(
        of: find.byKey(
          ValueKey(
            'calendar-day-number-${today.toIso8601String().substring(0, 10)}',
          ),
        ),
        matching: find.byType(AnimatedContainer),
      );
      expect(
        find.descendant(
          of: todayCell,
          matching: find.byIcon(Icons.celebration_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: todayCell,
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.repeat_rounded), findsNothing);
      expect(
        find.descendant(
          of: todayCell,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: todayCell,
          matching: find.byIcon(Icons.folder_rounded),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
      goals.dispose();
    },
  );

  testWidgets(
    'week view has empty gutters, full period title and count chips opening the day sheet',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final storage = MockStorageService();
      await storage.saveEvents([
        Event(
          id: 'ad',
          title: 'Evento todo el día',
          startDate: today,
          endDate: today,
          allDay: true,
          createdAt: today,
          updatedAt: today,
        ),
      ]);
      await storage.saveTasks([
        Task(
          id: 't1',
          title: 'Tarea sin hora',
          dueDate: DateTime(today.year, today.month, today.day, 23, 59),
          dateOnlyDueOverride: false,
          createdAt: today,
          updatedAt: today,
        ),
      ]);
      await storage.saveProjects([
        Project(
          id: 'p1',
          title: 'Proyecto 1',
          deadline: DateTime(today.year, today.month, today.day, 23, 59),
          createdAt: today,
          updatedAt: today,
        ),
        Project(
          id: 'p2',
          title: 'Proyecto 2',
          deadline: DateTime(today.year, today.month, today.day, 23, 59),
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
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => [
          PublicHoliday(
            date: today,
            name: 'Hoy festivo',
            localName: 'Hoy festivo',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
        ],
      );
      await holidays.loadHolidays('ES', today.year);

      await tester.pumpWidget(
        _wrap(
          storage: storage,
          settings: settings,
          holidays: holidays,
          events: events,
          configs: configs,
          tasks: tasks,
          projects: projects,
          goals: goals,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();

      // Holiday name sits in a red badge below the title, not in date cells.
      final palette = BrainColors.of(
        tester.element(find.byType(CalendarScreen)),
      );
      final badge = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Hoy festivo'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (badge.decoration! as BoxDecoration).color,
        palette.red.withValues(alpha: 0.16),
      );
      final todayHeader = find.byKey(
        ValueKey(
          'calendar-day-header-${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
        ),
      );
      expect(
        find.descendant(of: todayHeader, matching: find.text('Hoy festivo')),
        findsNothing,
      );

      // Empty gutter cells; the all-day row is always present.
      expect(find.text('Todo el día'), findsNothing);
      expect(find.text('UTC'), findsNothing);
      final cellKey = ValueKey(
        'calendar-allday-${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}',
      );
      expect(find.byKey(cellKey), findsOneWidget);
      final cell = find.byKey(cellKey);

      // Full period title including the year fits without ellipsis.
      final start = startOfWeek(today, weekStart: settings.weekStart);
      final end = addCalendarDays(start, 6);
      final monthDay = DateFormat.MMMd('es');
      final year = DateFormat.y('es');
      final expectedTitle = start.year == end.year
          ? '${monthDay.format(start)} – ${monthDay.format(end)} ${year.format(end)}'
          : '${monthDay.format(start)} ${year.format(start)} – ${monthDay.format(end)} ${year.format(end)}';
      final titleText = tester.widget<Text>(find.text(expectedTitle));
      expect(titleText.overflow, isNull);

      // Chips show icon + count per category, no stacked item titles.
      expect(
        find.descendant(of: cell, matching: find.text('Evento todo el día')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: cell,
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cell, matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cell, matching: find.byIcon(Icons.folder_rounded)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cell, matching: find.text('2')),
        findsOneWidget,
      );

      await tester.tap(cell);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('calendar-day-sheet')), findsOneWidget);
      expect(find.text('Eventos (1)'), findsOneWidget);
      expect(find.text('Tareas (1)'), findsOneWidget);
      expect(find.text('Proyectos (2)'), findsOneWidget);

      // Day view's header matches week view: one stacked chip column per day.
      await tester.tap(find.byKey(const ValueKey('calendar-day-sheet-handle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Día'));
      await tester.pumpAndSettle();
      final allDayCells = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.key is ValueKey &&
            (w.key as ValueKey).value.toString().startsWith('calendar-allday-'),
      );
      expect(allDayCells, findsNWidgets(7));
      final fitted = tester.widget<FittedBox>(
        find.descendant(of: cell, matching: find.byType(FittedBox)).first,
      );
      expect(fitted.child, isA<Column>());

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
      goals.dispose();
    },
  );

  testWidgets(
    'month cell shows holiday fill, accent selection and today circle',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final storage = MockStorageService();
      final events = EventsProvider(storage: storage);
      await events.loadEvents();
      final configs = EventTypeConfigsProvider(storage: storage);
      await configs.loadConfigs();
      final tasks = TasksProvider(storage: storage);
      await tasks.loadTasks();
      final projects = ProjectsProvider(storage: storage);
      await projects.loadProjects();
      final goals = GoalsProvider(storage: storage);
      await goals.loadGoals();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load(verifySecureStore: false);
      await settings.markSectionTipSeen('calendar');
      final holidays = HolidayProvider(
        fetch: (year, country) async => [
          PublicHoliday(
            date: today,
            name: 'Today holiday',
            localName: 'Hoy festivo',
            countryCode: 'ES',
            fixed: true,
            global: true,
          ),
        ],
      );
      await holidays.loadHolidays('ES', today.year);

      await tester.pumpWidget(
        _wrap(
          storage: storage,
          settings: settings,
          holidays: holidays,
          events: events,
          configs: configs,
          tasks: tasks,
          projects: projects,
          goals: goals,
        ),
      );
      await tester.pumpAndSettle();

      final colors = BrainColors.of(
        tester.element(find.byType(CalendarScreen)),
      );
      final holidayColor = Color(settings.preferences.holidayColorValue);
      final todayCell = find.ancestor(
        of: find.byKey(
          ValueKey(
            'calendar-day-number-${today.toIso8601String().substring(0, 10)}',
          ),
        ),
        matching: find.byType(AnimatedContainer),
      );
      final decoration =
          tester.widget<AnimatedContainer>(todayCell).decoration!
              as BoxDecoration;
      expect(decoration.color, holidayColor.withValues(alpha: 0.14));
      expect(decoration.border!.top.color, colors.accent);

      final circleFinder = find.descendant(
        of: todayCell,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              (w.decoration as BoxDecoration?)?.shape == BoxShape.circle,
        ),
      );
      expect(circleFinder, findsOneWidget);
      expect(
        (tester.widget<Container>(circleFinder).decoration! as BoxDecoration)
            .color,
        colors.accent,
      );
      expect(tester.getSize(circleFinder), const Size(26, 26));

      await tester.pumpWidget(const SizedBox.shrink());
      await events.flush();
      settings.dispose();
      holidays.dispose();
      configs.dispose();
      events.dispose();
      tasks.dispose();
      projects.dispose();
      goals.dispose();
    },
  );
}
