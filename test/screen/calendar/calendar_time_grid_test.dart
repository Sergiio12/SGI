// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/screen/calendar/calendar_time_grid.dart';
import 'package:second_brain/utils/format_prefs.dart';

Event _event({
  required String id,
  required String title,
  required DateTime start,
  DateTime? end,
  bool allDay = false,
}) {
  return Event(
    id: id,
    title: title,
    startDate: start,
    endDate: end,
    allDay: allDay,
    createdAt: start,
    updatedAt: start,
  );
}

Future<void> _pumpGrid(
  WidgetTester tester, {
  required List<DateTime> days,
  required DateTime selectedDate,
  required Map<DateTime, List<Event>> eventsByDay,
  Map<DateTime, List<CalendarAllDayChip>> chipsByDay = const {},
  ValueChanged<DateTime>? onCreateEventAt,
  void Function(DateTime start, DateTime end)? onCreateEventRange,
  ValueChanged<DateTime>? onOpenDay,
  ValueChanged<DateTime>? onCreateAllDayEvent,
  ValueChanged<DateTime>? onSelectDate,
  ValueChanged<Event>? onOpenEvent,
  double textScale = 1.0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: CalendarTimeGridView(
          days: days,
          selectedDate: selectedDate,
          eventsByDay: eventsByDay,
          allDayChipsByDay: chipsByDay,
          onOpenEvent: onOpenEvent ?? (_) {},
          onCreateEventAt: onCreateEventAt ?? (_) {},
          onCreateEventRange: onCreateEventRange,
          onOpenDay: onOpenDay ?? (_) {},
          onCreateAllDayEvent: onCreateAllDayEvent,
          onSelectDate: onSelectDate ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    FormatPrefs.timeFormat24h = true;
  });

  testWidgets(
    'week grid draws timed, all-day and extra items and opens events',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final day = DateTime(2030, 5, 6);
      final days = List<DateTime>.generate(
        7,
        (index) => DateTime(2030, 5, 6 + index),
      );
      final allDay = _event(
        id: 'all-day',
        title: 'All day event',
        start: day,
        end: day,
        allDay: true,
      );
      final timed = _event(
        id: 'timed',
        title: 'Timed event',
        start: DateTime(2030, 5, 6, 10),
        end: DateTime(2030, 5, 6, 11),
      );
      Event? opened;
      await _pumpGrid(
        tester,
        days: days,
        selectedDate: day,
        eventsByDay: {
          day: [allDay, timed],
        },
        chipsByDay: {
          day: const [
            CalendarAllDayChip(
              icon: Icons.calendar_today_outlined,
              color: Colors.grey,
              count: 2,
            ),
            CalendarAllDayChip(
              icon: Icons.check_rounded,
              color: Colors.blue,
              count: 1,
            ),
          ],
        },
        onOpenEvent: (event) => opened = event,
      );

      // All-day items collapse into icon + count chips instead of pills.
      expect(find.text('All day event'), findsNothing);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Timed event'), findsOneWidget);
      expect(find.text('10:00 – 11:00'), findsOneWidget);

      await tester.tap(find.text('Timed event'));
      await tester.pumpAndSettle();
      expect(opened?.id, 'timed');

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('tapping an empty slot creates a 15-minute snapped event', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    DateTime? created;
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: const {},
      onCreateEventAt: (date) => created = date,
    );

    final grid = find.byKey(const ValueKey('calendar-time-grid-tap'));
    expect(grid, findsOneWidget);
    // Third column (exact-fit 7-day width) at 10:22 snaps to 10:30.
    final dayWidth = tester.getSize(grid).width / 7;
    await tester.tapAt(
      tester.getTopLeft(grid) + Offset(2 * dayWidth + 20, 10.4 * 56),
    );
    await tester.pumpAndSettle();

    expect(created, isNotNull);
    expect(created!.year, 2030);
    expect(created!.month, 5);
    expect(created!.day, 8);
    expect(created!.hour, 10);
    expect(created!.minute, 30);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('long-press drag paints a snapped time range with live preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    DateTime? rangeStart;
    DateTime? rangeEnd;
    DateTime? singleTap;
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: const {},
      onCreateEventAt: (date) => singleTap = date,
      onCreateEventRange: (start, end) {
        rangeStart = start;
        rangeEnd = end;
      },
    );
    await tester.pumpAndSettle();

    final grid = find.byKey(const ValueKey('calendar-time-grid-tap'));
    final origin = tester.getTopLeft(grid);
    final dayWidth = tester.getSize(grid).width / 7;
    // Third column at 09:00, drag down to 10:30.
    final gesture = await tester.startGesture(
      origin + Offset(2 * dayWidth + 20, 9 * 56),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(origin + Offset(2 * dayWidth + 20, 10.5 * 56));
    await tester.pump();
    expect(find.byKey(const ValueKey('calendar-drag-preview')), findsOneWidget);
    expect(find.text('09:00 – 10:30'), findsOneWidget);

    // The preview follows the finger while dragging upward.
    await gesture.moveTo(origin + Offset(2 * dayWidth + 20, 8.25 * 56));
    await tester.pump();
    expect(find.text('08:15 – 09:00'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(rangeStart, DateTime(2030, 5, 8, 8, 15));
    expect(rangeEnd, DateTime(2030, 5, 8, 9));
    expect(singleTap, isNull);
    expect(find.byKey(const ValueKey('calendar-drag-preview')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'day headers select a day and all-day cells open the day details',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final day = DateTime(2030, 5, 6);
      final days = List<DateTime>.generate(
        7,
        (index) => DateTime(2030, 5, 6 + index),
      );
      DateTime? selected;
      DateTime? openDay;
      DateTime? allDayCreated;
      await _pumpGrid(
        tester,
        days: days,
        selectedDate: day,
        eventsByDay: const {},
        onSelectDate: (date) => selected = date,
        onOpenDay: (date) => openDay = date,
        onCreateAllDayEvent: (date) => allDayCreated = date,
      );

      await tester.tap(
        find.byKey(const ValueKey('calendar-day-header-2030-05-08')),
      );
      await tester.pumpAndSettle();
      expect(selected, DateTime(2030, 5, 8));

      await tester.tap(
        find.byKey(const ValueKey('calendar-allday-2030-05-08')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(openDay, DateTime(2030, 5, 8));

      await tester.longPress(
        find.byKey(const ValueKey('calendar-allday-2030-05-08')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(allDayCreated, DateTime(2030, 5, 8));

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('overlapping timed events split wide columns into lanes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: {
        day: [
          _event(
            id: 'a',
            title: 'Overlap A',
            start: DateTime(2030, 5, 6, 9),
            end: DateTime(2030, 5, 6, 11),
          ),
          _event(
            id: 'b',
            title: 'Overlap B',
            start: DateTime(2030, 5, 6, 10),
            end: DateTime(2030, 5, 6, 12),
          ),
        ],
      },
    );

    final a = find.byKey(const ValueKey('calendar-event-a-2030-05-06'));
    final b = find.byKey(const ValueKey('calendar-event-b-2030-05-06'));
    expect(a, findsOneWidget);
    expect(b, findsOneWidget);
    final aRect = tester.getRect(a);
    final bRect = tester.getRect(b);
    expect(aRect.left, lessThan(bRect.left));
    expect(aRect.width, lessThan(62));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('narrow week columns cascade overlapping events vertically', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: {
        day: [
          _event(
            id: 'a',
            title: 'Overlap A',
            start: DateTime(2030, 5, 6, 9),
            end: DateTime(2030, 5, 6, 11),
          ),
          _event(
            id: 'b',
            title: 'Overlap B',
            start: DateTime(2030, 5, 6, 10),
            end: DateTime(2030, 5, 6, 12),
          ),
        ],
      },
    );
    final aRect = tester.getRect(
      find.byKey(const ValueKey('calendar-event-a-2030-05-06')),
    );
    final bRect = tester.getRect(
      find.byKey(const ValueKey('calendar-event-b-2030-05-06')),
    );
    expect(aRect.left, bRect.left);
    expect(aRect.width, greaterThan(40));
    expect(bRect.top, greaterThan(aRect.top));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('week grid has no overflow at large text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: {
        day: [
          _event(
            id: 'all-day',
            title: 'A very long all day event title',
            start: day,
            end: day,
            allDay: true,
          ),
          _event(
            id: 'timed',
            title: 'A very long timed event title that must ellipsize',
            start: DateTime(2030, 5, 6, 9),
            end: DateTime(2030, 5, 6, 10),
          ),
        ],
      },
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(
      find.text('A very long timed event title that must ellipsize'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('grid uses category colors for events, tasks and projects', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final nextDay = DateTime(2030, 5, 7);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    final palette = BrainColors.dark();
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: {
        day: [
          _event(
            id: 'ad',
            title: 'All day event',
            start: day,
            end: day,
            allDay: true,
          ),
        ],
      },
      chipsByDay: {
        day: [
          CalendarAllDayChip(
            icon: Icons.calendar_today_outlined,
            color: palette.textSecondary,
            count: 1,
          ),
          CalendarAllDayChip(
            icon: Icons.check_rounded,
            color: palette.blue,
            count: 3,
          ),
        ],
        nextDay: [
          CalendarAllDayChip(
            icon: Icons.folder_rounded,
            color: palette.purple,
            count: 2,
          ),
        ],
      },
    );
    // Month-style chips keep gray / blue / purple category tints.
    for (final entry in [
      (icon: Icons.calendar_today_outlined, color: palette.textSecondary),
      (icon: Icons.check_rounded, color: palette.blue),
      (icon: Icons.folder_rounded, color: palette.purple),
    ]) {
      final chip =
          find
                  .ancestor(
                    of: find.byIcon(entry.icon),
                    matching: find.byType(Container),
                  )
                  .evaluate()
                  .first
                  .widget
              as Container;
      expect(
        (chip.decoration! as BoxDecoration).color,
        entry.color.withValues(alpha: 0.24),
      );
    }
  });

  testWidgets('day header strip fits at large text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = DateTime(2030, 5, 6);
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(2030, 5, 6 + index),
    );
    await _pumpGrid(
      tester,
      days: days,
      selectedDate: day,
      eventsByDay: const {},
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
