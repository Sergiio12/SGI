// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../models/task.dart';
import '../../models/event_type_config.dart';
import '../../models/project.dart';
import '../../providers/events_provider.dart';
import '../../providers/event_type_configs_provider.dart';
import '../../providers/holiday_provider.dart';
import '../../services/holiday_service.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/event_type_labels.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/search_field.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/quick_capture_sheet.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/task_card.dart';
import '../../widgets/skeleton_card.dart';
import 'calendar_quick_create_sheet.dart';
import 'calendar_time_grid.dart';
import '../../utils/app_pickers.dart';

enum _CalendarViewMode { month, week, day, agenda }

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _capitalize(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// Day and month chips follow the language selected in Settings.
  DateFormat _dayMonth() =>
      DateFormat('d MMM', AppLocalizations.of(context).localeName);

  late DateTime _currentMonth;
  Timer? _searchDebounce;
  String? _holidayCountry;
  String? _holidayRegion;
  int? _holidayYear;
  DateTime? _selectedDay;
  final _scrollController = ScrollController();

  final _searchController = TextEditingController();
  String _searchQuery = '';
  Set<EventType> _typeFilters = {};
  DateTime? _startDateFilter;
  DateTime? _endDateFilter;
  bool _favoritesOnly = false;
  int _todayTick = 0;
  bool _daySheetOpen = false;
  bool _daySheetFullScreen = false;
  final Set<String> _expandedSheetSections = {};
  _CalendarViewMode _viewMode = _CalendarViewMode.month;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  bool _matchesSearch(String text) {
    final q = _searchQuery.trim().toLowerCase();
    return q.isEmpty || text.toLowerCase().contains(q);
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _typeFilters.isNotEmpty ||
      _startDateFilter != null ||
      _endDateFilter != null ||
      _favoritesOnly;

  int get _activeFilterCount {
    int c = 0;
    if (_typeFilters.isNotEmpty) c++;
    if (_startDateFilter != null || _endDateFilter != null) c++;
    if (_favoritesOnly) c++;
    return c;
  }

  void _onSearchChanged(String value) {
    // The month grid recomputes occurrences for every event; wait for a pause.
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value;
      });
    });
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _typeFilters = {};
      _startDateFilter = null;
      _endDateFilter = null;
      _favoritesOnly = false;
    });
  }

  String _eventKey(String id) => 'event:$id';
  String _taskKey(String id) => 'task:$id';
  String _projectKey(String id) => 'project:$id';

  (String kind, String id)? _parseSelectionKey(String key) {
    for (final prefix in const <String>['event:', 'task:', 'project:']) {
      if (key.startsWith(prefix)) {
        return (
          prefix.substring(0, prefix.length - 1),
          key.substring(prefix.length),
        );
      }
    }
    return null;
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _enterSelection(String key) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(key);
    });
  }

  void _toggleSelection(String key) {
    setState(() {
      if (_selectedIds.contains(key)) {
        _selectedIds.remove(key);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(key);
      }
    });
  }

  void _toggleSelectAll(List<String> keys) {
    setState(() {
      final all = keys.isNotEmpty && keys.every(_selectedIds.contains);
      if (all) {
        _selectedIds.removeAll(keys);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(keys);
      }
    });
  }

  bool _deletingSelected = false;

  String _deletedMessage(
    AppLocalizations l10n,
    bool hasEvents,
    bool hasTasks,
    bool hasProjects,
    int count,
  ) {
    final kinds = [
      hasEvents,
      hasTasks,
      hasProjects,
    ].where((present) => present).length;
    if (kinds != 1) {
      return l10n.localeName.startsWith('es')
          ? '$count elemento(s) eliminado(s)'
          : '$count item(s) deleted';
    }
    if (hasEvents) return l10n.eventDeleted;
    if (hasTasks) return l10n.taskDeleted;
    return l10n.projectDeleted;
  }

  Future<void> _deleteSelectedItems() async {
    if (_deletingSelected) return;
    final l10n = AppLocalizations.of(context);
    final eventsProv = context.read<EventsProvider>();
    final tasksProv = context.read<TasksProvider>();
    final projectsProv = context.read<ProjectsProvider>();
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed || !mounted) return;

    final eventIds = <String>[];
    final taskIds = <String>[];
    final projectIds = <String>[];
    for (final key in _selectedIds) {
      final parsed = _parseSelectionKey(key);
      if (parsed == null) continue;
      switch (parsed.$1) {
        case 'event':
          eventIds.add(parsed.$2);
        case 'task':
          taskIds.add(parsed.$2);
        case 'project':
          projectIds.add(parsed.$2);
      }
    }

    _deletingSelected = true;
    final deletedEventIds = <String>[];
    final deletedTaskIds = <String>[];
    final deletedProjectIds = <String>[];
    try {
      if (eventIds.isNotEmpty && await eventsProv.batchDelete(eventIds)) {
        deletedEventIds.addAll(eventIds);
      }
      if (taskIds.isNotEmpty && await tasksProv.batchDelete(taskIds)) {
        deletedTaskIds.addAll(taskIds);
      }
      if (projectIds.isNotEmpty && await projectsProv.batchDelete(projectIds)) {
        deletedProjectIds.addAll(projectIds);
      }
    } finally {
      _deletingSelected = false;
    }
    final count =
        deletedEventIds.length +
        deletedTaskIds.length +
        deletedProjectIds.length;
    if (count == 0 || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      _deletedMessage(
        l10n,
        deletedEventIds.isNotEmpty,
        deletedTaskIds.isNotEmpty,
        deletedProjectIds.isNotEmpty,
        count,
      ),
      actionLabel: l10n.undo,
      onAction: () {
        for (final id in deletedEventIds) {
          eventsProv.restoreEvent(id);
        }
        for (final id in deletedTaskIds) {
          tasksProv.restoreTask(id);
        }
        for (final id in deletedProjectIds) {
          projectsProv.restoreProject(id);
        }
      },
    );
  }

  List<Event> _filteredEvents(EventsProvider prov) {
    return prov.filterEvents(
      prov.activeEvents,
      searchQuery: _searchQuery,
      typeFilters: _typeFilters,
      startDate: _startDateFilter,
      endDate: _endDateFilter,
      favoritesOnly: _favoritesOnly,
    );
  }

  /// "Lunes, 5 de septiembre" / "Monday, September 5".
  String _weekdayDate(BuildContext context, DateTime date) {
    final label = DateFormat.MMMMEEEEd(
      AppLocalizations.of(context).localeName,
    ).format(date);
    return label.isEmpty ? label : label[0].toUpperCase() + label.substring(1);
  }

  /// Column header for the calendar grid (column 0 == configured week start).
  String _dayHeader(BuildContext context, int index, int weekStart) {
    final locale = AppLocalizations.of(context).localeName;
    // 2024-01-01 was a Monday, so January 1..7 maps weekdays 1..7.
    final reference = DateTime(
      2024,
      1,
      FormatPrefs.weekdayForColumn(index, weekStart),
    );
    return DateFormat.E(locale).format(reference).toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  DateTime get _today => _dateOnly(DateTime.now());

  void _closeDaySheet() {
    if (!_daySheetOpen &&
        !_daySheetFullScreen &&
        _expandedSheetSections.isEmpty) {
      return;
    }
    setState(() {
      _daySheetOpen = false;
      _daySheetFullScreen = false;
      _expandedSheetSections.clear();
    });
  }

  void _movePeriod(int delta) {
    if (_viewMode == _CalendarViewMode.agenda) return;
    if (_viewMode == _CalendarViewMode.month) {
      _changeMonth(delta);
      return;
    }
    final step = _viewMode == _CalendarViewMode.week ? 7 : 1;
    final anchor = _selectedDay ?? _today;
    final next = addCalendarDays(anchor, delta * step);
    setState(() {
      _selectedDay = _dateOnly(next);
      _currentMonth = DateTime(next.year, next.month, 1);
      _closeDaySheet();
    });
  }

  /// Moves the visible month and keeps the selection inside it, clamped to the
  /// last day so jumping from the 31st to February does not overflow.
  void _changeMonth(int delta) {
    final next = DateTime(_currentMonth.year, _currentMonth.month + delta, 1);
    final lastDay = DateTime(next.year, next.month + 1, 0).day;
    final day = (_selectedDay?.day ?? 1).clamp(1, lastDay);
    setState(() {
      _currentMonth = next;
      _selectedDay = DateTime(next.year, next.month, day);
      _closeDaySheet();
    });
  }

  /// Date/month jump from the title: year picker in month view, regular date
  /// picker for week/day/agenda.
  Future<void> _pickDate() async {
    final colors = BrainColors.of(context);
    final initial = _selectedDay ?? _currentMonth;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      initialDatePickerMode: _viewMode == _CalendarViewMode.month
          ? DatePickerMode.year
          : DatePickerMode.day,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(
            ctx,
          ).colorScheme.copyWith(primary: colors.accent, surface: colors.card),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final day = _dateOnly(picked);
      _selectedDay = day;
      _currentMonth = DateTime(day.year, day.month, 1);
      _closeDaySheet();
    });
  }

  void _goToToday() {
    final now = _today;
    setState(() {
      _currentMonth = DateTime(now.year, now.month, 1);
      _selectedDay = now;
      _todayTick++;
      _closeDaySheet();
    });
  }

  void _setViewMode(_CalendarViewMode mode) {
    if (mode == _viewMode) return;
    HapticHelper.selection();
    setState(() {
      _viewMode = mode;
      _closeDaySheet();
      _selectionMode = false;
      _selectedIds.clear();
      if (_selectedDay != null) {
        _currentMonth = DateTime(_selectedDay!.year, _selectedDay!.month, 1);
      }
    });
  }

  void _onGridSelectDate(DateTime day) {
    HapticHelper.selection();
    final normalized = _dateOnly(day);
    setState(() {
      _selectedDay = normalized;
      _currentMonth = DateTime(normalized.year, normalized.month, 1);
      if (_viewMode == _CalendarViewMode.week) {
        _viewMode = _CalendarViewMode.day;
      }
    });
  }

  void _openNewEvent(
    BuildContext context,
    DateTime date, {
    bool allDay = false,
    TimeOfDay? time,
    TimeOfDay? endTime,
  }) {
    final day = _dateOnly(date);
    if (allDay) {
      unawaited(
        showCalendarQuickCreateSheet(
          context,
          start: day,
          end: day,
          allDay: true,
        ),
      );
      return;
    }
    final now = DateTime.now();
    final today = _dateOnly(now);
    final defaultTime = day == today
        ? TimeOfDay(hour: (now.hour + 1).clamp(0, 23), minute: 0)
        : const TimeOfDay(hour: 9, minute: 0);
    final startTime = time ?? defaultTime;
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      startTime.hour,
      startTime.minute,
    );
    var end = endTime == null
        ? start.add(const Duration(hours: 1))
        : DateTime(day.year, day.month, day.day, endTime.hour, endTime.minute);
    if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
    unawaited(showCalendarQuickCreateSheet(context, start: start, end: end));
  }

  Future<void> _openNewTask(BuildContext context, DateTime date) async {
    final result = await QuickCaptureSheet.show(
      context,
      initialDueDate: _dateOnly(date),
      endOfDayDefault: true,
    );
    if (result == null || !context.mounted) return;
    await QuickCaptureSheet.commit(context, result);
  }

  Future<void> _refreshAll(
    TasksProvider tasksProv,
    ProjectsProvider projectsProv,
    EventsProvider eventsProv,
  ) => Future.wait([
    tasksProv.loadTasks(),
    projectsProv.loadProjects(),
    eventsProv.loadEvents(),
  ]);

  String _viewLabel(AppLocalizations l10n) {
    switch (_viewMode) {
      case _CalendarViewMode.month:
        return l10n.agendaMonth;
      case _CalendarViewMode.week:
        return l10n.agendaWeek;
      case _CalendarViewMode.day:
        return l10n.agendaDay;
      case _CalendarViewMode.agenda:
        return l10n.agendaList;
    }
  }

  IconData _viewIcon(_CalendarViewMode mode) {
    switch (mode) {
      case _CalendarViewMode.month:
        return Icons.calendar_view_month_rounded;
      case _CalendarViewMode.week:
        return Icons.calendar_view_week_rounded;
      case _CalendarViewMode.day:
        return Icons.calendar_view_day_rounded;
      case _CalendarViewMode.agenda:
        return Icons.view_agenda_rounded;
    }
  }

  String _periodTitle(BuildContext context) {
    final locale = AppLocalizations.of(context).localeName;
    final selected = _selectedDay ?? _today;
    switch (_viewMode) {
      case _CalendarViewMode.month:
        final label = DateFormat.MMMM(locale).format(_currentMonth);
        return '${_capitalize(label)} ${_currentMonth.year}';
      case _CalendarViewMode.week:
        final start = startOfWeek(
          selected,
          weekStart: context.watch<SettingsProvider>().weekStart,
        );
        final end = addCalendarDays(start, 6);
        final monthDay = DateFormat.MMMd(locale);
        final year = DateFormat.y(locale);
        if (start.year == end.year) {
          return '${monthDay.format(start)} – ${monthDay.format(end)} ${year.format(end)}';
        }
        return '${monthDay.format(start)} ${year.format(start)} – ${monthDay.format(end)} ${year.format(end)}';
      case _CalendarViewMode.day:
        return _weekdayDate(context, selected);
      case _CalendarViewMode.agenda:
        return AppLocalizations.of(context).upcomingEvents;
    }
  }

  bool _isCurrentPeriod() {
    final now = _today;
    switch (_viewMode) {
      case _CalendarViewMode.month:
        return _currentMonth.year == now.year &&
            _currentMonth.month == now.month;
      case _CalendarViewMode.week:
        final weekStart = context.read<SettingsProvider>().weekStart;
        final start = startOfWeek(_selectedDay ?? now, weekStart: weekStart);
        final end = addCalendarDays(start, 6);
        return !now.isBefore(start) && !now.isAfter(end);
      case _CalendarViewMode.day:
        return _isSameDay(_selectedDay ?? now, now);
      case _CalendarViewMode.agenda:
        return true;
    }
  }

  Widget _buildNavigationBar(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isAgenda = _viewMode == _CalendarViewMode.agenda;
    final prevTooltip = switch (_viewMode) {
      _CalendarViewMode.month => l10n.previousMonth,
      _CalendarViewMode.week => l10n.previousWeek,
      _CalendarViewMode.day => l10n.previousDay,
      _CalendarViewMode.agenda => l10n.previousPeriod,
    };
    final nextTooltip = switch (_viewMode) {
      _CalendarViewMode.month => l10n.nextMonth,
      _CalendarViewMode.week => l10n.nextWeek,
      _CalendarViewMode.day => l10n.nextDay,
      _CalendarViewMode.agenda => l10n.nextPeriod,
    };
    Widget navButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        iconSize: 22,
        color: colors.textSecondary,
        icon: Icon(icon),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 2),
      child: Row(
        children: [
          if (!isAgenda)
            navButton(
              icon: Icons.chevron_left_rounded,
              tooltip: prevTooltip,
              onTap: () => _movePeriod(-1),
            ),
          Expanded(
            child: Tooltip(
              message: isAgenda
                  ? l10n.upcomingEvents
                  : _viewMode == _CalendarViewMode.month
                  ? l10n.selectMonth
                  : l10n.dateLabel,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: isAgenda ? null : _pickDate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _periodTitle(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                          letterSpacing: 0.1,
                        ),
                      ),
                      if (_isCurrentPeriod() && !isAgenda)
                        Text(
                          _viewMode == _CalendarViewMode.month
                              ? l10n.thisMonth
                              : _viewMode == _CalendarViewMode.week
                              ? l10n.agendaWeek
                              : l10n.today,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textTertiary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _buildViewModeButton(context),
          if (!isAgenda)
            navButton(
              icon: Icons.chevron_right_rounded,
              tooltip: nextTooltip,
              onTap: () => _movePeriod(1),
            ),
          IconButton(
            onPressed: _goToToday,
            tooltip: l10n.today,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 19,
            color: colors.accentText,
            icon: const Icon(Icons.today_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildViewModeButton(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_CalendarViewMode>(
      key: const ValueKey('calendar-view-menu'),
      initialValue: _viewMode,
      tooltip: l10n.calendarChangeView,
      onSelected: _setViewMode,
      itemBuilder: (context) => [
        for (final mode in _CalendarViewMode.values)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                Icon(
                  _viewIcon(mode),
                  size: 18,
                  color: mode == _viewMode
                      ? colors.accentText
                      : colors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    switch (mode) {
                      _CalendarViewMode.month => l10n.agendaMonth,
                      _CalendarViewMode.week => l10n.agendaWeek,
                      _CalendarViewMode.day => l10n.agendaDay,
                      _CalendarViewMode.agenda => l10n.agendaList,
                    },
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: mode == _viewMode
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (mode == _viewMode)
                  Icon(Icons.check_rounded, size: 16, color: colors.accentText),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_viewIcon(_viewMode), size: 14, color: colors.textSecondary),
            const SizedBox(width: 4),
            Text(
              _viewLabel(l10n),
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
    );
  }

  List<String> _visibleSelectionKeys(
    TasksProvider tasksProv,
    ProjectsProvider projectsProv,
    EventsProvider eventsProv,
    SettingsProvider settingsProv,
    HolidayProvider holidayProv,
  ) {
    final days = <DateTime>[];
    final selected = _selectedDay == null ? null : _dateOnly(_selectedDay!);
    if (_viewMode == _CalendarViewMode.month) {
      if (!_daySheetOpen || selected == null) return const <String>[];
      days.add(selected);
    } else if (_viewMode == _CalendarViewMode.week ||
        _viewMode == _CalendarViewMode.day) {
      final anchor = selected ?? _today;
      if (_viewMode == _CalendarViewMode.week) {
        final start = startOfWeek(anchor, weekStart: settingsProv.weekStart);
        for (var i = 0; i < 7; i++) {
          days.add(addCalendarDays(start, i));
        }
      } else {
        days.add(anchor);
      }
    } else {
      var start = _today;
      if (selected != null && selected.isAfter(start)) start = selected;
      for (var i = 0; i < 120; i++) {
        days.add(addCalendarDays(start, i));
      }
    }
    final eventsByDay = _indexEventsByDay(_visibleEvents(eventsProv), days);
    final tasksByDay = settingsProv.preferences.showTasksInCalendar
        ? _indexTasksByDay(tasksProv)
        : <DateTime, List<Task>>{};
    final projectsByDay = settingsProv.preferences.showProjectsInCalendar
        ? _indexProjectsByDay(projectsProv)
        : <DateTime, List<Project>>{};
    final keys = <String>[];
    for (final day in days) {
      final data = _dayData(
        day,
        tasksProv,
        eventsProv,
        projectsProv,
        settingsProv,
        holidayProv,
        eventsByDay: eventsByDay,
        tasksByDay: tasksByDay,
        projectsByDay: projectsByDay,
      );
      for (final event in data.events) {
        keys.add(_eventKey(event.id));
      }
      for (final task in data.tasks) {
        keys.add(_taskKey(task.id));
      }
      for (final project in data.projects) {
        keys.add(_projectKey(project.id));
      }
    }
    if (_viewMode == _CalendarViewMode.agenda && keys.length > 100) {
      return keys.sublist(0, 100);
    }
    return keys;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tasksProv = context.watch<TasksProvider>();
    final projectsProv = context.watch<ProjectsProvider>();
    final eventsProv = context.watch<EventsProvider>();
    final typeConfigsProv = context.watch<EventTypeConfigsProvider>();
    final holidayProv = context.watch<HolidayProvider>();
    final settingsProv = context.watch<SettingsProvider>();

    final countryCode = settingsProv.preferences.countryCode;
    final regionCode = settingsProv.preferences.holidayRegion;
    if (settingsProv.preferences.showHolidays &&
        (countryCode != _holidayCountry ||
            regionCode != _holidayRegion ||
            _currentMonth.year != _holidayYear)) {
      // Request once per (country, region, year) instead of on every rebuild;
      // the provider caches, but the callback still churns every frame.
      _holidayCountry = countryCode;
      _holidayRegion = regionCode;
      _holidayYear = _currentMonth.year;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          holidayProv.loadHolidays(
            countryCode,
            _currentMonth.year,
            regionCode: regionCode,
          );
        }
      });
    }

    final selectableKeys = _visibleSelectionKeys(
      tasksProv,
      projectsProv,
      eventsProv,
      settingsProv,
      holidayProv,
    );
    final allItemsSelected =
        selectableKeys.isNotEmpty &&
        selectableKeys.every(_selectedIds.contains);
    final isMonth = _viewMode == _CalendarViewMode.month;
    final isPageScroll = isMonth || _viewMode == _CalendarViewMode.agenda;
    return PopScope(
      canPop: !(_daySheetOpen && isMonth),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _daySheetOpen) _closeDaySheet();
      },
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        body: SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected: allItemsSelected,
          onSelectAll: selectableKeys.isEmpty
              ? null
              : () => _toggleSelectAll(selectableKeys),
          actions: [
            SelectionAction(
              icon: Icons.delete_outline,
              label: AppLocalizations.of(context).delete,
              color: colors.red,
              onPressed: _deleteSelectedItems,
            ),
          ],
          child: CollectionTopLayout(
            tipScreenId: 'calendar',
            collapseMessagesOnScroll: isPageScroll,
            header: _daySheetFullScreen && isMonth
                ? const SizedBox.shrink()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSearchBar(),
                      if (_hasActiveFilters) _buildActiveFilterChips(),
                      _buildNavigationBar(context),
                      if (isMonth) _buildDayHeaders(),
                    ],
                  ),
            builder: (context, topInset) {
              switch (_viewMode) {
                case _CalendarViewMode.month:
                  return GestureDetector(
                    // Swiping horizontally flips the month; vertical scrolling
                    // still reaches the inner scroll view.
                    onHorizontalDragEnd: (details) {
                      final velocity = details.primaryVelocity ?? 0;
                      if (velocity < -200) {
                        _movePeriod(1);
                      } else if (velocity > 200) {
                        _movePeriod(-1);
                      }
                    },
                    child: Stack(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final gridHeight =
                                (constraints.maxHeight - topInset).clamp(
                                  0.0,
                                  double.infinity,
                                );
                            return RefreshIndicator(
                              edgeOffset: topInset,
                              onRefresh: () => _refreshAll(
                                tasksProv,
                                projectsProv,
                                eventsProv,
                              ),
                              child: ListView(
                                controller: _scrollController,
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.only(
                                  top: topInset,
                                  bottom: 8,
                                ),
                                children: [
                                  _buildCalendarGrid(
                                    context,
                                    tasksProv,
                                    eventsProv,
                                    projectsProv,
                                    settingsProv,
                                    holidayProv,
                                    availableHeight: (gridHeight - 8).clamp(
                                      0.0,
                                      double.infinity,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        if (_daySheetOpen && _selectedDay != null)
                          if (_daySheetFullScreen)
                            Positioned.fill(
                              child: _buildDayDetailsSheet(
                                context,
                                null,
                                tasksProv: tasksProv,
                                projectsProv: projectsProv,
                                eventsProv: eventsProv,
                                settingsProv: settingsProv,
                                holidayProv: holidayProv,
                                fullScreen: true,
                              ),
                            )
                          else
                            Positioned(
                              top: topInset,
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child:
                                  NotificationListener<
                                    DraggableScrollableNotification
                                  >(
                                    onNotification: (notification) {
                                      if (notification.extent < 0.12 &&
                                          _daySheetOpen) {
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              if (mounted && _daySheetOpen) {
                                                _closeDaySheet();
                                              }
                                            });
                                      }
                                      return true;
                                    },
                                    child: DraggableScrollableSheet(
                                      key: const ValueKey(
                                        'calendar-day-sheet-scroller',
                                      ),
                                      initialChildSize: _sheetInitialChildSize,
                                      minChildSize: _sheetMinChildSize,
                                      maxChildSize: _sheetMaxChildSize,
                                      builder:
                                          (sheetContext, scrollController) =>
                                              _buildDayDetailsSheet(
                                                sheetContext,
                                                scrollController,
                                                tasksProv: tasksProv,
                                                projectsProv: projectsProv,
                                                eventsProv: eventsProv,
                                                settingsProv: settingsProv,
                                                holidayProv: holidayProv,
                                                fullScreen: false,
                                              ),
                                    ),
                                  ),
                            ),
                      ],
                    ),
                  );
                case _CalendarViewMode.week:
                case _CalendarViewMode.day:
                  return Padding(
                    padding: EdgeInsets.only(top: topInset),
                    child: RefreshIndicator(
                      onRefresh: () =>
                          _refreshAll(tasksProv, projectsProv, eventsProv),
                      child: _buildTimeGridBody(
                        context,
                        tasksProv,
                        projectsProv,
                        eventsProv,
                        typeConfigsProv,
                        holidayProv,
                        settingsProv,
                      ),
                    ),
                  );
                case _CalendarViewMode.agenda:
                  return _buildAgendaBody(
                    context,
                    topInset,
                    tasksProv,
                    projectsProv,
                    eventsProv,
                    typeConfigsProv,
                    settingsProv,
                  );
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTimeGridBody(
    BuildContext context,
    TasksProvider tasksProv,
    ProjectsProvider projectsProv,
    EventsProvider eventsProv,
    EventTypeConfigsProvider typeConfigsProv,
    HolidayProvider holidayProv,
    SettingsProvider settingsProv,
  ) {
    final colors = BrainColors.of(context);
    final today = _today;
    final selected = _dateOnly(_selectedDay ?? today);
    final weekStart = settingsProv.weekStart;
    final days = _viewMode == _CalendarViewMode.week
        ? List<DateTime>.generate(
            7,
            (index) => addCalendarDays(
              startOfWeek(selected, weekStart: weekStart),
              index,
            ),
          )
        : <DateTime>[selected];
    final filtered = _hasActiveFilters
        ? _filteredEvents(eventsProv)
        : eventsProv.activeEvents;
    final eventsByDay = <DateTime, List<Event>>{};
    for (final day in days) {
      eventsByDay[day] = filtered.where((event) => event.occursOn(day)).toList()
        ..sort(compareEventsOnDay);
    }

    final extrasByDay = <DateTime, List<CalendarAllDayEntry>>{};
    if (settingsProv.preferences.showTasksInCalendar) {
      for (final task in tasksProv.tasks) {
        if (!task.isActive ||
            !_matchesSearch('${task.title} ${task.description}')) {
          continue;
        }
        final due = task.dueDate;
        if (due == null) continue;
        final key = _dateOnly(due);
        if (!days.any((day) => day == key)) continue;
        extrasByDay
            .putIfAbsent(key, () => [])
            .add(
              CalendarAllDayEntry(
                label: task.title,
                color: colors.blue,
                icon: Icons.checklist_rounded,
                onTap: () =>
                    Navigator.pushNamed(context, '/task', arguments: task.id),
              ),
            );
      }
    }
    if (settingsProv.preferences.showProjectsInCalendar) {
      for (final project in projectsProv.projects) {
        if (project.status != ProjectStatus.active ||
            !_matchesSearch(project.title)) {
          continue;
        }
        final deadline = project.deadline;
        if (deadline == null) continue;
        final key = _dateOnly(deadline);
        if (!days.any((day) => day == key)) continue;
        extrasByDay
            .putIfAbsent(key, () => [])
            .add(
              CalendarAllDayEntry(
                label: project.title,
                color: colors.orange,
                icon: Icons.folder_rounded,
                onTap: () => Navigator.pushNamed(
                  context,
                  '/project',
                  arguments: project.id,
                ),
              ),
            );
      }
    }

    final holidayNames = <DateTime, String>{};
    if (settingsProv.preferences.showHolidays) {
      for (final day in days) {
        if (!holidayProv.isHoliday(day)) continue;
        final name = holidayProv.holidayName(
          day,
          languageCode: settingsProv.preferences.languageCode,
        );
        if (name != null && name.isNotEmpty) holidayNames[day] = name;
      }
    }

    return CalendarTimeGridView(
      days: days,
      selectedDate: selected,
      eventsByDay: eventsByDay,
      allDayExtrasByDay: extrasByDay,
      colorForEvent: (event) =>
          typeConfigsProv.getConfigForEventType(event.eventType).color,
      onOpenEvent: (event) =>
          Navigator.pushNamed(context, '/event', arguments: event.id),
      onCreateEventAt: (dateTime) => _openNewEvent(
        context,
        dateTime,
        time: TimeOfDay.fromDateTime(dateTime),
      ),
      onCreateEventRange: (start, end) => _openNewEvent(
        context,
        start,
        time: TimeOfDay.fromDateTime(start),
        endTime: TimeOfDay.fromDateTime(end),
      ),
      onCreateAllDayEvent: (day) => _openNewEvent(context, day, allDay: true),
      onSelectDate: _onGridSelectDate,
      holidayNamesByDay: holidayNames,
      holidayColor: Color(settingsProv.preferences.holidayColorValue),
      focusTodaySignal: _todayTick,
    );
  }

  Widget _buildAgendaBody(
    BuildContext context,
    double topInset,
    TasksProvider tasksProv,
    ProjectsProvider projectsProv,
    EventsProvider eventsProv,
    EventTypeConfigsProvider typeConfigsProv,
    SettingsProvider settingsProv,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    if (!eventsProv.isLoaded) {
      if (eventsProv.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(onRetry: () => eventsProv.loadEvents()),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const SkeletonList(itemCount: 4, itemHeight: 64),
      );
    }
    final today = _today;
    var start = today;
    final selected = _selectedDay == null ? null : _dateOnly(_selectedDay!);
    if (selected != null && selected.isAfter(start)) start = selected;
    final filtered = _hasActiveFilters
        ? _filteredEvents(eventsProv)
        : eventsProv.activeEvents;
    final showTasks = settingsProv.preferences.showTasksInCalendar;
    final showProjects = settingsProv.preferences.showProjectsInCalendar;
    final groups = <_AgendaGroup>[];
    const horizonDays = 120;
    const maxEntries = 100;
    var entryCount = 0;
    for (
      var offset = 0;
      offset < horizonDays && entryCount < maxEntries;
      offset++
    ) {
      final day = addCalendarDays(start, offset);
      final items = <_AgendaItem>[];
      for (final event in filtered) {
        if (event.occursOn(day)) items.add(_AgendaItem(event: event));
      }
      if (showTasks) {
        for (final task in tasksProv.tasks) {
          if (!task.isActive ||
              !_matchesSearch('${task.title} ${task.description}')) {
            continue;
          }
          final due = task.dueDate;
          if (due != null && _isSameDay(due, day)) {
            items.add(_AgendaItem(task: task));
          }
        }
      }
      if (showProjects) {
        for (final project in projectsProv.projects) {
          if (project.status != ProjectStatus.active ||
              !_matchesSearch(project.title)) {
            continue;
          }
          final deadline = project.deadline;
          if (deadline != null && _isSameDay(deadline, day)) {
            items.add(_AgendaItem(project: project));
          }
        }
      }
      if (items.isEmpty) continue;
      items.sort(_compareAgendaItems);
      groups.add(_AgendaGroup(day: day, items: items));
      entryCount += items.length;
    }
    if (groups.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: RefreshIndicator(
          onRefresh: () => _refreshAll(tasksProv, projectsProv, eventsProv),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 90),
            children: [
              Icon(
                Icons.event_available_rounded,
                size: 42,
                color: colors.textTertiary.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.noUpcomingEvents,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (_hasActiveFilters)
                Center(
                  child: TextButton(
                    onPressed: _clearFilters,
                    child: Text(l10n.clearFilters),
                  ),
                ),
              Center(
                child: TextButton.icon(
                  onPressed: () => _openNewEvent(context, start),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.newEvent),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _refreshAll(tasksProv, projectsProv, eventsProv),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 90),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAgendaDayHeader(context, group.day),
              for (final item in group.items)
                _buildAgendaItem(
                  context,
                  item,
                  tasksProv,
                  typeConfigsProv,
                  colors,
                  l10n,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAgendaDayHeader(BuildContext context, DateTime day) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final today = _today;
    final relative = _isSameDay(day, today)
        ? l10n.today
        : _isSameDay(day, addCalendarDays(today, 1))
        ? l10n.tomorrow
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        children: [
          if (relative != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                relative,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.accentText,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              _weekdayDate(context, day),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgendaItem(
    BuildContext context,
    _AgendaItem item,
    TasksProvider tasksProv,
    EventTypeConfigsProvider typeConfigsProv,
    BrainColors colors,
    AppLocalizations l10n,
  ) {
    final event = item.event;
    if (event != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SelectableCard(
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(_eventKey(event.id)),
          onLongPress: () => _enterSelection(_eventKey(event.id)),
          onSelect: () => _toggleSelection(_eventKey(event.id)),
          child: _EventTile(
            event: event,
            typeConfig: typeConfigsProv.getConfigForEventType(event.eventType),
            onTap: () =>
                Navigator.pushNamed(context, '/event', arguments: event.id),
          ),
        ),
      );
    }
    final task = item.task;
    if (task != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SelectableCard(
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(_taskKey(task.id)),
          onLongPress: () => _enterSelection(_taskKey(task.id)),
          onSelect: () => _toggleSelection(_taskKey(task.id)),
          child: TaskCard(
            task: task,
            onTap: () =>
                Navigator.pushNamed(context, '/task', arguments: task.id),
            onToggle: () => tasksProv.toggleTaskStatus(task.id),
          ),
        ),
      );
    }
    final project = item.project!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(_projectKey(project.id)),
        onLongPress: () => _enterSelection(_projectKey(project.id)),
        onSelect: () => _toggleSelection(_projectKey(project.id)),
        child: _ItemTile(
          icon: Icons.folder_open_rounded,
          title: project.title,
          subtitle: l10n.project,
          color: colors.orange,
          onTap: () =>
              Navigator.pushNamed(context, '/project', arguments: project.id),
        ),
      ),
    );
  }

  Widget _buildDayHeaders() {
    final colors = BrainColors.of(context);
    final weekStart = context.watch<SettingsProvider>().weekStart;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: List.generate(
          7,
          (i) => Expanded(
            child: Center(
              child: Text(
                _dayHeader(context, i, weekStart),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: colors.textTertiary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarGrid(
    BuildContext context,
    TasksProvider tasksProv,
    EventsProvider eventsProv,
    ProjectsProvider projectsProv,
    SettingsProvider settingsProv,
    HolidayProvider holidayProv, {
    required double availableHeight,
  }) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final leadingBlanks = FormatPrefs.leadingBlanks(
      firstDay,
      settingsProv.weekStart,
    );
    final daysInMonth = lastDay.day;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final numRows = totalCells ~/ 7;
    final gridStart = addCalendarDays(firstDay, -leadingBlanks);
    final todayKey = _today;
    final selectedKey = _selectedDay == null ? null : _dateOnly(_selectedDay!);
    final holidayColor = Color(settingsProv.preferences.holidayColorValue);
    final dates = List<DateTime>.generate(
      totalCells,
      (index) => _dateOnly(addCalendarDays(gridStart, index)),
    );
    final eventsByDay = _indexEventsByDay(_visibleEvents(eventsProv), dates);
    final tasksByDay = settingsProv.preferences.showTasksInCalendar
        ? _indexTasksByDay(tasksProv)
        : <DateTime, List<Task>>{};
    final projectsByDay = settingsProv.preferences.showProjectsInCalendar
        ? _indexProjectsByDay(projectsProv)
        : <DateTime, List<Project>>{};
    final cells = <DateTime, _MonthCellData>{};

    for (final date in dates) {
      cells[date] = _dayData(
        date,
        tasksProv,
        eventsProv,
        projectsProv,
        settingsProv,
        holidayProv,
        eventsByDay: eventsByDay,
        tasksByDay: tasksByDay,
        projectsByDay: projectsByDay,
      );
    }

    final rowHeight = (availableHeight / numRows).clamp(62.0, 180.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: rowHeight * numRows,
        child: Column(
          children: List.generate(numRows, (row) {
            return Expanded(
              child: Row(
                children: List.generate(7, (col) {
                  final date = _dateOnly(
                    addCalendarDays(gridStart, row * 7 + col),
                  );
                  final weekday = FormatPrefs.weekdayForColumn(
                    col,
                    settingsProv.weekStart,
                  );
                  return Expanded(
                    child: _buildMonthCell(
                      context,
                      date,
                      cells[date] ?? const _MonthCellData(),
                      isCurrentMonth:
                          date.year == _currentMonth.year &&
                          date.month == _currentMonth.month,
                      isToday: date == todayKey,
                      isSelected: selectedKey != null && date == selectedKey,
                      isWeekend:
                          weekday == DateTime.saturday ||
                          weekday == DateTime.sunday,

                      holidayColor: holidayColor,
                    ),
                  );
                }),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildMonthCell(
    BuildContext context,
    DateTime date,
    _MonthCellData data, {
    required bool isCurrentMonth,
    required bool isToday,
    required bool isSelected,
    required bool isWeekend,
    required Color holidayColor,
  }) {
    final colors = BrainColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weekendBg = isDark
        ? const Color(0xFF1E1B14)
        : const Color(0xFFFFF7E8);
    final weekendBorder = isDark
        ? const Color(0xFF2B2618)
        : const Color(0xFFF1E2C2);
    final holiday = data.holidayName != null;
    final l10n = AppLocalizations.of(context);
    final semanticsLabel = [
      _weekdayDate(context, date),
      ?data.holidayName,
      if (data.tasks.isNotEmpty)
        l10n.labelWithCount(l10n.tasks, data.tasks.length),
      if (data.projects.isNotEmpty)
        l10n.labelWithCount(l10n.projects, data.projects.length),
      if (data.events.isNotEmpty)
        l10n.labelWithCount(l10n.events, data.events.length),
    ].join(', ');

    void selectDay() {
      HapticHelper.selection();
      setState(() {
        _selectedDay = date;
        if (!isCurrentMonth) {
          _currentMonth = DateTime(date.year, date.month, 1);
        }
        _daySheetOpen = true;
        _daySheetFullScreen = false;
        _expandedSheetSections.clear();
      });
    }

    void createOnDay() {
      HapticHelper.medium();
      if (!isCurrentMonth) {
        setState(() {
          _selectedDay = date;
          _currentMonth = DateTime(date.year, date.month, 1);
        });
      } else {
        setState(() => _selectedDay = date);
      }
      _showCreateOptions(context, date);
    }

    return Semantics(
      button: true,
      container: true,
      selected: isSelected,
      excludeSemantics: true,
      label: semanticsLabel,
      onTap: selectDay,
      onLongPress: createOnDay,
      child: GestureDetector(
        onTap: selectDay,
        onLongPress: createOnDay,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.accent.withValues(alpha: 0.20),
                      colors.accent.withValues(alpha: 0.07),
                    ],
                  )
                : null,
            color: isSelected
                ? null
                : holiday
                ? holidayColor.withValues(alpha: isDark ? 0.11 : 0.07)
                : isWeekend
                ? weekendBg
                : colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? colors.accent
                  : holiday
                  ? holidayColor.withValues(alpha: 0.26)
                  : isWeekend
                  ? weekendBorder
                  : colors.border,
              width: isSelected
                  ? 2
                  : holiday
                  ? 1.2
                  : 1,
            ),
          ),
          child: Opacity(
            opacity: isCurrentMonth ? 1 : 0.4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compactCell = constraints.maxHeight < 80;
                  return MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.0,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        3,
                        compactCell ? 2 : 4,
                        3,
                        compactCell ? 2 : 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 24,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isToday ? colors.accent : null,
                                    shape: BoxShape.circle,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${date.day}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isToday || isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isToday
                                            ? colors.onAccent
                                            : holiday
                                            ? holidayColor
                                            : colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                if (holiday)
                                  Positioned(
                                    right: 1,
                                    top: 0,
                                    child: Icon(
                                      Icons.celebration_rounded,
                                      size: 13,
                                      color: holidayColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Expanded(
                            child: _buildMonthIndicators(
                              data,
                              colors,
                              compact: compactCell,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthIndicators(
    _MonthCellData data,
    BrainColors colors, {
    bool compact = false,
  }) {
    // Every active category keeps its symbol visible; FittedBox scales the
    // stack down on short cells instead of replacing a symbol with "+N".
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (data.tasks.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 0 : 2),
              child: _buildMonthChip(
                icon: Icons.check_circle_outline_rounded,
                count: data.tasks.length,
                color: colors.blue,
                tint: colors.blue.withValues(alpha: 0.16),
                compact: compact,
              ),
            ),
          if (data.events.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 0 : 2),
              child: _buildMonthChip(
                icon: Icons.calendar_today_outlined,
                count: data.events.length,
                color: colors.textSecondary,
                tint: colors.cardElevated,
                compact: compact,
              ),
            ),
          if (data.projects.isNotEmpty)
            _buildMonthChip(
              icon: Icons.folder_rounded,
              count: data.projects.length,
              color: colors.accentText,
              tint: colors.accent.withValues(alpha: 0.18),
              compact: compact,
            ),
        ],
      ),
    );
  }

  Widget _buildMonthChip({
    required IconData icon,
    required int count,
    required Color color,
    required Color tint,
    bool compact = false,
  }) {
    return Container(
      height: compact ? 16 : 20,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 11 : 13, color: color),
            const SizedBox(width: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<PublicHoliday> _monthHolidays(
    HolidayProvider holidayProv,
    DateTime month,
  ) {
    final list =
        holidayProv.holidays
            .where(
              (h) => h.date.year == month.year && h.date.month == month.month,
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  Map<DateTime, List<Event>> _indexEventsByDay(
    List<Event> events,
    Iterable<DateTime> days,
  ) {
    final map = <DateTime, List<Event>>{};
    for (final day in days) {
      final list = events.where((e) => e.occursOn(day)).toList()
        ..sort(compareEventsOnDay);
      if (list.isNotEmpty) map[day] = list;
    }
    return map;
  }

  Map<DateTime, List<Task>> _indexTasksByDay(TasksProvider tasksProv) {
    final map = <DateTime, List<Task>>{};
    for (final task in tasksProv.tasks) {
      if (!task.isActive ||
          task.dueDate == null ||
          !_matchesSearch('${task.title} ${task.description}')) {
        continue;
      }
      map.putIfAbsent(_dateOnly(task.dueDate!), () => []).add(task);
    }
    for (final list in map.values) {
      list.sort((a, b) => b.priority.index.compareTo(a.priority.index));
    }
    return map;
  }

  Map<DateTime, List<Project>> _indexProjectsByDay(
    ProjectsProvider projectsProv,
  ) {
    final map = <DateTime, List<Project>>{};
    for (final project in projectsProv.projects) {
      if (project.status != ProjectStatus.active ||
          project.deadline == null ||
          !_matchesSearch(project.title)) {
        continue;
      }
      map.putIfAbsent(_dateOnly(project.deadline!), () => []).add(project);
    }
    return map;
  }

  List<Event> _visibleEvents(EventsProvider eventsProv) =>
      _hasActiveFilters ? _filteredEvents(eventsProv) : eventsProv.activeEvents;

  _MonthCellData _dayData(
    DateTime date,
    TasksProvider tasksProv,
    EventsProvider eventsProv,
    ProjectsProvider projectsProv,
    SettingsProvider settingsProv,
    HolidayProvider holidayProv, {
    Map<DateTime, List<Event>>? eventsByDay,
    Map<DateTime, List<Task>>? tasksByDay,
    Map<DateTime, List<Project>>? projectsByDay,
  }) {
    final dayEvents =
        eventsByDay?[date] ??
              _visibleEvents(eventsProv).where((e) => e.occursOn(date)).toList()
          ..sort(compareEventsOnDay);
    final tasks = settingsProv.preferences.showTasksInCalendar
        ? (tasksByDay?[date] ??
                tasksProv.tasks
                    .where(
                      (t) =>
                          t.isActive &&
                          t.dueDate != null &&
                          _isSameDay(t.dueDate!, date) &&
                          _matchesSearch('${t.title} ${t.description}'),
                    )
                    .toList()
            ..sort((a, b) => b.priority.index.compareTo(a.priority.index)))
        : <Task>[];
    final projects = settingsProv.preferences.showProjectsInCalendar
        ? (projectsByDay?[date] ??
              projectsProv.projects
                  .where(
                    (p) =>
                        p.status == ProjectStatus.active &&
                        p.deadline != null &&
                        _isSameDay(p.deadline!, date) &&
                        _matchesSearch(p.title),
                  )
                  .toList())
        : <Project>[];
    String? holidayName;
    if (settingsProv.preferences.showHolidays &&
        date.year == _currentMonth.year &&
        date.month == _currentMonth.month &&
        holidayProv.isHoliday(date)) {
      final name = holidayProv.holidayName(
        date,
        languageCode: settingsProv.preferences.languageCode,
      );
      if (name != null && name.isNotEmpty) holidayName = name;
    }
    return _MonthCellData(
      events: dayEvents,
      tasks: tasks,
      projects: projects,
      holidayName: holidayName,
    );
  }

  static const double _sheetInitialChildSize = 0.48;
  static const double _sheetMinChildSize = 0.0;
  static const double _sheetMaxChildSize = 0.75;
  static const int _sheetCollapseLimit = 4;
  static const double _sheetTitleMaxWidth = 140;

  Widget _buildDayDetailsSheet(
    BuildContext context,
    ScrollController? scrollController, {
    required TasksProvider tasksProv,
    required ProjectsProvider projectsProv,
    required EventsProvider eventsProv,
    required SettingsProvider settingsProv,
    required HolidayProvider holidayProv,
    required bool fullScreen,
  }) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final day = _dateOnly(_selectedDay ?? _today);
    final data = _dayData(
      day,
      tasksProv,
      eventsProv,
      projectsProv,
      settingsProv,
      holidayProv,
    );
    final monthHolidays = settingsProv.preferences.showHolidays
        ? _monthHolidays(holidayProv, _currentMonth)
        : <PublicHoliday>[];

    return Container(
      key: const ValueKey('calendar-day-sheet'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: fullScreen
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(20)),
        border: fullScreen
            ? null
            : Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: fullScreen,
        bottom: false,
        child: ClipRect(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final handleHeight = fullScreen
                  ? 0.0
                  : (constraints.maxHeight < 20 ? constraints.maxHeight : 16.0);
              // While the sheet is dragged almost closed, drop the fixed header
              // instead of letting a tall Column overflow the tiny viewport.
              final showHeader = constraints.maxHeight >= 110;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    children: [
                      if (handleHeight > 0) SizedBox(height: handleHeight),
                      if (showHeader)
                        _buildSheetHeader(
                          context,
                          day: day,
                          colors: colors,
                          l10n: l10n,
                          fullScreen: fullScreen,
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                          child: _buildSheetBody(
                            context,
                            data: data,
                            monthHolidays: monthHolidays,
                            colors: colors,
                            l10n: l10n,
                            settingsProv: settingsProv,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!fullScreen && constraints.maxHeight >= 20)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: handleHeight,
                      child: Center(
                        child: InkWell(
                          key: const ValueKey('calendar-day-sheet-handle'),
                          onTap: _closeDaySheet,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
                            child: Container(
                              width: 44,
                              height: 4,
                              decoration: BoxDecoration(
                                color: colors.border,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSheetHeader(
    BuildContext context, {
    required DateTime day,
    required BrainColors colors,
    required AppLocalizations l10n,
    required bool fullScreen,
  }) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, fullScreen ? 12 : 8, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _capitalize(DateFormat.EEEE(l10n.localeName).format(day)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: fullScreen ? 26 : 23,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    _sheetFullDate(day, l10n.localeName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                key: const ValueKey('calendar-day-fullscreen-toggle'),
                onTap: () {
                  setState(() => _daySheetFullScreen = !fullScreen);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(
                    fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    size: 21,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _showCreateOptions(context, day),
              icon: Icon(
                Icons.add_rounded,
                size: 18,
                color: colors.textPrimary,
              ),
              label: Text(_addLabel(l10n)),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetBody(
    BuildContext context, {
    required _MonthCellData data,
    required List<PublicHoliday> monthHolidays,
    required BrainColors colors,
    required AppLocalizations l10n,
    required SettingsProvider settingsProv,
  }) {
    bool expanded(String key) => _expandedSheetSections.contains(key);
    void toggle(String key) => setState(() {
      if (!_expandedSheetSections.remove(key)) {
        _expandedSheetSections.add(key);
      }
    });

    Widget toggleButton(String key, int total) {
      final hidden = total - _sheetCollapseLimit;
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => toggle(key),
          style: TextButton.styleFrom(
            foregroundColor: colors.textSecondary,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            expanded(key) ? _showLessLabel(l10n) : _seeAllLabel(l10n, hidden),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    List<T> visible<T>(List<T> items, String key) =>
        expanded(key) ? items : items.take(_sheetCollapseLimit).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Order: Festivos -> Eventos -> Tareas -> Proyectos relacionados.
        if (monthHolidays.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildSheetSectionLabel(
            icon: Icons.celebration_rounded,
            label: '${_monthHolidaysLabel(l10n)} (${monthHolidays.length}):',
            color: Color(settingsProv.preferences.holidayColorValue),
          ),
          const SizedBox(height: 8),
          _buildMonthHolidaysStrip(context, monthHolidays, settingsProv),
        ],
        if (data.events.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildSheetSectionLabel(
            icon: Icons.calendar_today_outlined,
            label: '${l10n.events} (${data.events.length})',
            color: colors.textSecondary,
          ),
          const SizedBox(height: 8),
          for (final event in visible(data.events, 'events'))
            _buildSheetEventRow(context, event, colors: colors, l10n: l10n),
          if (data.events.length > _sheetCollapseLimit)
            toggleButton('events', data.events.length),
        ],
        if (data.tasks.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildSheetSectionLabel(
            icon: Icons.check_circle_outline_rounded,
            label: '${l10n.tasks} (${data.tasks.length})',
            color: colors.blue,
          ),
          const SizedBox(height: 8),
          for (final task in visible(data.tasks, 'tasks'))
            _buildSheetTaskRow(context, task, colors: colors, l10n: l10n),
          if (data.tasks.length > _sheetCollapseLimit)
            toggleButton('tasks', data.tasks.length),
        ],
        if (data.projects.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildSheetSectionLabel(
            icon: Icons.folder_rounded,
            label: 'Proyectos (${data.projects.length})',
            color: colors.accentText,
          ),
          const SizedBox(height: 8),
          for (final project in visible(data.projects, 'projects'))
            _buildSheetProjectRow(context, project, colors: colors, l10n: l10n),
          if (data.projects.length > _sheetCollapseLimit)
            toggleButton('projects', data.projects.length),
        ],
        if (data.tasks.isEmpty &&
            data.events.isEmpty &&
            data.projects.isEmpty &&
            data.holidayName == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              l10n.noActivities,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.textTertiary),
            ),
          ),
      ],
    );
  }

  Widget _buildSheetSectionLabel({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Color _sheetDateColor(
    DateTime? date, {
    DateTime? end,
    bool allDay = false,
    required BrainColors colors,
  }) {
    if (date == null) return colors.textSecondary;
    final reference = end ?? date;
    final expired = allDay
        ? _dateOnly(reference).isBefore(_today)
        : reference.isBefore(DateTime.now());
    return expired ? colors.dangerText : colors.textSecondary;
  }

  Widget _buildSheetTaskRow(
    BuildContext context,
    Task task, {
    required BrainColors colors,
    required AppLocalizations l10n,
  }) {
    final due = task.dueDate;
    final dateText = due != null
        ? FormatPrefs.formatDateTime(due)
        : l10n.noDueDate;
    final dateColor = task.isOverdue ? colors.dangerText : colors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(_taskKey(task.id)),
        onLongPress: () => _enterSelection(_taskKey(task.id)),
        onSelect: () => _toggleSelection(_taskKey(task.id)),
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: colors.blue.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () =>
                Navigator.pushNamed(context, '/task', arguments: task.id),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.blue.withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 24,
                    color: colors.blue,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _sheetTitleMaxWidth,
                      ),
                      child: Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: dateColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              dateText,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: dateColor,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildSheetEventRow(
    BuildContext context,
    Event event, {
    required BrainColors colors,
    required AppLocalizations l10n,
  }) {
    final dateText = FormatPrefs.formatDateTime(event.startDate);
    final dateColor = _sheetDateColor(
      event.startDate,
      end: event.endDate,
      allDay: event.allDay,
      colors: colors,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(_eventKey(event.id)),
        onLongPress: () => _enterSelection(_eventKey(event.id)),
        onSelect: () => _toggleSelection(_eventKey(event.id)),
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () =>
                Navigator.pushNamed(context, '/event', arguments: event.id),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 24,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _sheetTitleMaxWidth,
                      ),
                      child: Text(
                        event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: dateColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              dateText,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: dateColor,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildSheetProjectRow(
    BuildContext context,
    Project project, {
    required BrainColors colors,
    required AppLocalizations l10n,
  }) {
    final deadline = project.deadline;
    final dateText = deadline != null
        ? FormatPrefs.formatDateTime(deadline)
        : project.status == ProjectStatus.active
        ? l10n.inProgressTasks
        : project.status.labelOf(l10n);
    final dateColor = _sheetDateColor(deadline, colors: colors);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(_projectKey(project.id)),
        onLongPress: () => _enterSelection(_projectKey(project.id)),
        onSelect: () => _toggleSelection(_projectKey(project.id)),
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: colors.accent.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () =>
                Navigator.pushNamed(context, '/project', arguments: project.id),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.22),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_rounded,
                    size: 24,
                    color: colors.accentText,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _sheetTitleMaxWidth,
                      ),
                      child: Text(
                        project.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: dateColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              dateText,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: dateColor,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildMonthHolidaysStrip(
    BuildContext context,
    List<PublicHoliday> holidays,
    SettingsProvider settingsProv,
  ) {
    final holidayColor = Color(settingsProv.preferences.holidayColorValue);
    final l10n = AppLocalizations.of(context);
    final df = DateFormat('d MMM', l10n.localeName);
    final selected = _dateOnly(_selectedDay ?? _today);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final h in holidays)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: holidayColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_dateOnly(h.date) == selected) ...[
                      Icon(
                        Icons.celebration_rounded,
                        size: 12,
                        color: holidayColor,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      '${df.format(h.date)} · ${_holidayDisplayName(h, settingsProv)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: holidayColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _holidayDisplayName(
    PublicHoliday holiday,
    SettingsProvider settingsProv,
  ) =>
      (settingsProv.preferences.languageCode == 'en' ||
          holiday.localName.isEmpty)
      ? holiday.name
      : holiday.localName;

  String _sheetFullDate(DateTime day, String locale) =>
      switch (FormatPrefs.dateFormat) {
        'monthFirst' => DateFormat('MMMM d yyyy', locale).format(day),
        'iso' => DateFormat('yyyy-MM-dd', locale).format(day),
        _ => DateFormat('d MMMM yyyy', locale).format(day),
      };

  String _clearShortLabel(AppLocalizations l10n) =>
      l10n.localeName.startsWith('es') ? 'Limpiar' : 'Clear';

  String _addLabel(AppLocalizations l10n) =>
      l10n.localeName.startsWith('es') ? 'Añadir' : 'Add';

  String _seeAllLabel(AppLocalizations l10n, int hidden) =>
      l10n.localeName.startsWith('es')
      ? 'Ver todos (+$hidden)'
      : 'See all (+$hidden)';

  String _showLessLabel(AppLocalizations l10n) =>
      l10n.localeName.startsWith('es') ? 'Mostrar menos' : 'Show less';

  String _monthHolidaysLabel(AppLocalizations l10n) =>
      l10n.localeName.startsWith('es')
      ? 'Festivos del mes'
      : 'Holidays this month';

  void _showCreateOptions(BuildContext context, DateTime date) {
    final dateStr = _weekdayDate(context, date);

    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_month_rounded,
                      size: 22,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateStr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          AppLocalizations.of(context).whatToCreate,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _CreateOptionTile(
                icon: Icons.event_rounded,
                label: AppLocalizations.of(context).newEvent,
                color: colors.textPrimary,
                onTap: () {
                  Navigator.pop(ctx);
                  _openNewEvent(context, date);
                },
              ),
              const SizedBox(height: 8),
              _CreateOptionTile(
                icon: Icons.checklist_rounded,
                label: AppLocalizations.of(context).createTask,
                color: colors.blue,
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(_openNewTask(context, date));
                },
              ),
              const SizedBox(height: 8),
              _CreateOptionTile(
                icon: Icons.folder_rounded,
                label: AppLocalizations.of(context).createProject,
                color: colors.accent,
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(_openNewProject(context, date));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openNewProject(BuildContext context, DateTime date) async {
    final l10n = AppLocalizations.of(context);
    // Deadline at 23:59:00 of the tapped day.
    final deadline = DateTime(date.year, date.month, date.day, 23, 59, 0);
    final title = await showDialog<String>(
      context: context,
      builder: (_) => _ProjectQuickCreateDialog(deadline: deadline),
    );
    if (title == null || title.isEmpty || !context.mounted) return;
    final result = await context.read<ProjectsProvider>().addProject(
      title: title,
      deadline: deadline,
    );
    if (!context.mounted) return;
    if (result.isSuccess) {
      showSuccessNotification(l10n.notificationProjectCreated(title));
    } else {
      showErrorDialog(l10n.errorOccurred);
    }
  }

  Widget _buildSearchBar() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: AppSearchField(
              controller: _searchController,
              hintText: l10n.eventSearchHint,
              onChanged: _onSearchChanged,
              onCleared: () => _onSearchChanged(''),
            ),
          ),
          const SizedBox(width: 8),
          CollectionToolbarButton(
            icon: Icons.filter_alt_outlined,
            label: l10n.filter,
            isActive: _hasActiveFilters,
            badgeCount: _activeFilterCount,
            onTap: () => _showFilterSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilterChips() {
    final l10n = AppLocalizations.of(context);
    final df = _dayMonth();
    final chips = <Widget>[];

    if (_searchQuery.trim().isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: _searchQuery.trim(),
          onRemove: () {
            _searchDebounce?.cancel();
            _searchController.clear();
            setState(() => _searchQuery = '');
          },
        ),
      );
    }

    for (final type in _typeFilters) {
      chips.add(
        CollectionActiveFilterChip(
          label: type.labelOf(l10n),
          onRemove: () => setState(() {
            _typeFilters.remove(type);
          }),
        ),
      );
    }

    if (_startDateFilter != null || _endDateFilter != null) {
      final label =
          '${_startDateFilter != null ? df.format(_startDateFilter!) : '...'} - '
          '${_endDateFilter != null ? df.format(_endDateFilter!) : '...'}';
      chips.add(
        CollectionActiveFilterChip(
          label: label,
          onRemove: () => setState(() {
            _startDateFilter = null;
            _endDateFilter = null;
          }),
        ),
      );
    }

    if (_favoritesOnly) {
      chips.add(
        CollectionActiveFilterChip(
          label: l10n.favorites,
          onRemove: () => setState(() {
            _favoritesOnly = false;
          }),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: CollectionActiveFilters(
        chips: chips,
        onClear: _clearFilters,
        clearLabel: _clearShortLabel(l10n),
      ),
    );
  }

  Future<void> _showFilterSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final typeConfigsProv = context.read<EventTypeConfigsProvider>();
    final localTypes = Set<EventType>.from(_typeFilters);
    DateTime? localStart = _startDateFilter;
    DateTime? localEnd = _endDateFilter;
    var localFavorites = _favoritesOnly;

    final action = await showCollectionFilterSheet(
      context,
      builder: (setSheetState) {
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.event_rounded,
              title: l10n.eventTypeLabel,
              actionLabel: l10n.all,
              onAction: () => setSheetState(localTypes.clear),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final config in typeConfigsProv.allConfigs)
                    if (config.builtInType != null)
                      CollectionFilterOptionChip(
                        emoji: config.useIcon ? null : config.icon,
                        icon: config.useIcon ? config.resolvedIcon : null,
                        label: eventTypeDisplayName(l10n, config),
                        color: colors.accent,
                        selected: localTypes.contains(config.builtInType),
                        onTap: () => setSheetState(() {
                          final type = config.builtInType!;
                          if (!localTypes.remove(type)) localTypes.add(type);
                        }),
                      ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.calendar_month_rounded,
              title: l10n.dateLabel,
              actionLabel: l10n.all,
              onAction: () => setSheetState(() {
                localStart = null;
                localEnd = null;
              }),
              child: Row(
                children: [
                  Expanded(
                    child: CollectionFilterDateField(
                      date: localStart,
                      placeholder: l10n.fromDate,
                      color: colors.accent,
                      onChanged: (date) =>
                          setSheetState(() => localStart = date),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CollectionFilterDateField(
                      date: localEnd,
                      placeholder: l10n.toDate,
                      color: colors.accent,
                      onChanged: (date) => setSheetState(() => localEnd = date),
                    ),
                  ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.tune_rounded,
              title: l10n.extraFilters,
              child: CollectionFilterSwitch(
                title: l10n.favoritesOnly,
                value: localFavorites,
                onChanged: (value) =>
                    setSheetState(() => localFavorites = value),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || action == null) return;
    if (action == CollectionFilterAction.clear) {
      _clearFilters();
      return;
    }
    setState(() {
      _typeFilters = localTypes;
      _startDateFilter = localStart;
      _endDateFilter = localEnd;
      _favoritesOnly = localFavorites;
    });
  }
}

class _CalendarRowCard extends StatelessWidget {
  const _CalendarRowCard({
    required this.tint,
    required this.onTap,
    required this.child,
  });

  final Color tint;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: tint,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ItemTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return _CalendarRowCard(
      tint: color.withValues(alpha: 0.06),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: colors.textTertiary),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final Event event;
  final EventTypeConfig typeConfig;
  final VoidCallback onTap;

  const _EventTile({
    required this.event,
    required this.typeConfig,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final dateFormat = DateFormat(FormatPrefs.timePattern);
    final hasTime = !event.allDay;
    final end = event.endDate;
    final showRange =
        hasTime &&
        end != null &&
        end.isAfter(event.startDate) &&
        end.year == event.startDate.year &&
        end.month == event.startDate.month &&
        end.day == event.startDate.day;
    final timeText = !hasTime
        ? eventTypeDisplayName(l10n, typeConfig)
        : showRange
        ? '${dateFormat.format(event.startDate)} – ${dateFormat.format(end)}'
        : dateFormat.format(event.startDate);
    final configColor = typeConfig.color;

    return _CalendarRowCard(
      tint: configColor.withValues(alpha: 0.08),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              color: configColor.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          if (typeConfig.useIcon)
            Icon(
              typeConfig.resolvedIcon,
              size: 16,
              color: configColor.withValues(alpha: 0.8),
            )
          else
            Text(typeConfig.icon, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      timeText,
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.textTertiary,
                      ),
                    ),
                    if (event.location.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.location_on_outlined,
                        size: 10,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          event.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _ProjectQuickCreateDialog extends StatefulWidget {
  const _ProjectQuickCreateDialog({required this.deadline});

  final DateTime deadline;

  @override
  State<_ProjectQuickCreateDialog> createState() =>
      _ProjectQuickCreateDialogState();
}

class _ProjectQuickCreateDialogState extends State<_ProjectQuickCreateDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final df = DateFormat('d MMM', l10n.localeName);
    void submit() {
      final text = _controller.text.trim();
      if (text.isNotEmpty) Navigator.pop(context, text);
    }

    return AlertDialog(
      backgroundColor: colors.card,
      title: Text(l10n.createProject),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(hintText: l10n.project),
          ),
          const SizedBox(height: 8),
          Text(
            '${l10n.projectDeadline}: ${df.format(widget.deadline)} 23:59',
            style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: submit, child: Text(l10n.createProject)),
      ],
    );
  }
}

class _CreateOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CreateOptionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthCellData {
  const _MonthCellData({
    this.events = const <Event>[],
    this.tasks = const <Task>[],
    this.projects = const <Project>[],
    this.holidayName,
  });

  final List<Event> events;
  final List<Task> tasks;
  final List<Project> projects;
  final String? holidayName;

  /// One micro-chip per active category; each chip shows the real count.
  int get indicatorCount =>
      (tasks.isNotEmpty ? 1 : 0) +
      (events.isNotEmpty ? 1 : 0) +
      (projects.isNotEmpty ? 1 : 0);
}

class _AgendaGroup {
  const _AgendaGroup({required this.day, required this.items});

  final DateTime day;
  final List<_AgendaItem> items;
}

class _AgendaItem {
  _AgendaItem({this.event, this.task, this.project});

  final Event? event;
  final Task? task;
  final Project? project;
}

int _agendaItemMinutes(_AgendaItem item) {
  final event = item.event;
  if (event != null) {
    return event.allDay
        ? -1
        : event.startDate.hour * 60 + event.startDate.minute;
  }
  final task = item.task;
  if (task != null) {
    final due = task.dueDate!;
    return task.isDateOnlyDue ? -1 : due.hour * 60 + due.minute;
  }
  return -1;
}

int _agendaItemKindOrder(_AgendaItem item) {
  if (item.event != null) return 0;
  if (item.task != null) return 1;
  return 2;
}

int _compareAgendaItems(_AgendaItem a, _AgendaItem b) {
  final minuteCompare = _agendaItemMinutes(a).compareTo(_agendaItemMinutes(b));
  if (minuteCompare != 0) return minuteCompare;
  final kindCompare = _agendaItemKindOrder(
    a,
  ).compareTo(_agendaItemKindOrder(b));
  if (kindCompare != 0) return kindCompare;
  final aEvent = a.event;
  final bEvent = b.event;
  if (aEvent != null && bEvent != null) {
    return compareEventsOnDay(aEvent, bEvent);
  }
  final aTitle = aEvent?.title ?? a.task?.title ?? a.project!.title;
  final bTitle = bEvent?.title ?? b.task?.title ?? b.project!.title;
  final titleCompare = aTitle.toLowerCase().compareTo(bTitle.toLowerCase());
  if (titleCompare != 0) return titleCompare;
  return (aEvent?.id ?? a.task?.id ?? a.project!.id).compareTo(
    bEvent?.id ?? b.task?.id ?? b.project!.id,
  );
}
