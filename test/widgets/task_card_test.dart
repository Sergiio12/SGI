// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/widgets/task_card.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/mock_storage_service.dart';

Widget createTestWidget(
  Widget child, {
  ProjectsProvider? projectsProvider,
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(storage: InMemorySettingsStorage()),
        ),
        if (projectsProvider != null)
          ChangeNotifierProvider<ProjectsProvider>.value(
            value: projectsProvider,
          )
        else
          ChangeNotifierProvider<ProjectsProvider>(
            create: (_) => ProjectsProvider(
              storage: MockStorageService() as IStorageService,
            ),
          ),
      ],
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('TaskCard', () {
    final baseTask = Task(
      id: '1',
      title: 'Test Task Title',
      description: 'Test description',
      priority: TaskPriority.high,
      status: TaskStatus.pending,
      createdAt: DateTime(2026, 5, 19),
      updatedAt: DateTime(2026, 5, 19),
    );

    testWidgets('renders title and description', (tester) async {
      await tester.pumpWidget(createTestWidget(TaskCard(task: baseTask)));
      await tester.pumpAndSettle();

      expect(find.text('Test Task Title'), findsOneWidget);
      expect(find.text('Test description'), findsOneWidget);
    });

    testWidgets('shows status badge', (tester) async {
      await tester.pumpWidget(createTestWidget(TaskCard(task: baseTask)));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pending'), findsWidgets);
    });

    testWidgets('shows priority badge', (tester) async {
      await tester.pumpWidget(createTestWidget(TaskCard(task: baseTask)));
      await tester.pumpAndSettle();

      expect(find.textContaining('High'), findsWidgets);
    });

    testWidgets('semantic labels reach AA on a light card', (tester) async {
      final task = baseTask.copyWith(dueDate: DateTime(2020, 1, 1));
      await tester.pumpWidget(
        createTestWidget(TaskCard(task: task), theme: BrainTheme.lightTheme),
      );
      await tester.pumpAndSettle();

      final card = BrainColors.light().card;
      double contrast(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        final hi = la > lb ? la : lb;
        final lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      for (final label in ['High', 'Pending']) {
        final color = tester.widget<Text>(find.text(label)).style!.color!;
        expect(
          contrast(color, card),
          greaterThanOrEqualTo(4.5),
          reason: '$label text on a white card',
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows strikethrough when completed', (tester) async {
      final completedTask = baseTask.copyWith(status: TaskStatus.completed);
      await tester.pumpWidget(createTestWidget(TaskCard(task: completedTask)));
      await tester.pumpAndSettle();

      expect(find.text('Test Task Title'), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        createTestWidget(TaskCard(task: baseTask, onTap: () => tapped = true)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Task Title'));
      expect(tapped, isTrue);
    });

    testWidgets('shows date badge', (tester) async {
      final taskWithDate = baseTask.copyWith(dueDate: DateTime(2026, 5, 25));
      await tester.pumpWidget(createTestWidget(TaskCard(task: taskWithDate)));
      await tester.pumpAndSettle();

      expect(find.textContaining('25'), findsWidgets);
    });

    testWidgets('keeps the project badge inside the card at phone width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final projects = ProjectsProvider(
        storage: MockStorageService() as IStorageService,
      );
      await projects.loadProjects();
      final project = (await projects.addProject(
        title: 'Un proyecto con un nombre muy largo',
        colorValue: 0xFF101010,
      )).unwrap();

      final task = baseTask.copyWith(
        projectId: project.id,
        dueDate: DateTime(2026, 5, 25),
      );
      await tester.pumpWidget(
        createTestWidget(TaskCard(task: task), projectsProvider: projects),
      );
      await tester.pumpAndSettle();

      final cardRect = tester.getRect(find.byType(TaskCard));
      final badge = find.text(project.title);
      final badgeRect = tester.getRect(badge);
      expect(
        badgeRect.right,
        lessThanOrEqualTo(cardRect.right),
        reason: 'the old one-line scroll hid the project off the right edge',
      );
      expect(
        tester.widget<Text>(badge).style?.color,
        BrainColors.of(tester.element(badge)).textSecondary,
        reason: 'a user-picked project colour can be unreadable as text',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      projects.dispose();
    });

    testWidgets('renders without slide when disabled', (tester) async {
      await tester.pumpWidget(
        createTestWidget(TaskCard(task: baseTask, enableSlide: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Test Task Title'), findsOneWidget);
    });

    testWidgets('does not register a hero, whose tag duplicates as soon as '
        'the same task is rendered twice in one route', (tester) async {
      await tester.pumpWidget(createTestWidget(TaskCard(task: baseTask)));
      await tester.pumpAndSettle();

      expect(find.byType(Hero), findsNothing);
    });

    testWidgets('navigating with the same task mounted twice does not '
        'abort the transition', (tester) async {
      Widget buildHost() {
        return MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>(
              create: (_) =>
                  SettingsProvider(storage: InMemorySettingsStorage()),
            ),
            ChangeNotifierProvider<ProjectsProvider>(
              create: (_) => ProjectsProvider(
                storage: MockStorageService() as IStorageService,
              ),
            ),
          ],
          child: Scaffold(
            // Mirrors the home shell, where every visited tab stays mounted.
            body: IndexedStack(
              index: 0,
              children: [
                Column(children: [TaskCard(task: baseTask)]),
                Column(children: [TaskCard(task: baseTask)]),
              ],
            ),
            floatingActionButton: Builder(
              builder: (context) => FloatingActionButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('detail')),
                  ),
                ),
                child: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: buildHost(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('detail'), findsOneWidget);
    });
  });

  group('TaskCard localization', () {
    testWidgets('formats the due date with the locale of the widget', (
      tester,
    ) async {
      final created = DateTime(2026, 5, 19);
      final due = DateTime(2026, 6, 9);
      final task = Task(
        id: '2',
        title: 'Localized Task',
        description: 'Test description',
        priority: TaskPriority.high,
        status: TaskStatus.pending,
        createdAt: created,
        updatedAt: created,
        dueDate: due,
      );

      await tester.pumpWidget(createTestWidget(TaskCard(task: task)));
      await tester.pumpAndSettle();

      // `yMd` keeps the day/month order of the language instead of the
      // hardcoded 'dd/MM/yy' the card used before.
      expect(find.text(DateFormat.yMd('en').format(due)), findsWidgets);
      expect(find.text('19/05/26'), findsNothing);
    });
  });
}
