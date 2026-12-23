// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/dashboard/dashboard_calendar_widget.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('all seven days stay on one row on a 320 dp phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final tasks = TasksProvider(storage: MockStorageService());
    addTearDown(tasks.dispose);
    final monday = DateTime(2026, 10, 26);
    final weekDays = List.generate(
      7,
      (index) => monday.add(Duration(days: index)),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<TasksProvider>.value(
        value: tasks,
        child: MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CalendarWeekRibbon(
                selectedDate: monday,
                weekDays: weekDays,
                onDateSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final firstTop = tester.getTopLeft(find.text('26')).dy;
    for (final day in ['26', '27', '28', '29', '30', '31', '1']) {
      expect(find.text(day), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(day)).dy,
        closeTo(firstTop, 2),
        reason: 'day $day must sit on the same week row',
      );
    }
  });
}
