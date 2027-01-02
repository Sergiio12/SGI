// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/screen/tasks/task_agenda_view.dart';

Task _task(String id, String title, DateTime dueDate) => Task(
  id: id,
  title: title,
  dueDate: dueDate,
  createdAt: dueDate,
  updatedAt: dueDate,
);

void main() {
  testWidgets('week agenda shows the whole week and moves by weeks', (
    tester,
  ) async {
    // A week without today keeps the grid at the top instead of auto-scrolling
    // to the current hour.
    final selectedDay = DateTime(2030, 5, 6);
    final all = [
      _task('late', 'Late task', DateTime(2030, 5, 6, 11)),
      _task('early', 'Early task', DateTime(2030, 5, 6, 9)),
      _task('all-day', 'All day task', selectedDay),
      _task('next-week', 'Next week task', DateTime(2030, 5, 13, 9)),
    ];
    var selected = selectedDay;
    DateTime? created;

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return TaskAgendaView(
                selectedDate: selected,
                tasks: all,
                weekStart: DateTime.monday,
                onDateChanged: (date) => setState(
                  () => selected = DateTime(date.year, date.month, date.day),
                ),
                onOpenTask: (_) {},
                onSelectTask: (_) {},
                onCreateTaskAt: (date) => created = date,
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('All day task'), findsOneWidget);
    expect(find.text('Early task'), findsOneWidget);
    expect(find.text('Late task'), findsOneWidget);
    expect(find.text('Next week task'), findsNothing);

    final allDayY = tester.getTopLeft(find.text('All day task')).dy;
    final earlyY = tester.getTopLeft(find.text('Early task')).dy;
    final lateY = tester.getTopLeft(find.text('Late task')).dy;
    expect(allDayY, lessThan(earlyY));
    expect(earlyY, lessThan(lateY));

    final grid = find.byKey(const ValueKey('agenda-grid-tap'));
    await tester.tapAt(tester.getTopLeft(grid) + const Offset(10, 6.5 * 56));
    await tester.pumpAndSettle();
    expect(find.text('Nueva tarea'), findsOneWidget);
    await tester.tap(find.text('Nueva tarea'));
    await tester.pumpAndSettle();
    expect(created?.hour, 6);
    expect(created?.minute, 30);

    await tester.tap(find.byTooltip('Semana siguiente'));
    await tester.pumpAndSettle();

    expect(find.text('Early task'), findsNothing);
    expect(find.text('Next week task'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the time gutter stays visible while scrolling the week', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TaskAgendaView(
            selectedDate: now,
            tasks: const [],
            weekStart: DateTime.monday,
            onDateChanged: (_) {},
            onOpenTask: (_) {},
            onSelectTask: (_) {},
            onCreateTaskAt: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final hourLabel = find.text('10:00');
    expect(hourLabel, findsOneWidget);
    final gutterX = tester.getTopLeft(hourLabel).dx;

    await tester.dragFrom(const Offset(220, 420), const Offset(-180, 0));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(hourLabel).dx, closeTo(gutterX, 0.1));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('date-only tasks stay in the all-day row', (tester) async {
    final day = DateTime(2030, 5, 6);
    final all = [
      _task('all-day', 'All day task', day),
      _task('timed', 'Timed task', DateTime(2030, 5, 6, 9)),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TaskAgendaView(
            selectedDate: day,
            tasks: all,
            weekStart: DateTime.monday,
            onDateChanged: (_) {},
            onOpenTask: (_) {},
            onSelectTask: (_) {},
            onCreateTaskAt: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final allDayCell = find.byKey(
      const ValueKey('agenda-all-day-2030-05-06'),
    );
    expect(allDayCell, findsOneWidget);
    expect(
      find.descendant(of: allDayCell, matching: find.text('All day task')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: allDayCell, matching: find.text('Timed task')),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('month agenda shows the calendar grid', (tester) async {
    final selected = DateTime(2030, 5, 6);

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TaskAgendaView(
            selectedDate: selected,
            tasks: [
              _task('may', 'May task', DateTime(2030, 5, 6, 9)),
              _task('june', 'June task', DateTime(2030, 6, 10, 9)),
            ],
            weekStart: DateTime.monday,
            onDateChanged: (_) {},
            onOpenTask: (_) {},
            onSelectTask: (_) {},
            onCreateTaskAt: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();

    expect(find.text('Mes'), findsOneWidget);
    expect(find.text('Día'), findsNothing);
    expect(find.text('May task'), findsOneWidget);
    expect(find.text('June task'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });


  testWidgets('month agenda draws task bars for the selected month', (
    tester,
  ) async {
    final all = [
      _task('a', 'Month task', DateTime(2030, 5, 6, 9)),
      _task('b', 'Other month task', DateTime(2030, 6, 6, 9)),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TaskAgendaView(
            selectedDate: DateTime(2030, 5, 15),
            tasks: all,
            weekStart: DateTime.monday,
            onDateChanged: (_) {},
            onOpenTask: (_) {},
            onSelectTask: (_) {},
            onCreateTaskAt: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes').last);
    await tester.pumpAndSettle();

    expect(find.text('Month task'), findsOneWidget);
    expect(find.text('Other month task'), findsNothing);
    expect(find.text('6'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('month cells offer creating a task at 23:59 or opening the day', (
    tester,
  ) async {
    final selected = DateTime(2030, 5, 6);
    DateTime? created;
    var current = selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TaskAgendaView(
              selectedDate: current,
              tasks: const [],
              weekStart: DateTime.monday,
              onDateChanged: (date) => setState(
                () => current = DateTime(date.year, date.month, date.day),
              ),
              onOpenTask: (_) {},
              onSelectTask: (_) {},
              onCreateTaskAt: (date) => created = date,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();

    await tester.tapAt(tester.getCenter(find.text('10')));
    await tester.pumpAndSettle();
    expect(find.text('Nueva tarea'), findsOneWidget);
    expect(find.text('Ver día'), findsOneWidget);

    await tester.tap(find.text('Nueva tarea'));
    await tester.pumpAndSettle();
    expect(created, DateTime(2030, 5, 10, 23, 59));

    await tester.tapAt(tester.getCenter(find.text('12')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver día'));
    await tester.pumpAndSettle();
    expect(current, DateTime(2030, 5, 12));
    expect(find.text('Día'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('late 23:59 tasks stay scrollable and fully visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final all = [
      for (var i = 0; i < 3; i++)
        _task('late$i', 'Late task $i', DateTime(day.year, day.month, day.day, 23, 59)),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              const SizedBox(height: 160),
              Expanded(
                child: TaskAgendaView(
                  selectedDate: day,
                  tasks: all,
                  weekStart: DateTime.monday,
                  onDateChanged: (_) {},
                  onOpenTask: (_) {},
                  onSelectTask: (_) {},
                  onCreateTaskAt: (_) {},
                ),
              ),
              const SizedBox(height: 72),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final grid = find.byKey(const ValueKey('tasks-agenda'));
    await tester.drag(grid, const Offset(0, -2000));
    await tester.pumpAndSettle();

    final viewportBottom = tester.getBottomLeft(grid).dy;
    for (var i = 0; i < 3; i++) {
      final block = find.byKey(ValueKey('agenda-task-late$i'));
      expect(
        tester.getBottomLeft(block).dy,
        lessThanOrEqualTo(viewportBottom - 40),
      );
      expect(tester.getTopLeft(block).dy, greaterThan(0));
      // The painted card must fill its whole slot, not just its text height.
      expect(
        tester.getSize(
          find.descendant(of: block, matching: find.byType(Material)).first,
        ).height,
        greaterThanOrEqualTo(50),
      );
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('many overlapping tasks do not overflow narrow week lanes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final all = [
      for (var i = 0; i < 14; i++)
        _task('t$i', 'Overlapping task $i', DateTime(2030, 5, 6, 9)),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TaskAgendaView(
            selectedDate: day,
            tasks: all,
            weekStart: DateTime.monday,
            onDateChanged: (_) {},
            onOpenTask: (_) {},
            onSelectTask: (_) {},
            onCreateTaskAt: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('long press marks tasks for the batch selection', (tester) async {
    final day = DateTime(2030, 5, 6);
    final all = [
      // One in the morning: near the top of the viewport in the test surface.
      _task('a', 'Timed task', DateTime(2030, 5, 6, 1)),
      _task('b', 'All day task', day),
    ];
    var selectionMode = false;
    final selected = <String>{};
    var openCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return TaskAgendaView(
                selectedDate: day,
                tasks: all,
                weekStart: DateTime.monday,
                selectedTaskIds: selected,
                onDateChanged: (_) {},
                onOpenTask: (_) => openCount++,
                onSelectTask: (task) => setState(() {
                  if (selected.remove(task.id)) {
                    if (selected.isEmpty) selectionMode = false;
                  } else {
                    selectionMode = true;
                    selected.add(task.id);
                  }
                }),
                onToggleSelect: selectionMode
                    ? (task) => setState(() {
                        if (selected.remove(task.id)) {
                          if (selected.isEmpty) selectionMode = false;
                        } else {
                          selected.add(task.id);
                        }
                      })
                    : null,
                onCreateTaskAt: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Outside selection mode a tap opens the detail; no popup in between.
    await tester.tap(find.byKey(const ValueKey('agenda-task-a')));
    await tester.pumpAndSettle();
    expect(openCount, 1);

    // A long press takes the task into the batch selection.
    await tester.longPress(find.byKey(const ValueKey('agenda-task-a')));
    await tester.pumpAndSettle();
    expect(selected, {'a'});

    final block = find.byKey(const ValueKey('agenda-task-a'));
    expect(
      find.descendant(of: block, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );

    // Long pressing the all-day line selects it too, and it shows its own
    // check while selected.
    await tester.longPress(find.text('All day task'));
    await tester.pumpAndSettle();
    expect(selected, {'a', 'b'});
    final allDayCell = find.byKey(const ValueKey('agenda-all-day-2030-05-06'));
    expect(
      find.descendant(
        of: allDayCell,
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );

    // While selecting, a tap toggles the task instead of opening it.
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(selected, {'b'});
    expect(openCount, 1);
    expect(
      find.descendant(of: block, matching: find.byIcon(Icons.check_rounded)),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
