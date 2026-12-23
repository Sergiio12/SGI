// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/widgets/project_card.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/mock_storage_service.dart';

Widget createTestWidget(Widget child) {
  final storage = MockStorageService();
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(storage: InMemorySettingsStorage()),
        ),
        ChangeNotifierProvider<ProjectsProvider>(
          create: (_) => ProjectsProvider(
            storage: storage as IStorageService,
          ),
        ),
        ChangeNotifierProvider<TagsProvider>(
          create: (_) => TagsProvider(
            storage: storage as IStorageService,
          ),
        ),
        ChangeNotifierProvider<TasksProvider>(
          create: (_) => TasksProvider(
            storage: storage as IStorageService,
          ),
        ),
      ],
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('ProjectCard', () {
    final baseProject = Project(
      id: '1',
      title: 'Test Project',
      description: 'Project description',
      emoji: '📁',
      colorValue: 0xFF2196F3,
      status: ProjectStatus.active,
      createdAt: DateTime(2026, 5, 19),
      updatedAt: DateTime(2026, 5, 19),
    );

    testWidgets('renders title and emoji', (tester) async {
      await tester.pumpWidget(
        createTestWidget(ProjectCard(project: baseProject)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Test Project'), findsOneWidget);
      expect(find.text('📁'), findsOneWidget);
    });

    testWidgets('shows active status', (tester) async {
      await tester.pumpWidget(
        createTestWidget(ProjectCard(project: baseProject)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Active'), findsWidgets);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        createTestWidget(ProjectCard(
          project: baseProject,
          onTap: () => tapped = true,
        )),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Project'));
      expect(tapped, isTrue);
    });
  });

  group('ProjectCard localization', () {
    testWidgets('formats the deadline with the locale of the widget', (tester) async {
      final deadline = DateTime(2026, 6, 9);
      final project = Project(
        id: '2',
        title: 'Localized Project',
        description: 'Project description',
        emoji: '📁',
        colorValue: 0xFF2196F3,
        status: ProjectStatus.active,
        createdAt: DateTime(2026, 5, 19),
        updatedAt: DateTime(2026, 5, 19),
        deadline: deadline,
      );

      await tester.pumpWidget(createTestWidget(ProjectCard(project: project)));
      await tester.pumpAndSettle();

      // 'en' is the locale the test MaterialApp resolves to, so the card must
      // render the English short month even though `Intl.defaultLocale` is not
      // set by the app root in a widget test. Before the fix the card relied on
      // that global and on the day-first 'dd MMM' pattern.
      expect(find.text(DateFormat('dd MMM', 'en').format(deadline)), findsWidgets);
      expect(find.text(DateFormat('dd/MM', 'en').format(deadline)), findsNothing);
    });

    testWidgets('labels the mini stats in the active language', (tester) async {
      await tester.pumpWidget(
        createTestWidget(ProjectCard(project: Project(
          id: '3',
          title: 'Stats Project',
          description: 'Project description',
          emoji: '📁',
          colorValue: 0xFF2196F3,
          status: ProjectStatus.active,
          createdAt: DateTime(2026, 5, 19),
          updatedAt: DateTime(2026, 5, 19),
        ))),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Tasks'), findsWidgets);
      expect(find.textContaining('Notes'), findsWidgets);
      expect(find.textContaining('tareas'), findsNothing);
      expect(find.textContaining('notas'), findsNothing);
    });
  });
}
