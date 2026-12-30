// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import 'calendar_count_chip.dart';

/// One category count shown in a week/day all-day cell (events, tasks or
/// projects), mirroring the month grid's icon + number chips.
class CalendarAllDayChip {
  const CalendarAllDayChip({
    required this.icon,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final int count;
}

/// Google Calendar-style week/day time grid for SGI events.
///
/// All-day and multi-day events sit in the pinned all-day row; timed events
/// are placed by start/end time with overlap lanes, a current-time line and a
/// tap-to-create slot snapped to 15 minutes.
class CalendarTimeGridView extends StatefulWidget {
  const CalendarTimeGridView({
    super.key,
    required this.days,
    required this.selectedDate,
    required this.eventsByDay,
    required this.allDayChipsByDay,
    required this.onOpenEvent,
    required this.onCreateEventAt,
    this.onCreateEventRange,
    required this.onOpenDay,
    this.onCreateAllDayEvent,
    required this.onSelectDate,
    this.focusTodaySignal = 0,
    this.headerDays,
  });

  final List<DateTime> days;
  final DateTime selectedDate;
  final Map<DateTime, List<Event>> eventsByDay;
  final Map<DateTime, List<CalendarAllDayChip>> allDayChipsByDay;
  final ValueChanged<Event> onOpenEvent;
  final ValueChanged<DateTime> onCreateEventAt;

  /// Fired when a long-press drag paints a time range in the grid. When null,
  /// the drag falls back to [onCreateEventAt].
  final void Function(DateTime start, DateTime end)? onCreateEventRange;
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<DateTime>? onCreateAllDayEvent;
  final ValueChanged<DateTime> onSelectDate;
  final int focusTodaySignal;

  /// Optional 7-day header strip centred on [selectedDate] (used in day view).
  final List<DateTime>? headerDays;

  @override
  State<CalendarTimeGridView> createState() => _CalendarTimeGridViewState();
}

class _CalendarTimeGridViewState extends State<CalendarTimeGridView> {
  static const double _hourHeight = 56;
  static const double _gutterWidth = 48;
  static const double _dayHeaderHeight = 58;
  static const double _allDayRowHeight = 56;

  final _verticalController = ScrollController();
  Timer? _nowTimer;
  int? _dragDayIndex;
  int? _dragAnchorMinutes;
  int? _dragStartMinutes;
  int? _dragEndMinutes;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToNow();
    _nowTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (widget.days.any((day) => _isSameDay(day, now))) setState(() {});
    });
  }

  @override
  void didUpdateWidget(CalendarTimeGridView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectionChanged = !_isSameDay(
      oldWidget.selectedDate,
      widget.selectedDate,
    );
    final signalChanged = oldWidget.focusTodaySignal != widget.focusTodaySignal;
    final daysChanged = !_sameDays(oldWidget.days, widget.days);
    if (selectionChanged || signalChanged || daysChanged) {
      _scheduleScrollToNow();
    }
  }

  @override
  void dispose() {
    _nowTimer?.cancel();
    _verticalController.dispose();
    super.dispose();
  }

  bool _sameDays(List<DateTime> a, List<DateTime> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_isSameDay(a[i], b[i])) return false;
    }
    return true;
  }

  void _scheduleScrollToNow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_verticalController.hasClients) return;
      final now = DateTime.now();
      final hasToday = widget.days.any((day) => _isSameDay(day, now));
      final vertical = hasToday
          ? ((now.hour + now.minute / 60) * _hourHeight - 120)
          : (8 * _hourHeight);
      _verticalController.jumpTo(
        vertical.clamp(0.0, _verticalController.position.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final timedEvents = <DateTime, List<Event>>{};
    for (final day in days) {
      final key = _dayKey(day);
      final timed = (widget.eventsByDay[key] ?? const <Event>[])
          .where((event) => !event.allDay && !event.isMultiDay)
          .toList();
      if (timed.isNotEmpty) timedEvents[key] = timed;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = max(0.0, constraints.maxWidth - _gutterWidth);
        final dayWidth = available / days.length;
        final headerDays = widget.headerDays ?? days;
        final headerWidth = available / headerDays.length;
        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _gutterWidth,
                  child: Column(
                    children: [
                      _buildHeaderGutter(context),
                      _buildAllDayGutter(context),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      _buildDayHeaders(context, headerDays, headerWidth),
                      _buildAllDayRow(context, headerDays, headerWidth),
                    ],
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('calendar-time-grid'),
                controller: _verticalController,
                padding: const EdgeInsets.only(bottom: 80),
                child: SizedBox(
                  height: _hourHeight * 24,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTimeGutter(context, days),
                      Expanded(
                        child: _buildGrid(context, days, timedEvents, dayWidth),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeaderGutter(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: _gutterWidth,
      height: _dayHeaderHeight,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
    );
  }

  Widget _buildAllDayGutter(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: _gutterWidth,
      height: _allDayRowHeight,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
    );
  }

  Widget _buildDayHeaders(
    BuildContext context,
    List<DateTime> days,
    double dayWidth,
  ) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final today = DateTime.now();
    return Container(
      width: dayWidth * days.length,
      height: _dayHeaderHeight,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          for (final day in days)
            SizedBox(
              key: ValueKey(
                'calendar-day-header-${_dayKey(day).toIso8601String().substring(0, 10)}',
              ),
              width: dayWidth,
              height: _dayHeaderHeight,
              child: _CalendarDayHeader(
                day: day,
                weekday: _capitalize(DateFormat.E(locale).format(day)),
                isToday: _isSameDay(day, today),
                isSelected: _isSameDay(day, widget.selectedDate),
                onTap: () => widget.onSelectDate(_dayKey(day)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAllDayRow(
    BuildContext context,
    List<DateTime> days,
    double dayWidth,
  ) {
    final colors = BrainColors.of(context);
    return Container(
      width: dayWidth * days.length,
      height: _allDayRowHeight,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          for (final day in days)
            SizedBox(
              width: dayWidth,
              height: _allDayRowHeight,
              child: _buildAllDayCell(context, day),
            ),
        ],
      ),
    );
  }

  /// All-day cell shows icon + count chips like the month grid; a tap opens
  /// the day's detail sheet, a long press still creates an all-day event.
  Widget _buildAllDayCell(BuildContext context, DateTime day) {
    final chips =
        widget.allDayChipsByDay[_dayKey(day)] ?? const <CalendarAllDayChip>[];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onOpenDay(_dayKey(day)),
        onLongPress: widget.onCreateAllDayEvent == null
            ? null
            : () => widget.onCreateAllDayEvent!(_dayKey(day)),
        child: Container(
          key: ValueKey(
            'calendar-allday-${_dayKey(day).toIso8601String().substring(0, 10)}',
          ),
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: BrainSpacing.xxs + 1,
            vertical: BrainSpacing.xs - 1,
          ),
          child: chips.isEmpty
              ? null
              : MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.0,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final chip in chips)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: _buildChip(context, chip),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildChip(BuildContext context, CalendarAllDayChip chip) {
    final foreground = BrainColors.of(context).readableText(chip.color);
    return CalendarCountChip(
      icon: chip.icon,
      count: chip.count,
      tint: chip.color.withValues(alpha: 0.24),
      foreground: foreground,
    );
  }

  Widget _buildTimeGutter(BuildContext context, List<DateTime> days) {
    final colors = BrainColors.of(context);
    final now = DateTime.now();
    final hasToday = days.any((day) => _isSameDay(day, now));
    final nowTop =
        (now.hour + now.minute / 60 + now.second / 3600) * _hourHeight;
    return SizedBox(
      width: _gutterWidth,
      height: _hourHeight * 24,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var hour = 0; hour < 24; hour++)
              Positioned(
                top: hour == 0 ? 2 : hour * _hourHeight - 7,
                right: BrainSpacing.xs,
                child: Text(
                  FormatPrefs.formatTime(DateTime(2000, 1, 1, hour)),
                  style: TextStyle(fontSize: 9.5, color: colors.textSecondary),
                ),
              ),
            if (hasToday)
              Positioned(
                top: nowTop - 9,
                right: -1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    FormatPrefs.formatTime(now),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: BrainColors.readableOn(colors.red),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    List<DateTime> days,
    Map<DateTime, List<Event>> timedEvents,
    double dayWidth,
  ) {
    final colors = BrainColors.of(context);
    final totalHeight = _hourHeight * 24;
    final now = DateTime.now();
    final todayIndex = days.indexWhere((day) => _isSameDay(day, now));
    final hasToday = todayIndex >= 0;
    final nowTop =
        (now.hour + now.minute / 60 + now.second / 3600) * _hourHeight;

    return SizedBox(
      width: dayWidth * days.length,
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              for (final day in days)
                _CalendarDayColumn(
                  width: dayWidth,
                  height: totalHeight,
                  isToday: _isSameDay(day, now),
                  isSelected: _isSameDay(day, widget.selectedDate),
                  isWeekend: day.weekday >= DateTime.saturday,
                  color: colors.accent,
                  borderColor: colors.border,
                ),
            ],
          ),
          for (var hour = 0; hour < 24; hour++) ...[
            Positioned(
              top: hour * _hourHeight,
              left: 0,
              right: 0,
              child: Container(
                height: 1,
                color: colors.border.withValues(alpha: 0.35),
              ),
            ),
          ],
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('calendar-time-grid-tap'),
              behavior: HitTestBehavior.translucent,
              onTapUp: (details) =>
                  _createEventAt(details.localPosition, days, dayWidth),
              onLongPressStart: (details) =>
                  _startDrag(details.localPosition, days, dayWidth),
              onLongPressMoveUpdate: (details) =>
                  _updateDrag(details.localPosition, days, dayWidth),
              onLongPressEnd: (_) => _finishDrag(days),
              onLongPressCancel: _cancelDrag,
            ),
          ),
          for (var index = 0; index < days.length; index++)
            ..._buildDayBlocks(
              context,
              days[index],
              timedEvents[_dayKey(days[index])] ?? const <Event>[],
              index,
              dayWidth,
            ),
          if (_dragDayIndex != null &&
              _dragStartMinutes != null &&
              _dragEndMinutes != null)
            _buildDragPreview(context, dayWidth),
          if (hasToday) ...[
            Positioned(
              top: nowTop - 0.75,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Container(height: 1.5, color: colors.red),
              ),
            ),
            Positioned(
              top: nowTop - 3,
              left: todayIndex * dayWidth + 4,
              child: IgnorePointer(
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  int _snapMinutes(double localY) {
    final raw = (localY / _hourHeight * 60).round();
    final snapped = (raw / 15).round() * 15;
    return snapped.clamp(0, 24 * 60);
  }

  void _startDrag(Offset local, List<DateTime> days, double dayWidth) {
    final dayIndex = (local.dx / dayWidth).floor();
    if (dayIndex < 0 || dayIndex >= days.length) return;
    final anchor = _snapMinutes(local.dy);
    final end = anchor >= 24 * 60 ? 24 * 60 : anchor + 60;
    final start = end - 60 > anchor ? anchor : end - 60;
    setState(() {
      _dragDayIndex = dayIndex;
      _dragAnchorMinutes = anchor;
      _dragStartMinutes = start.clamp(0, 24 * 60);
      _dragEndMinutes = end.clamp(15, 24 * 60);
    });
    HapticHelper.light();
  }

  void _updateDrag(Offset local, List<DateTime> days, double dayWidth) {
    final anchor = _dragAnchorMinutes;
    if (_dragDayIndex == null || anchor == null) return;
    final current = _snapMinutes(local.dy);
    int start;
    int end;
    if (current > anchor) {
      start = anchor;
      end = current;
    } else if (current < anchor) {
      start = current;
      end = anchor;
    } else {
      start = anchor;
      end = (anchor + 60).clamp(0, 24 * 60);
      if (end - start < 15) start = (end - 60).clamp(0, 24 * 60);
    }
    if (end - start < 15) {
      end = (start + 15).clamp(15, 24 * 60);
      start = (end - 15).clamp(0, 24 * 60);
    }
    if (_dragStartMinutes == start && _dragEndMinutes == end) return;
    setState(() {
      _dragStartMinutes = start;
      _dragEndMinutes = end;
    });
  }

  void _finishDrag(List<DateTime> days) {
    final dayIndex = _dragDayIndex;
    final start = _dragStartMinutes;
    final end = _dragEndMinutes;
    _cancelDrag();
    if (dayIndex == null ||
        start == null ||
        end == null ||
        dayIndex < 0 ||
        dayIndex >= days.length) {
      return;
    }
    final day = _dayKey(days[dayIndex]);
    final safeEnd = end > 23 * 60 + 59 ? 23 * 60 + 59 : end;
    final startDateTime = DateTime(
      day.year,
      day.month,
      day.day,
      start ~/ 60,
      start % 60,
    );
    final endDateTime = DateTime(
      day.year,
      day.month,
      day.day,
      safeEnd ~/ 60,
      safeEnd % 60,
    );
    HapticHelper.medium();
    final onRange = widget.onCreateEventRange;
    if (onRange != null) {
      onRange(startDateTime, endDateTime);
    } else {
      widget.onCreateEventAt(startDateTime);
    }
  }

  void _cancelDrag() {
    if (_dragDayIndex == null &&
        _dragStartMinutes == null &&
        _dragEndMinutes == null) {
      return;
    }
    setState(() {
      _dragDayIndex = null;
      _dragAnchorMinutes = null;
      _dragStartMinutes = null;
      _dragEndMinutes = null;
    });
  }

  Widget _buildDragPreview(BuildContext context, double dayWidth) {
    final colors = BrainColors.of(context);
    final start = _dragStartMinutes!;
    final end = _dragEndMinutes!;
    final displayEnd = end > 23 * 60 + 59 ? 23 * 60 + 59 : end;
    final startTime = FormatPrefs.formatTime(
      DateTime(2000, 1, 1, start ~/ 60, start % 60),
    );
    final endTime = FormatPrefs.formatTime(
      DateTime(2000, 1, 1, displayEnd ~/ 60, displayEnd % 60),
    );
    final height = max(26.0, (end - start) / 60 * _hourHeight);
    return Positioned(
      key: const ValueKey('calendar-drag-preview'),
      top: start / 60 * _hourHeight,
      left: _dragDayIndex! * dayWidth + 2,
      width: dayWidth - 4,
      height: height,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.accent, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: Text(
              '$startTime – $endTime',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: colors.accentText,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _createEventAt(Offset local, List<DateTime> days, double dayWidth) {
    final dayIndex = (local.dx / dayWidth).floor();
    if (dayIndex < 0 || dayIndex >= days.length) return;
    final rawMinutes = (local.dy / _hourHeight * 60).round();
    final snapped = (rawMinutes / 15).round() * 15;
    final minutes = snapped.clamp(0, 23 * 60 + 45);
    final day = _dayKey(days[dayIndex]);
    widget.onCreateEventAt(
      DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60),
    );
  }

  List<Widget> _buildDayBlocks(
    BuildContext context,
    DateTime day,
    List<Event> events,
    int dayIndex,
    double dayWidth,
  ) {
    if (events.isEmpty) return const [];
    // On narrow phone columns, overlapping events cascade vertically inside
    // the full column instead of being squeezed into unreadable slivers.
    final stacked = dayWidth < 110;
    final widgets = <Widget>[];
    for (final block in _layoutDay(events)) {
      final laneCount = stacked ? 1 : block.laneCount;
      final blockWidth = (dayWidth - 4) / laneCount;
      final height = max(
        26.0,
        (block.endMinutes - block.startMinutes) / 60 * _hourHeight,
      );
      widgets.add(
        Positioned(
          top:
              block.startMinutes / 60 * _hourHeight +
              (stacked ? block.lane * BrainSpacing.xl + BrainSpacing.xs : 0),
          left:
              dayIndex * dayWidth + (stacked ? 0 : block.lane * blockWidth) + 2,
          width: blockWidth - 2,
          height: height,
          child: _EventBlock(
            key: ValueKey(
              'calendar-event-${block.event.id}-${day.toIso8601String().substring(0, 10)}',
            ),
            event: block.event,
            color: BrainColors.of(context).textSecondary,
            compact: height < 42,
            narrow: blockWidth < 88,
            onTap: () => widget.onOpenEvent(block.event),
          ),
        ),
      );
    }
    return widgets;
  }

  /// Lays out overlapping timed events in lanes. Events that do not overlap
  /// keep the full column width; each overlap cluster shares the width.
  List<_LaidOutEvent> _layoutDay(List<Event> events) {
    final sorted = [...events]
      ..sort((a, b) {
        final startCompare = _startMinutes(a).compareTo(_startMinutes(b));
        if (startCompare != 0) return startCompare;
        return compareEventsOnDay(a, b);
      });
    final result = <_LaidOutEvent>[];
    var cluster = <Event>[];
    int? clusterEnd;

    void flushCluster() {
      if (cluster.isEmpty) return;
      final laneEnds = <int>[];
      final assigned = <({Event event, int lane})>[];
      for (final event in cluster) {
        final start = _startMinutes(event);
        final end = _endMinutes(event);
        var lane = laneEnds.indexWhere((laneEnd) => laneEnd <= start);
        if (lane == -1) {
          lane = laneEnds.length;
          laneEnds.add(end);
        } else {
          laneEnds[lane] = end;
        }
        assigned.add((event: event, lane: lane));
      }
      final laneCount = max(laneEnds.length, 1);
      for (final item in assigned) {
        result.add(
          _LaidOutEvent(
            event: item.event,
            startMinutes: _startMinutes(item.event),
            endMinutes: _endMinutes(item.event),
            lane: item.lane,
            laneCount: laneCount,
          ),
        );
      }
      cluster = [];
      clusterEnd = null;
    }

    for (final event in sorted) {
      final start = _startMinutes(event);
      if (clusterEnd != null && start >= clusterEnd!) {
        flushCluster();
      }
      cluster.add(event);
      final end = _endMinutes(event);
      if (clusterEnd == null || end > clusterEnd!) clusterEnd = end;
    }
    flushCluster();
    return result;
  }

  int _startMinutes(Event event) {
    final minutes = event.startDate.hour * 60 + event.startDate.minute;
    return minutes.clamp(0, 23 * 60 + 59);
  }

  int _endMinutes(Event event) {
    final start = _startMinutes(event);
    var duration = 60;
    final end = event.endDate;
    if (end != null && end.isAfter(event.startDate)) {
      final diff = end.difference(event.startDate).inMinutes;
      if (diff > 0) duration = diff;
    }
    final endMinutes = start + max(duration, 15);
    return endMinutes.clamp(start + 15, 24 * 60).toInt();
  }

  static DateTime _dayKey(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _capitalize(String value) =>
      value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);
}

class _LaidOutEvent {
  const _LaidOutEvent({
    required this.event,
    required this.startMinutes,
    required this.endMinutes,
    required this.lane,
    required this.laneCount,
  });

  final Event event;
  final int startMinutes;
  final int endMinutes;
  final int lane;
  final int laneCount;
}

class _CalendarDayHeader extends StatelessWidget {
  const _CalendarDayHeader({
    required this.day,
    required this.weekday,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final String weekday;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Semantics(
      button: true,
      selected: isSelected,
      label: [weekday, '${day.day}'].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Container(
            margin: const EdgeInsets.symmetric(
              horizontal: BrainSpacing.xxs + 1,
              vertical: BrainSpacing.xs,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? colors.accent
                  : isToday
                  ? colors.accent.withValues(alpha: 0.08)
                  : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekday,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? colors.onAccent
                          : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? colors.onAccent : colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayColumn extends StatelessWidget {
  const _CalendarDayColumn({
    required this.width,
    required this.height,
    required this.isToday,
    required this.isSelected,
    required this.isWeekend,
    required this.color,
    required this.borderColor,
  });

  final double width;
  final double height;
  final bool isToday;
  final bool isSelected;
  final bool isWeekend;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.09)
            : isToday
            ? color.withValues(alpha: 0.05)
            : isWeekend
            ? borderColor.withValues(alpha: 0.05)
            : null,
        border: Border(
          left: BorderSide(color: borderColor.withValues(alpha: 0.35)),
        ),
      ),
    );
  }
}

class _EventBlock extends StatelessWidget {
  const _EventBlock({
    super.key,
    required this.event,
    required this.color,
    required this.compact,
    required this.narrow,
    required this.onTap,
  });

  final Event event;
  final Color color;
  final bool compact;
  final bool narrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final foreground = colors.readableText(color);
    final start = FormatPrefs.formatTime(event.startDate);
    final end = event.endDate;
    final timeText = end != null && end.isAfter(event.startDate)
        ? '$start – ${FormatPrefs.formatTime(end)}'
        : start;
    return Semantics(
      button: true,
      label: [
        event.title,
        timeText,
        if (event.location.isNotEmpty) event.location,
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.28),
          colors.cardElevated,
        ),
        borderRadius: BorderRadius.circular(BrainRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(BrainRadius.sm),
          child: Container(
            padding: EdgeInsets.all(narrow ? BrainSpacing.xs : BrainSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BrainRadius.sm),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: narrow ? 11 : 13,
                    color: foreground,
                  ),
                  const SizedBox(height: 2),
                  Flexible(
                    child: Text(
                      event.title,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: narrow ? 10 : 11.5,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 1),
                    Text(
                      timeText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: narrow ? 9 : 10,
                        height: 1.1,
                        color: foreground.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
