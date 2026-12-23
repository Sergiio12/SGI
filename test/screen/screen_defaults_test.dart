// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/diary/diary_screen.dart';
import 'package:second_brain/features/finance/presentation/finance_screen.dart';
import 'package:second_brain/screen/goals/goals_screen.dart';
import 'package:second_brain/screen/projects/projects_screen.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/mock_storage_service.dart';

Project _project(String id, String title, DateTime updatedAt) => Project(
  id: id,
  title: title,
  description: 'description-$id',
  emoji: '📁',
  colorValue: 0xFF2196F3,
  status: ProjectStatus.active,
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

/// Reading order: top to bottom, then left to right on the two-column grids.
bool _before(Offset a, Offset b) =>
    a.dy < b.dy || (a.dy == b.dy && a.dx < b.dx);

Goal _goal(String id, String title, DateTime updatedAt) => Goal(
  id: id,
  title: title,
  description: 'description-$id',
  horizon: GoalHorizon.quarterly,
  targetValue: 100,
  currentValue: 50,
  metricLabel: 'Progress',
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

void main() {
  late MockStorageService storage;
  late SettingsProvider settings;

  SettingsProvider buildSettings() => SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );

  testWidgets('projects open with the default sort preference applied', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    storage = MockStorageService();
    await storage.saveProjects([
      _project('p1', 'Alpha', DateTime(2026, 10, 1)),
      _project('p2', 'Bravo', DateTime(2026, 10, 2)),
      _project('p3', 'Charlie', DateTime(2026, 10, 3)),
    ]);
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tasks = TasksProvider(storage: storage);
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final tags = TagsProvider(storage: storage);
    settings = buildSettings();
    await settings.setScreenDefault('projects_sort', 'title');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ProjectsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final alpha = tester.getTopLeft(
      find.byKey(const ValueKey('project-card-p1')),
    );
    final bravo = tester.getTopLeft(
      find.byKey(const ValueKey('project-row-p2')),
    );
    final charlie = tester.getTopLeft(
      find.byKey(const ValueKey('project-row-p3')),
    );
    expect(_before(alpha, bravo), isTrue);
    expect(_before(bravo, charlie), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    projects.dispose();
    tasks.dispose();
    goals.dispose();
    tags.dispose();
  });

  testWidgets('goals open with the default sort preference applied', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    storage = MockStorageService();
    await storage.saveGoals([
      _goal('g1', 'Alpha', DateTime(2026, 10, 1)),
      _goal('g2', 'Bravo', DateTime(2026, 10, 2)),
      _goal('g3', 'Charlie', DateTime(2026, 10, 3)),
    ]);
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tasks = TasksProvider(storage: storage);
    final tags = TagsProvider(storage: storage);
    settings = buildSettings();
    await settings.setScreenDefault('goals_sort', 'title');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GoalsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final alpha = tester.getTopLeft(find.text('Alpha'));
    final bravo = tester.getTopLeft(find.text('Bravo'));
    final charlie = tester.getTopLeft(find.text('Charlie'));
    expect(_before(alpha, bravo), isTrue);
    expect(_before(bravo, charlie), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    goals.dispose();
    projects.dispose();
    tasks.dispose();
    tags.dispose();
  });

  testWidgets('finance opens in the view configured as default', (
    tester,
  ) async {
    storage = MockStorageService();
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    settings = buildSettings();
    await settings.setScreenDefault('finance_view', 'daily');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FinanceScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final dailyLabel = DateFormat.yMMMd('es').format(DateTime.now());
    expect(find.text(dailyLabel), findsOneWidget);
    expect(find.text(DateTime.now().year.toString()), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    finance.dispose();
  });

  testWidgets('diary opens in the view configured as default', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    storage = MockStorageService();
    final diary = DiaryProvider(storage: storage);
    await diary.loadEntries();
    settings = buildSettings();
    await settings.setScreenDefault('diary_view', 'week');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<DiaryProvider>.value(value: diary),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: DiaryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('diary-week-strip')), findsOneWidget);
    expect(find.byKey(const ValueKey('diary-calendar')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    diary.dispose();
  });
}
