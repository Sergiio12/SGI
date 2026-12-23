// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/game_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/media_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/trips_provider.dart';
import 'package:second_brain/screen/stats/stats_screen.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('the statistics hub exposes every module screen', (tester) async {
    final storage = MockStorageService();
    final tasks = TasksProvider(storage: storage);
    final projects = ProjectsProvider(storage: storage);
    final goals = GoalsProvider(storage: storage);
    final notes = NotesProvider(storage: storage);
    final finance = FinanceProvider(storage: storage);
    final media = MediaProvider(storage: storage);
    final games = GameProvider(storage: storage);
    final books = BooksProvider(storage: storage);
    final trips = TripsProvider(storage: storage);
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<MediaProvider>.value(value: media),
          ChangeNotifierProvider<GameProvider>.value(value: games),
          ChangeNotifierProvider<BooksProvider>.value(value: books),
          ChangeNotifierProvider<TripsProvider>.value(value: trips),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: Map<String, WidgetBuilder>.from(AppRoutes.routes)
            ..remove(AppRoutes.loading),
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Modules'), findsOneWidget);
    for (final module in [
      'Tasks',
      'Finance',
      'TV & Movies',
      'Books',
      'Trips',
      'Goals',
      'Projects',
      'Notes',
    ]) {
      expect(find.text(module), findsWidgets, reason: module);
    }

    await tester.ensureVisible(find.text('Finance').first);
    await tester.tap(find.text('Finance').first);
    await tester.pumpAndSettle();
    expect(find.text('Finance statistics'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    finance.dispose();
    media.dispose();
    games.dispose();
    books.dispose();
    trips.dispose();
    tasks.dispose();
    projects.dispose();
    goals.dispose();
    notes.dispose();
  });
}
