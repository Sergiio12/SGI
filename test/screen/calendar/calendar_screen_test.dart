// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/holiday_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets(
    'month day list is chronological and switches to week and agenda',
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
      final holidays = HolidayProvider(
        fetch: (year, country) async => const [],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TasksProvider>.value(value: tasks),
            ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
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

      final allDayY = tester.getTopLeft(find.text('Evento todo el día')).dy;
      final earlyY = tester.getTopLeft(find.text('Temprano')).dy;
      final lateY = tester.getTopLeft(find.text('Tarde')).dy;
      expect(allDayY, lessThan(earlyY));
      expect(earlyY, lessThan(lateY));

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
}
