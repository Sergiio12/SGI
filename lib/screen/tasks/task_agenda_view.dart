// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../utils/calendar_day.dart';
import '../../utils/device_timezone.dart';
import '../../utils/format_prefs.dart';

enum _AgendaSpan { day, week, month }

/// Week agenda drawn as a calendar grid.
///
/// Date-only tasks sit in the all-day row; every other task is placed in the
/// grid at its due time and tinted by priority.
///
/// A tap opens the task detail; a long press toggles the batch selection, the
/// same toolbar the list view drives.
class TaskAgendaView extends StatefulWidget {
  final DateTime selectedDate;
  final List<Task> tasks;
  final int weekStart;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<Task> onOpenTask;
  final ValueChanged<DateTime> onCreateTaskAt;

  /// Tasks picked by the batch selection, shared with the list view.
  final Set<String> selectedTaskIds;

  /// Long press outside selection mode: enters selection and marks the task.
  final ValueChanged<Task> onSelectTask;

  /// Non-null while selection mode is on: taps and long presses toggle the
  /// task instead of opening it.
  final ValueChanged<Task>? onToggleSelect;

  const TaskAgendaView({
    super.key,
    required this.selectedDate,
    required this.tasks,
    required this.weekStart,
    required this.onDateChanged,
    required this.onOpenTask,
    required this.onCreateTaskAt,
    required this.onSelectTask,
    this.selectedTaskIds = const {},
    this.onToggleSelect,
  });

  @override
  State<TaskAgendaView> createState() => _TaskAgendaViewState();
}

class _TaskAgendaViewState extends State<TaskAgendaView> {
  static const double _hourHeight = 56;
  static const double _gutterWidth = 52;
  static const double _minDayWidth = 104;

  final _scrollController = ScrollController();
  final _headerScrollController = ScrollController();
  final _bodyScrollController = ScrollController();
  _AgendaSpan _span = _AgendaSpan.week;
  static const double _allDayRowHeight = 44;
  Timer? _nowTimer;
  double _dayWidth = _minDayWidth;
  bool _syncingHorizontal = false;

  DateTime get _rangeStart {
    if (_span == _AgendaSpan.day) {
      return DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
      );
    }
    if (_span == _AgendaSpan.month) {
      return DateTime(widget.selectedDate.year, widget.selectedDate.month, 1);
    }
    return startOfWeek(widget.selectedDate, weekStart: widget.weekStart);
  }

  List<DateTime> get _days => List.generate(
    _span == _AgendaSpan.week ? 7 : 1,
    (index) => addCalendarDays(_rangeStart, index),
  );

  @override
  void initState() {
    super.initState();
    _headerScrollController.addListener(_syncFromHeader);
    _bodyScrollController.addListener(_syncFromBody);
    _scheduleScrollToNow();
    // Keeps the current-time marker on its exact minute while the view is
    // open, instead of freezing it at the time the screen was built.
    _nowTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (_days.any((day) => _isSameDay(day, now))) setState(() {});
    });
  }

  @override
  void didUpdateWidget(TaskAgendaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      _scheduleScrollToNow();
    }
  }

  @override
  void dispose() {
    _nowTimer?.cancel();
    _headerScrollController.dispose();
    _bodyScrollController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncFromHeader() =>
      _syncHorizontal(_headerScrollController, _bodyScrollController);

  void _syncFromBody() =>
      _syncHorizontal(_bodyScrollController, _headerScrollController);

  void _syncHorizontal(ScrollController source, ScrollController target) {
    if (_syncingHorizontal || !source.hasClients || !target.hasClients) return;
    _syncingHorizontal = true;
    final offset = source.offset.clamp(
      target.position.minScrollExtent,
      target.position.maxScrollExtent,
    );
    if ((target.offset - offset).abs() > 0.5) target.jumpTo(offset);
    _syncingHorizontal = false;
  }

  void _scheduleScrollToNow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final now = DateTime.now();
      final todayIndex = _days.indexWhere((day) => _isSameDay(day, now));
      if (todayIndex < 0) return;
      final vertical = ((now.hour + now.minute / 60) * _hourHeight - 120).clamp(
        0.0,
        _hourHeight * 24,
      );
      _scrollController.jumpTo(vertical);
      if (_bodyScrollController.hasClients) {
        final target = (todayIndex * _dayWidth - _dayWidth * 0.35).clamp(
          0.0,
          _bodyScrollController.position.maxScrollExtent,
        );
        _bodyScrollController.jumpTo(target);
      }
    });
  }

  void _move(int direction) {
    if (_span == _AgendaSpan.month) {
      final d = widget.selectedDate;
      widget.onDateChanged(DateTime(d.year, d.month + direction, 1));
      return;
    }
    final step = _span == _AgendaSpan.week ? 7 : 1;
    widget.onDateChanged(
      addCalendarDays(widget.selectedDate, direction * step),
    );
  }

  void _goToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_days.any((day) => _isSameDay(day, today))) {
      _scheduleScrollToNow();
    }
    if (!_isSameDay(today, widget.selectedDate)) {
      widget.onDateChanged(today);
    }
  }

  bool _isSelected(Task task) => widget.selectedTaskIds.contains(task.id);

  bool get _inSelectionMode => widget.onToggleSelect != null;

  void _toggle(Task task) => widget.onToggleSelect?.call(task);

  void _select(Task task) => widget.onSelectTask(task);

  void _open(Task task) => widget.onOpenTask(task);

  /// Height of the scrollable grid: 24 hours plus whatever a late task needs
  /// to show its full block without overflowing past the 24:00 edge.
  double _gridHeight(Map<DateTime, List<Task>> timedByDay) => timedByDay.values
      .expand((tasks) => tasks)
      .fold<double>(
        _hourHeight * 24,
        (height, task) => max(height, _topFor(task) + _heightFor(task) + 8),
      );

  @override
  Widget build(BuildContext context) {
    if (_span == _AgendaSpan.month) {
      return Column(
        children: [
          _buildToolbar(context),
          Expanded(child: _buildMonthView(context)),
        ],
      );
    }
    final days = _days;
    final start = days.first;
    final end = addCalendarDays(days.last, 1);
    final tasksByDay = <DateTime, List<Task>>{};
    for (final task in widget.tasks) {
      final due = task.dueDate;
      if (due == null) continue;
      final day = DateTime(due.year, due.month, due.day);
      if (day.isBefore(start) || !day.isBefore(end)) continue;
      tasksByDay.putIfAbsent(day, () => []).add(task);
    }
    for (final list in tasksByDay.values) {
      list.sort(_sortTasks);
    }
    // Date-only tasks live in their own row: placing them at 00:00 hid them
    // above the viewport whenever the agenda scrolled to the current hour.
    final allDayByDay = <DateTime, List<Task>>{};
    final timedByDay = <DateTime, List<Task>>{};
    for (final entry in tasksByDay.entries) {
      for (final task in entry.value) {
        final target = task.isDateOnlyDue ? allDayByDay : timedByDay;
        target.putIfAbsent(entry.key, () => []).add(task);
      }
    }
    final hasAllDay = allDayByDay.isNotEmpty;

    return Column(
      children: [
        _buildToolbar(context),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dayWidth = max(
                _minDayWidth,
                (constraints.maxWidth - _gutterWidth) / days.length,
              );
              _dayWidth = dayWidth;
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        children: [
                          _buildHeaderGutter(context),
                          if (hasAllDay) _buildAllDayGutter(context),
                        ],
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          controller: _headerScrollController,
                          child: Column(
                            children: [
                              _buildDayHeader(context, days, dayWidth),
                              if (hasAllDay)
                                _buildAllDayRow(
                                  context,
                                  days,
                                  allDayByDay,
                                  dayWidth,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const ValueKey('tasks-agenda'),
                      controller: _scrollController,
                      padding: const EdgeInsets.only(bottom: 140),
                      child: SizedBox(
                        height: _gridHeight(timedByDay),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildTimeGutter(context),
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                controller: _bodyScrollController,
                                child: _buildGrid(
                                  context,
                                  days,
                                  timedByDay,
                                  dayWidth,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final isDay = _span == _AgendaSpan.day;
    final isMonth = _span == _AgendaSpan.month;
    final label = isDay
        ? DateFormat.yMMMMd(locale).format(_rangeStart)
        : DateFormat.yMMMM(locale).format(_rangeStart);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _move(-1),
            tooltip: isMonth
                ? l10n.previousMonth
                : (isDay ? l10n.previousDay : l10n.previousWeek),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            iconSize: 20,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Flexible(
            child: Text(
              _capitalize(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(width: 6),
          PopupMenuButton<_AgendaSpan>(
            initialValue: _span,
            tooltip: l10n.agendaView,
            onSelected: (span) {
              setState(() => _span = span);
              _scheduleScrollToNow();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _AgendaSpan.week,
                child: Text(l10n.agendaWeek),
              ),
              PopupMenuItem(
                value: _AgendaSpan.day,
                child: Text(l10n.agendaDay),
              ),
              PopupMenuItem(
                value: _AgendaSpan.month,
                child: Text(l10n.agendaMonth),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _spanLabel(l10n),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 15,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 2),
          TextButton(
            onPressed: _goToToday,
            style: TextButton.styleFrom(
              foregroundColor: colors.accentText,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              l10n.today,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: () => _move(1),
            tooltip: isMonth
                ? l10n.nextMonth
                : (isDay ? l10n.nextDay : l10n.nextWeek),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            iconSize: 20,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderGutter(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: _gutterWidth,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Text(
        localTimezoneLabel(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 9, color: colors.textTertiary),
      ),
    );
  }

  Widget _buildDayHeader(
    BuildContext context,
    List<DateTime> days,
    double dayWidth,
  ) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    return Container(
      width: dayWidth * days.length,
      height: 46,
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
              height: 46,
              child: _DayHeaderCell(
                day: day,
                isToday: _isSameDay(day, DateTime.now()),
                isSelected: _isSameDay(day, widget.selectedDate),
                weekday: _capitalize(DateFormat.E(locale).format(day)),
                onTap: () => widget.onDateChanged(day),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAllDayGutter(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: _gutterWidth,
      height: _allDayRowHeight,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Text(
        l10n.allDay,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 9, color: colors.textTertiary),
      ),
    );
  }

  Widget _buildAllDayRow(
    BuildContext context,
    List<DateTime> days,
    Map<DateTime, List<Task>> tasksByDay,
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
              child: GestureDetector(
                onTapUp: (details) async {
                  final action = await _showCellMenu(
                    context,
                    details.globalPosition,
                  );
                  if (action == 'create' && mounted) {
                    widget.onCreateTaskAt(
                      DateTime(day.year, day.month, day.day),
                    );
                  }
                },
                child: Container(
                  key: ValueKey(
                    // ISO date keeps one interpolation and is unique per day.
                    'agenda-all-day-${day.toIso8601String().substring(0, 10)}',
                  ),
                  margin: const EdgeInsets.all(1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colors.card.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: colors.border.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final task
                          in (tasksByDay[day] ?? const <Task>[]).take(2))
                        _buildAllDayTaskLine(context, task, colors),
                      if ((tasksByDay[day]?.length ?? 0) > 2)
                        Text(
                          '+${tasksByDay[day]!.length - 2}',
                          style: TextStyle(
                            fontSize: 8,
                            color: colors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAllDayTaskLine(
    BuildContext context,
    Task task,
    BrainColors colors,
  ) {
    final selected = _isSelected(task);
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 0.5),
      child: Row(
        children: [
          if (selected)
            Icon(Icons.check_circle_rounded, size: 10, color: colors.accent)
          else
            Container(width: 3, height: 9, color: _cardColor(context, task)),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              task.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9,
                height: 1.1,
                fontWeight: selected ? FontWeight.w700 : null,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    return InkWell(
      onTap: _inSelectionMode ? () => _toggle(task) : () => _open(task),
      onLongPress: _inSelectionMode ? () => _toggle(task) : () => _select(task),
      child: line,
    );
  }

  Widget _buildTimeGutter(BuildContext context) {
    final colors = BrainColors.of(context);
    final now = DateTime.now();
    final hasToday = _days.any((day) => _isSameDay(day, now));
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
                right: 6,
                child: Text(
                  FormatPrefs.formatTime(DateTime(2000, 1, 1, hour)),
                  style: TextStyle(fontSize: 9, color: colors.textTertiary),
                ),
              ),
            if (hasToday)
              Positioned(
                top: nowTop - 7,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colors.red,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    FormatPrefs.formatTime(now),
                    style: TextStyle(
                      fontSize: 8,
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
    Map<DateTime, List<Task>> tasksByDay,
    double dayWidth,
  ) {
    final colors = BrainColors.of(context);
    final gridHeight = _gridHeight(tasksByDay);
    final now = DateTime.now();
    final todayIndex = days.indexWhere((day) => _isSameDay(day, now));
    final hasToday = todayIndex >= 0;
    final nowTop =
        (now.hour + now.minute / 60 + now.second / 3600) * _hourHeight;

    return SizedBox(
      width: dayWidth * days.length,
      height: gridHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              for (final day in days)
                _DayColumn(
                  width: dayWidth,
                  height: gridHeight,
                  isToday: _isSameDay(day, now),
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
            Positioned(
              top: hour * _hourHeight + _hourHeight / 2,
              left: 0,
              right: 0,
              child: Container(
                height: 1,
                color: colors.border.withValues(alpha: 0.12),
              ),
            ),
          ],
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            right: 0,
            child: GestureDetector(
              key: const ValueKey('agenda-grid-tap'),
              behavior: HitTestBehavior.translucent,
              onTapUp: (details) async {
                final action = await _showCellMenu(
                  context,
                  details.globalPosition,
                );
                if (action == 'create' && mounted) {
                  _createTaskAt(details.localPosition, days, dayWidth);
                }
              },
            ),
          ),
          for (var index = 0; index < days.length; index++)
            ..._buildDayBlocks(
              context,
              tasksByDay[days[index]] ?? const [],
              index,
              dayWidth,
            ),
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
              left: todayIndex * dayWidth + dayWidth / 2 - 3,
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

  String _spanLabel(AppLocalizations l10n) => switch (_span) {
    _AgendaSpan.week => l10n.agendaWeek,
    _AgendaSpan.day => l10n.agendaDay,
    _AgendaSpan.month => l10n.agendaMonth,
  };

  Future<String?> _showCellMenu(
    BuildContext context,
    Offset globalPosition, {
    bool includeOpenDay = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final rect = RelativeRect.fromLTRB(
      globalPosition.dx.clamp(0.0, size.width - 180),
      globalPosition.dy.clamp(0.0, size.height - (includeOpenDay ? 100 : 56)),
      globalPosition.dx,
      globalPosition.dy,
    );
    return showMenu<String>(
      context: context,
      position: rect,
      items: [
        PopupMenuItem(value: 'create', child: Text(l10n.createTask)),
        if (includeOpenDay)
          PopupMenuItem(value: 'day', child: Text(l10n.agendaOpenDay)),
      ],
    );
  }

  void _createTaskAt(Offset local, List<DateTime> days, double dayWidth) {
    final dayIndex = (local.dx / dayWidth).floor();
    if (dayIndex < 0 || dayIndex >= days.length) return;
    final rawMinutes = (local.dy / _hourHeight * 60).round();
    final snapped = (rawMinutes / 15).round() * 15;
    final minutes = snapped.clamp(0, 23 * 60 + 45);
    final day = days[dayIndex];
    widget.onCreateTaskAt(
      DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60),
    );
  }

  List<Widget> _buildDayBlocks(
    BuildContext context,
    List<Task> tasks,
    int dayIndex,
    double dayWidth,
  ) {
    if (tasks.isEmpty) return const [];
    final widgets = <Widget>[];
    for (final block in _layoutDay(tasks)) {
      final blockWidth = (dayWidth - 6) / block.laneCount;
      widgets.add(
        Positioned(
          top: _topFor(block.task),
          left: dayIndex * dayWidth + block.lane * blockWidth + 2,
          width: blockWidth - 2,
          child: _TimedTaskBlock(
            key: ValueKey('agenda-task-${block.task.id}'),
            task: block.task,
            width: blockWidth - 2,
            color: _cardColor(context, block.task),
            height: _heightFor(block.task),
            durationHours: _durationOf(block.task),
            selected: _isSelected(block.task),
            inSelectionMode: _inSelectionMode,
            onOpen: () => _open(block.task),
            onSelect: () => _toggle(block.task),
            onPick: () => _select(block.task),
          ),
        ),
      );
    }
    return widgets;
  }

  /// Lays out overlapping tasks in lanes. Each overlap cluster is measured on
  /// its own, so a task that shares no hour keeps the full column width.
  List<({Task task, int lane, int laneCount})> _layoutDay(List<Task> tasks) {
    final sorted = [...tasks]..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final result = <({Task task, int lane, int laneCount})>[];
    var cluster = <Task>[];
    DateTime? clusterEnd;

    void flushCluster() {
      if (cluster.isEmpty) return;
      final laneEnds = <DateTime>[];
      final assigned = <({Task task, int lane})>[];
      for (final task in cluster) {
        final start = task.dueDate!;
        final end = start.add(
          Duration(minutes: (_durationOf(task) * 60).round()),
        );
        var lane = laneEnds.indexWhere((laneEnd) => !laneEnd.isAfter(start));
        if (lane == -1) {
          lane = laneEnds.length;
          laneEnds.add(end);
        } else {
          laneEnds[lane] = end;
        }
        assigned.add((task: task, lane: lane));
      }
      final laneCount = max(laneEnds.length, 1);
      for (final item in assigned) {
        result.add((task: item.task, lane: item.lane, laneCount: laneCount));
      }
      cluster = [];
      clusterEnd = null;
    }

    for (final task in sorted) {
      final start = task.dueDate!;
      if (clusterEnd != null && start.isAfter(clusterEnd!)) {
        flushCluster();
      }
      cluster.add(task);
      final end = start.add(
        Duration(minutes: (_durationOf(task) * 60).round()),
      );
      if (clusterEnd == null || end.isAfter(clusterEnd!)) clusterEnd = end;
    }
    flushCluster();
    return result;
  }

  double _topFor(Task task) {
    final due = task.dueDate!;
    return (due.hour + due.minute / 60) * _hourHeight;
  }

  double _heightFor(Task task) => max(26, _durationOf(task) * _hourHeight);

  double _durationOf(Task task) {
    final hours = task.estimatedHours;
    if (!hours.isFinite || hours <= 0) return 1;
    return hours.clamp(0.5, 4);
  }

  Color _cardColor(BuildContext context, Task task) {
    if (task.colorValue != null) {
      return Color(task.colorValue!);
    }
    return _priorityColor(context, task.priority);
  }

  Widget _buildMonthView(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final first = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      1,
    );
    final lastDay = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month + 1,
      0,
    ).day;
    final tasksByDay = <int, List<Task>>{};
    for (final task in widget.tasks) {
      final due = task.dueDate;
      if (due == null) continue;
      if (due.year != first.year || due.month != first.month) continue;
      tasksByDay.putIfAbsent(due.day, () => []).add(task);
    }
    for (final list in tasksByDay.values) {
      list.sort(_sortTasks);
    }

    // Leading empty cells before the first day of the month.
    final firstWeekday = first.weekday;
    final weekStart = widget.weekStart;
    final leading = (firstWeekday - weekStart + 7) % 7;

    final totalCells = leading + lastDay;
    final rows = (totalCells / 7).ceil();

    // Weekday header labels.
    final weekdayLabels = List.generate(7, (i) {
      final wd = ((weekStart - 1 + i) % 7) + 1;
      final base = DateTime(2024, 1, 1); // Monday
      final d = base.add(Duration(days: wd - 1));
      return DateFormat.E(l10n.localeName).format(d);
    });

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              for (final label in weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 80),
            itemCount: rows,
            itemBuilder: (context, rowIndex) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(7, (colIndex) {
                  final cellIndex = rowIndex * 7 + colIndex - leading;
                  final day = cellIndex + 1;
                  if (day < 1 || day > lastDay) {
                    return const Expanded(child: SizedBox(height: 96));
                  }
                  final tasks = tasksByDay[day] ?? const <Task>[];
                  final isToday = _isSameDay(
                    DateTime(first.year, first.month, day),
                    DateTime.now(),
                  );
                  return Expanded(
                    child: GestureDetector(
                      onTapUp: (details) async {
                        final action = await _showCellMenu(
                          context,
                          details.globalPosition,
                          includeOpenDay: true,
                        );
                        if (!mounted || action == null) return;
                        final cellDate = DateTime(first.year, first.month, day);
                        if (action == 'create') {
                          // Month cells have no hour: end of day by default.
                          widget.onCreateTaskAt(
                            DateTime(
                              cellDate.year,
                              cellDate.month,
                              cellDate.day,
                              23,
                              59,
                            ),
                          );
                        } else if (action == 'day') {
                          widget.onDateChanged(cellDate);
                          setState(() => _span = _AgendaSpan.day);
                        }
                      },
                      child: Container(
                        height: 96,
                        margin: const EdgeInsets.all(1),
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isToday
                              ? colors.accent.withValues(alpha: 0.08)
                              : colors.card,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: colors.border.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isToday
                                    ? colors.accent
                                    : colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            ...tasks.take(3).map((task) {
                              final c = _cardColor(context, task);
                              final selected = _isSelected(task);
                              final chip = Container(
                                margin: const EdgeInsets.only(bottom: 1),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: c.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(3),
                                  border: selected
                                      ? Border.all(
                                          color: BrainColors.readableOn(c),
                                          width: 1.4,
                                        )
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    if (selected) ...[
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 9,
                                        color: BrainColors.readableOn(c),
                                      ),
                                      const SizedBox(width: 2),
                                    ],
                                    Expanded(
                                      child: Text(
                                        task.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: BrainColors.readableOn(c),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              return GestureDetector(
                                onTap: _inSelectionMode
                                    ? () => _toggle(task)
                                    : () => _open(task),
                                onLongPress: _inSelectionMode
                                    ? () => _toggle(task)
                                    : () => _select(task),
                                child: chip,
                              );
                            }),
                            if (tasks.length > 3)
                              Text(
                                '+${tasks.length - 3}',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: colors.textTertiary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _priorityColor(BuildContext context, TaskPriority priority) {
    final colors = BrainColors.of(context);
    return switch (priority) {
      TaskPriority.low => colors.priorityLow,
      TaskPriority.medium => colors.priorityMedium,
      TaskPriority.high => colors.priorityHigh,
      TaskPriority.urgent => colors.purple,
    };
  }

  static String _capitalize(String value) =>
      value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

  static int _sortTasks(Task a, Task b) {
    final active = (a.isActive ? 0 : 1).compareTo(b.isActive ? 0 : 1);
    if (active != 0) return active;
    final priority = b.priority.index.compareTo(a.priority.index);
    if (priority != 0) return priority;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayHeaderCell extends StatelessWidget {
  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final String weekday;
  final VoidCallback onTap;

  const _DayHeaderCell({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.weekday,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            weekday,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: isToday ? colors.accentText : colors.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isToday ? colors.accent : Colors.transparent,
              shape: BoxShape.circle,
              border: isSelected && !isToday
                  ? Border.all(color: colors.accent.withValues(alpha: 0.5))
                  : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isToday ? colors.onAccent : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  final double width;
  final double height;
  final bool isToday;
  final bool isWeekend;
  final Color color;
  final Color borderColor;

  const _DayColumn({
    required this.width,
    required this.height,
    required this.isToday,
    required this.isWeekend,
    required this.color,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isToday
            ? color.withValues(alpha: 0.045)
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

class _TimedTaskBlock extends StatelessWidget {
  final Task task;
  final double width;
  final Color color;
  final double height;
  final double durationHours;
  final bool selected;
  final bool inSelectionMode;
  final VoidCallback onOpen;
  final VoidCallback onSelect;
  final VoidCallback onPick;

  const _TimedTaskBlock({
    super.key,
    required this.task,
    required this.width,
    required this.color,
    required this.height,
    required this.durationHours,
    required this.selected,
    required this.inSelectionMode,
    required this.onOpen,
    required this.onSelect,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final done = task.status == TaskStatus.completed;
    final cancelled = task.status == TaskStatus.cancelled;
    final dimmed = done || cancelled;
    final due = task.dueDate;
    final showTime =
        due != null && !task.isDateOnlyDue && height >= 38 && width >= 60;
    final horizontalPadding = width < 60 ? 2.0 : 5.0;
    final showDescription =
        height >= 62 && width >= 80 && task.description.trim().isNotEmpty;

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: dimmed ? 0.07 : 0.20),
                      color.withValues(alpha: dimmed ? 0.035 : 0.09),
                    ],
                  ),
                  border: Border.all(
                    color: selected
                        ? BrainColors.readableOn(color).withValues(alpha: 0.9)
                        : color.withValues(alpha: dimmed ? 0.18 : 0.38),
                    width: selected ? 1.6 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.10),
                      blurRadius: 7,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: InkWell(
                  onTap: inSelectionMode ? onSelect : onOpen,
                  onLongPress: inSelectionMode ? onSelect : onPick,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 3, color: color),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            3,
                            horizontalPadding,
                            3,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                task.title,
                                maxLines: height >= 52 ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                  color: dimmed
                                      ? colors.textTertiary
                                      : colors.textPrimary,
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              if (showTime)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    _timeRange(due),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 8,
                                      height: 1.1,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                              if (showDescription) ...[
                                const SizedBox(height: 3),
                                Text(
                                  task.description.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    height: 1.1,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (selected)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: BrainColors.readableOn(color),
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: Icon(Icons.check_rounded, size: 12, color: color),
              ),
            ),
        ],
      ),
    );
  }

  String _timeRange(DateTime due) {
    final end = due.add(Duration(minutes: (durationHours * 60).round()));
    return '${FormatPrefs.formatTime(due)} – ${FormatPrefs.formatTime(end)}';
  }
}
