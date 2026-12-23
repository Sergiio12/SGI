// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/game_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/gym_provider.dart';
import 'package:second_brain/providers/media_provider.dart';
import 'package:second_brain/providers/medications_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/parking_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/search_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/trips_provider.dart';
import 'package:second_brain/screen/search/search_screen.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets(
    'global search browses categories, filters and persists recents',
    (tester) async {
      final now = DateTime(2026, 12, 18);
      final storage = MockStorageService();
      await storage.saveTasks([
        Task(
          id: 'task-1',
          title: 'Plan alpha',
          status: TaskStatus.completed,
          createdAt: now,
          updatedAt: now,
        ),
        Task(id: 'task-2', title: 'Otra tarea', createdAt: now, updatedAt: now),
      ]);

      final tasks = TasksProvider(storage: storage);
      final projects = ProjectsProvider(storage: storage);
      final goals = GoalsProvider(storage: storage);
      final notes = NotesProvider(storage: storage);
      final tags = TagsProvider(storage: storage);
      final diary = DiaryProvider(storage: storage);
      final events = EventsProvider(storage: storage);
      final books = BooksProvider(storage: storage);
      final media = MediaProvider(storage: storage);
      final games = GameProvider(storage: storage);
      final trips = TripsProvider(storage: storage);
      final parking = ParkingProvider(storage: storage);
      final medications = MedicationsProvider(storage: storage);
      final gym = GymProvider(storage: storage);
      final finance = FinanceProvider(storage: storage);
      final search = SearchProvider();
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      await settings.load();

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TasksProvider>.value(value: tasks),
            ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
            ChangeNotifierProvider<GoalsProvider>.value(value: goals),
            ChangeNotifierProvider<NotesProvider>.value(value: notes),
            ChangeNotifierProvider<TagsProvider>.value(value: tags),
            ChangeNotifierProvider<DiaryProvider>.value(value: diary),
            ChangeNotifierProvider<EventsProvider>.value(value: events),
            ChangeNotifierProvider<BooksProvider>.value(value: books),
            ChangeNotifierProvider<MediaProvider>.value(value: media),
            ChangeNotifierProvider<GameProvider>.value(value: games),
            ChangeNotifierProvider<TripsProvider>.value(value: trips),
            ChangeNotifierProvider<ParkingProvider>.value(value: parking),
            ChangeNotifierProvider<MedicationsProvider>.value(
              value: medications,
            ),
            ChangeNotifierProvider<GymProvider>.value(value: gym),
            ChangeNotifierProvider<FinanceProvider>.value(value: finance),
            ChangeNotifierProvider<SearchProvider>.value(value: search),
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ],
          child: MaterialApp(
            locale: const Locale('es'),
            theme: BrainTheme.darkTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SearchScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Categorías'), findsOneWidget);

      // Tapping a category card browses that category without typing syntax.
      await tester.tap(find.text('Tareas'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('Plan alpha'), findsOneWidget);
      expect(find.text('Otra tarea'), findsOneWidget);
      expect(search.filter, SearchFilter.tasks);

      // Typing narrows the active category and saves the text query.
      await tester.enterText(find.byType(TextField), 'alpha');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(find.text('Plan alpha'), findsOneWidget);
      expect(find.text('Otra tarea'), findsNothing);
      expect(settings.recentSearches, contains('alpha'));

      // Operator chips open a value picker instead of inserting a bare prefix.
      await tester.tap(find.text('tipo:').first);
      await tester.pumpAndSettle();
      expect(find.text('Tipo'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Tareas'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, contains('tipo:tarea'));

      // Clearing returns to the initial state and keeps persisted recents.
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('Categorías'), findsOneWidget);
      expect(find.text('alpha'), findsOneWidget);

      // The filter icon opens a category picker sheet.
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Filtrar por categoría'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Proyectos'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(search.filter, SearchFilter.projects);
      expect(find.text('Mostrar todos los resultados'), findsOneWidget);

      await tester.tap(find.text('Mostrar todos los resultados'));
      await tester.pumpAndSettle();
      expect(search.filter, SearchFilter.all);
      expect(find.text('Categorías'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      settings.dispose();
      search.dispose();
      finance.dispose();
      gym.dispose();
      medications.dispose();
      parking.dispose();
      trips.dispose();
      games.dispose();
      media.dispose();
      books.dispose();
      events.dispose();
      diary.dispose();
      tags.dispose();
      notes.dispose();
      goals.dispose();
      projects.dispose();
      tasks.dispose();
    },
  );
}
