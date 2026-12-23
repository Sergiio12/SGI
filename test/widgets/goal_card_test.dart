// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/widgets/goal_card.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/mock_storage_service.dart';

Widget createTestWidget(Widget child) {
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(storage: InMemorySettingsStorage()),
        ),
        ChangeNotifierProvider<TagsProvider>(
          create: (_) =>
              TagsProvider(storage: MockStorageService() as IStorageService),
        ),
      ],
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('GoalCard', () {
    final baseGoal = Goal(
      id: '1',
      title: 'Test Goal Title',
      description: 'Test goal description',
      horizon: GoalHorizon.quarterly,
      targetValue: 100,
      currentValue: 50,
      metricLabel: 'Progress',
      createdAt: DateTime(2026, 5, 19),
      updatedAt: DateTime(2026, 5, 19),
    );

    testWidgets('renders title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(GoalCard(goal: baseGoal, projectCount: 3)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Test Goal Title'), findsOneWidget);
    });

    testWidgets('shows progress value', (tester) async {
      await tester.pumpWidget(
        createTestWidget(GoalCard(goal: baseGoal, projectCount: 3)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('50'), findsWidgets);
    });

    testWidgets('shows project count', (tester) async {
      await tester.pumpWidget(
        createTestWidget(GoalCard(goal: baseGoal, projectCount: 3)),
      );
      await tester.pumpAndSettle();

      // The folder icon plus a bare number are the only hint of how many
      // projects hang off the goal; without this assertion the test just
      // proved the card builds.
      expect(find.byIcon(Icons.folder_outlined), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      await tester.pumpWidget(
        createTestWidget(GoalCard(goal: baseGoal, projectCount: 0)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('0'),
        findsOneWidget,
        reason: 'a goal without projects still shows the zero',
      );
    });

    testWidgets('the metric stays readable at phone width', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        createTestWidget(GoalCard(goal: baseGoal, projectCount: 3)),
      );
      await tester.pumpAndSettle();

      final metric = find.text('Progress: 50 / 100');
      expect(metric, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(metric).didExceedMaxLines,
        isFalse,
        reason:
            'the project and time metadata used to squeeze the values '
            'until the card read "Progress: ..."',
      );
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        createTestWidget(
          GoalCard(goal: baseGoal, projectCount: 0, onTap: () => tapped = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Goal Title'));
      expect(tapped, isTrue);
    });

    testWidgets('the overflow menu exposes duplicate, favorite and share', (
      tester,
    ) async {
      var duplicated = 0;
      var favorite = 0;
      var shared = 0;
      await tester.pumpWidget(
        createTestWidget(
          GoalCard(
            goal: baseGoal,
            projectCount: 0,
            onEdit: () {},
            onDuplicate: () => duplicated++,
            onToggleFavorite: () => favorite++,
            onSharePdf: () => shared++,
            onDelete: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();

      expect(find.text('Duplicate'), findsOneWidget);
      expect(find.text('Add to favorites'), findsOneWidget);
      expect(find.text('Share PDF'), findsOneWidget);

      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();

      expect(duplicated, 1);
      expect(favorite, 0);
      expect(shared, 0);
    });
  });
}
