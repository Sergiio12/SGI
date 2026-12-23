// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/goals/goals_screen.dart';
import 'package:second_brain/screen/goals/widgets/goals_overview.dart';
import 'package:second_brain/screen/projects/projects_screen.dart';
import 'package:second_brain/screen/projects/widgets/projects_overview.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  SettingsProvider settings() => SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );

  void phoneSize(WidgetTester tester, {double width = 390}) {
    tester.view.physicalSize = Size(width * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('project status filters stay on one row', (tester) async {
    phoneSize(tester);
    final projects = ProjectsProvider(storage: MockStorageService());
    await projects.loadProjects();
    final tasks = TasksProvider(storage: MockStorageService());
    final goals = GoalsProvider(storage: MockStorageService());
    final tags = TagsProvider(storage: MockStorageService());
    final settingsProvider = settings();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
          ),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ProjectsScreen()),
        ),
      ),
    );
    await tester.pump();

    final filters = find.byType(ProjectStatusFilters);
    expect(filters, findsOneWidget);
    expect(
      tester.getSize(filters).height,
      lessThan(60),
      reason: 'the status filters must keep every option in one row',
    );
    expect(
      find.descendant(of: filters, matching: find.text('Todos')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: filters, matching: find.text('En curso')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: filters, matching: find.text('En pausa')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: filters, matching: find.text('Completados')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    projects.dispose();
    tasks.dispose();
    goals.dispose();
    tags.dispose();
    settingsProvider.dispose();
  });

  testWidgets('goal horizon tabs stay on one row', (tester) async {
    phoneSize(tester, width: 700);
    final goals = GoalsProvider(storage: MockStorageService());
    await goals.loadGoals();
    final projects = ProjectsProvider(storage: MockStorageService());
    final tags = TagsProvider(storage: MockStorageService());
    final tasks = TasksProvider(storage: MockStorageService());
    final settingsProvider = settings();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
          ),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: GoalsScreen()),
        ),
      ),
    );
    await tester.pump();

    final tabs = find.byType(GoalsHorizonTabs);
    expect(tabs, findsOneWidget);
    expect(
      tester.getSize(tabs).height,
      lessThan(60),
      reason: 'the horizon tabs must keep every option in one row',
    );
    expect(find.text('Mensual'), findsOneWidget);
    expect(find.text('Trimestral'), findsOneWidget);
    expect(find.text('Anual'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    goals.dispose();
    projects.dispose();
    tags.dispose();
    tasks.dispose();
    settingsProvider.dispose();
  });
}
