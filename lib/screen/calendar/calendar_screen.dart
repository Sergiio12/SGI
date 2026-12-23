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
import '../../widgets/pagination_bar.dart';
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

class _CalendarScreenState extends State<CalendarScreen>
    with TickerProviderStateMixin {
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
  int _currentPage = 0;
  int _pageSize = 20;
  int _todayTick = 0;
  _CalendarViewMode _viewMode = _CalendarViewMode.month;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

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
        _currentPage = 0;
      });
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _typeFilters = {};
      _startDateFilter = null;
      _endDateFilter = null;
      _favoritesOnly = false;
      _currentPage = 0;
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _enterSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<Event> events) {
    setState(() {
      final all =
          events.isNotEmpty &&
          events.every((event) => _selectedIds.contains(event.id));
      if (all) {
        _selectedIds.removeAll(events.map((event) => event.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(events.map((event) => event.id));
      }
    });
  }

  Future<void> _deleteSelectedEvents() async {
    final l10n = AppLocalizations.of(context);
    final provider = context.read<EventsProvider>();
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final ids = _selectedIds.toList();
    final deleted = await provider.batchDelete(ids);
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.eventDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final id in ids) {
          provider.restoreEvent(id);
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
      _currentPage = 0;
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
      _currentPage = 0;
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
      _currentPage = 0;
    });
  }

  void _goToToday() {
    final now = _today;
    setState(() {
      _currentMonth = DateTime(now.year, now.month, 1);
      _selectedDay = now;
      _currentPage = 0;
      _todayTick++;
    });
  }

  void _setViewMode(_CalendarViewMode mode) {
    if (mode == _viewMode) return;
    HapticHelper.selection();
    setState(() {
      _viewMode = mode;
      _selectionMode = false;
      _selectedIds.clear();
      if (_selectedDay != null) {
        _currentMonth = DateTime(_selectedDay!.year, _selectedDay!.month, 1);
      }
      _currentPage = 0;
    });
  }

  void _onGridSelectDate(DateTime day) {
    HapticHelper.selection();
    final normalized = _dateOnly(day);
    setState(() {
      _selectedDay = normalized;
      _currentMonth = DateTime(normalized.year, normalized.month, 1);
      _currentPage = 0;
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
        : DateTime(
            day.year,
            day.month,
            day.day,
            endTime.hour,
            endTime.minute,
          );
    if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
    unawaited(
      showCalendarQuickCreateSheet(context, start: start, end: end),
    );
  }

  Future<void> _openNewTask(BuildContext context, DateTime date) async {
    final result = await QuickCaptureSheet.show(
      context,
      initialDueDate: _dateOnly(date),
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

    final selectableEvents = _filteredEvents(eventsProv);
    final allEventsSelected =
        selectableEvents.isNotEmpty &&
        selectableEvents.every((event) => _selectedIds.contains(event.id));
    final isMonth = _viewMode == _CalendarViewMode.month;
    final isPageScroll = isMonth || _viewMode == _CalendarViewMode.agenda;
    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SelectionScaffold(
        count: _selectedIds.length,
        onClear: _exitSelectionMode,
        allSelected: allEventsSelected,
        onSelectAll: selectableEvents.isEmpty
            ? null
            : () => _toggleSelectAll(selectableEvents),
        actions: [
          SelectionAction(
            icon: Icons.delete_outline,
            label: AppLocalizations.of(context).delete,
            color: colors.red,
            onPressed: _deleteSelectedEvents,
          ),
        ],
        child: CollectionTopLayout(
          tipScreenId: 'calendar',
          collapseMessagesOnScroll: isPageScroll,
          header: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSearchBar(),
              _buildCalendarVisibilityChips(),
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
                  // still reaches the inner CustomScrollView.
                  onHorizontalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity < -200) {
                      _movePeriod(1);
                    } else if (velocity > 200) {
                      _movePeriod(-1);
                    }
                  },
                  child: RefreshIndicator(
                    edgeOffset: topInset,
                    onRefresh: () =>
                        _refreshAll(tasksProv, projectsProv, eventsProv),
                    child: CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        SliverToBoxAdapter(child: SizedBox(height: topInset)),
                        SliverToBoxAdapter(
                          child: _buildCalendarGrid(
                            context,
                            tasksProv,
                            eventsProv,
                            projectsProv,
                            typeConfigsProv,
                            settingsProv,
                            holidayProv,
                          ),
                        ),
                        if (settingsProv.preferences.showHolidays)
                          SliverToBoxAdapter(
                            child: _buildHolidaysSection(
                              holidayProv,
                              _currentMonth,
                            ),
                          ),
                        SliverToBoxAdapter(
                          child: _buildSelectedDaySection(
                            context,
                            tasksProv,
                            projectsProv,
                            eventsProv,
                            typeConfigsProv,
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 90)),
                      ],
                    ),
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
        if (!task.isActive) continue;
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
        if (project.status != ProjectStatus.active) continue;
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
          if (!task.isActive) continue;
          final due = task.dueDate;
          if (due != null && _isSameDay(due, day)) {
            items.add(_AgendaItem(task: task));
          }
        }
      }
      if (showProjects) {
        for (final project in projectsProv.projects) {
          if (project.status != ProjectStatus.active) continue;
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
          selected: _selectedIds.contains(event.id),
          onLongPress: () => _enterSelection(event.id),
          onSelect: () => _toggleSelection(event.id),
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
        child: TaskCard(
          task: task,
          onTap: () =>
              Navigator.pushNamed(context, '/task', arguments: task.id),
          onToggle: () => tasksProv.toggleTaskStatus(task.id),
        ),
      );
    }
    final project = item.project!;
    return _ItemTile(
      icon: Icons.folder_open_rounded,
      title: project.title,
      subtitle: l10n.project,
      color: colors.orange,
      onTap: () =>
          Navigator.pushNamed(context, '/project', arguments: project.id),
    );
  }

  Widget _buildCalendarVisibilityChips() {
    final settings = context.watch<SettingsProvider>();
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    Widget chip(String label, bool value, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: FilterChip(
          label: Text(label, style: const TextStyle(fontSize: 12)),
          selected: value,
          onSelected: (_) => onTap(),
          selectedColor: colors.accent.withValues(alpha: 0.2),
          checkmarkColor: colors.accent,
          backgroundColor: colors.card,
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          chip(
            l10n.holidays,
            settings.preferences.showHolidays,
            () => settings.setShowHolidays(!settings.preferences.showHolidays),
          ),
          chip(
            l10n.tasks,
            settings.preferences.showTasksInCalendar,
            () => settings.setShowTasksInCalendar(
              !settings.preferences.showTasksInCalendar,
            ),
          ),
          chip(
            l10n.projects,
            settings.preferences.showProjectsInCalendar,
            () => settings.setShowProjectsInCalendar(
              !settings.preferences.showProjectsInCalendar,
            ),
          ),
        ],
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
    EventTypeConfigsProvider typeConfigsProv,
    SettingsProvider settingsProv,
    HolidayProvider holidayProv,
  ) {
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
    final visibleEvents = _hasActiveFilters
        ? _filteredEvents(eventsProv)
        : eventsProv.activeEvents;
    final showTasks = settingsProv.preferences.showTasksInCalendar;
    final showProjects = settingsProv.preferences.showProjectsInCalendar;
    final showHolidays = settingsProv.preferences.showHolidays;
    final langCode = settingsProv.preferences.languageCode;
    final holidayColor = Color(settingsProv.preferences.holidayColorValue);
    final selectedKey = _selectedDay == null ? null : _dateOnly(_selectedDay!);
    final cells = <DateTime, _MonthCellData>{};

    for (var index = 0; index < totalCells; index++) {
      final date = _dateOnly(addCalendarDays(gridStart, index));
      final dayEvents =
          visibleEvents.where((event) => event.occursOn(date)).toList()
            ..sort(compareEventsOnDay);
      final taskCount = showTasks
          ? tasksProv.tasks.where((task) {
              if (!task.isActive) return false;
              final due = task.dueDate;
              return due != null && _isSameDay(due, date);
            }).length
          : 0;
      final projectCount = showProjects
          ? projectsProv.projects.where((project) {
              if (project.status != ProjectStatus.active) return false;
              final deadline = project.deadline;
              return deadline != null && _isSameDay(deadline, date);
            }).length
          : 0;
      String? holidayName;
      if (showHolidays && holidayProv.isHoliday(date)) {
        final name = holidayProv.holidayName(date, languageCode: langCode);
        if (name != null && name.isNotEmpty) holidayName = name;
      }
      cells[date] = _MonthCellData(
        events: dayEvents,
        taskCount: taskCount,
        projectCount: projectCount,
        holidayName: holidayName,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: List.generate(numRows, (row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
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
                    typeConfigsProv,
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
    );
  }

  Widget _buildMonthCell(
    BuildContext context,
    DateTime date,
    _MonthCellData data,
    EventTypeConfigsProvider typeConfigsProv, {
    required bool isCurrentMonth,
    required bool isToday,
    required bool isSelected,
    required bool isWeekend,
    required Color holidayColor,
  }) {
    final colors = BrainColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weekendBg = isDark
        ? const Color(0xFF1E1A18)
        : const Color(0xFFFFF5F0);
    final weekendBorder = isDark
        ? const Color(0xFF2A2218)
        : const Color(0xFFF5E4D8);
    final l10n = AppLocalizations.of(context);
    final holidayName = data.holidayName;
    final semanticsLabel = [
      _weekdayDate(context, date),
      ?holidayName,
      if (data.taskCount > 0) l10n.labelWithCount(l10n.tasks, data.taskCount),
      if (data.projectCount > 0)
        l10n.labelWithCount(l10n.projects, data.projectCount),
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
        _currentPage = 0;
      });
    }

    void createOnDay() {
      HapticHelper.medium();
      if (!isCurrentMonth) {
        setState(() {
          _selectedDay = date;
          _currentMonth = DateTime(date.year, date.month, 1);
          _currentPage = 0;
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
          height: 64,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.accent.withValues(alpha: 0.24),
                      colors.accent.withValues(alpha: 0.09),
                    ],
                  )
                : null,
            color: isSelected
                ? null
                : isToday
                ? colors.accent.withValues(alpha: 0.1)
                : isWeekend
                ? weekendBg
                : colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? colors.accent
                  : isToday
                  ? colors.accent.withValues(alpha: 0.45)
                  : isWeekend
                  ? weekendBorder
                  : colors.border,
              width: isSelected || isToday ? 1.8 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.16),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Opacity(
            opacity: isCurrentMonth ? 1 : 0.4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 78;
                  return MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.0,
                    child: Column(
                      children: [
                        const SizedBox(height: 4),
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isToday ? colors.accent : Colors.transparent,
                            shape: BoxShape.circle,
                            border: isSelected && !isToday
                                ? Border.all(color: colors.accent, width: 1.5)
                                : null,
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
                                    : holidayName != null
                                    ? holidayColor
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Expanded(
                          child: data.events.isEmpty
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: wide
                                      ? _buildWideMonthEvents(
                                          context,
                                          data.events,
                                          typeConfigsProv,
                                        )
                                      : _buildMonthEventDots(
                                          data.events,
                                          typeConfigsProv,
                                        ),
                                ),
                        ),
                        SizedBox(
                          height: 5,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (data.taskCount > 0)
                                Container(
                                  width: 4.5,
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: colors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              if (data.taskCount > 0 && data.projectCount > 0)
                                const SizedBox(width: 3),
                              if (data.projectCount > 0)
                                Container(
                                  width: 4.5,
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: colors.orange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],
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

  Widget _buildWideMonthEvents(
    BuildContext context,
    List<Event> events,
    EventTypeConfigsProvider typeConfigsProv,
  ) {
    final colors = BrainColors.of(context);
    const visibleCount = 2;
    final visible = events.take(visibleCount).toList();
    final overflow = events.length - visible.length;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final event in visible)
          Container(
            height: 11,
            margin: const EdgeInsets.only(bottom: 1),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: typeConfigsProv
                  .getConfigForEventType(event.eventType)
                  .color
                  .withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Row(
              children: [
                Container(
                  width: 2,
                  height: 7,
                  decoration: BoxDecoration(
                    color: typeConfigsProv
                        .getConfigForEventType(event.eventType)
                        .color,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 8,
                      height: 1.0,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (overflow > 0)
          Text(
            '+$overflow',
            maxLines: 1,
            style: TextStyle(
              fontSize: 7.5,
              fontWeight: FontWeight.w600,
              color: colors.textTertiary,
            ),
          ),
      ],
    );
  }

  Widget _buildMonthEventDots(
    List<Event> events,
    EventTypeConfigsProvider typeConfigsProv,
  ) {
    final colors = BrainColors.of(context);
    const visibleCount = 4;
    final visible = events.take(visibleCount).toList();
    final overflow = events.length - visible.length;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2.5,
      runSpacing: 2.5,
      children: [
        for (final event in visible)
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(
              color: typeConfigsProv
                  .getConfigForEventType(event.eventType)
                  .color,
              shape: BoxShape.circle,
            ),
          ),
        if (overflow > 0)
          Text(
            '+$overflow',
            style: TextStyle(
              fontSize: 7.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: colors.textTertiary,
            ),
          ),
      ],
    );
  }

  Widget _buildHolidaysSection(HolidayProvider holidayProv, DateTime month) {
    final colors = BrainColors.of(context);
    final settingsProv = context.watch<SettingsProvider>();
    final holidayColor = Color(settingsProv.preferences.holidayColorValue);
    final langCode = settingsProv.preferences.languageCode;
    final monthHolidays = holidayProv.holidays.where((h) {
      return h.date.year == month.year && h.date.month == month.month;
    }).toList()..sort((a, b) => a.date.compareTo(b.date));

    if (monthHolidays.isEmpty) return const SizedBox.shrink();

    final df = _dayMonth();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: holidayColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  Icons.celebration_rounded,
                  size: 12,
                  color: holidayColor,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).labelWithCount(
                  AppLocalizations.of(context).holidays,
                  monthHolidays.length,
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: holidayColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...monthHolidays.map(
            (h) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: colors.card,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: holidayColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          df.format(h.date),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: holidayColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          (langCode == 'en' || h.localName.isEmpty)
                              ? h.name
                              : h.localName,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDaySection(
    BuildContext context,
    TasksProvider tasksProv,
    ProjectsProvider projectsProv,
    EventsProvider eventsProv,
    EventTypeConfigsProvider typeConfigsProv,
  ) {
    if (_selectedDay == null) return const SizedBox.shrink();

    // Events load in the background after the splash: an empty day would look
    // like a day without anything planned.
    if (!eventsProv.isLoaded) {
      if (eventsProv.loadFailed) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: LoadErrorView(
            compact: true,
            onRetry: () => eventsProv.loadEvents(),
          ),
        );
      }
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SkeletonList(itemCount: 2, itemHeight: 64),
      );
    }

    final showTasks = context.select<SettingsProvider, bool>(
      (s) => s.preferences.showTasksInCalendar,
    );
    final dayTasks = showTasks
        ? tasksProv.tasks.where((t) {
            if (!t.isActive) return false;
            final d = t.dueDate;
            if (d == null) return false;
            return d.year == _selectedDay!.year &&
                d.month == _selectedDay!.month &&
                d.day == _selectedDay!.day;
          }).toList()
        : <Task>[];
    dayTasks.sort((a, b) => b.priority.index.compareTo(a.priority.index));

    final showProjects = context.select<SettingsProvider, bool>(
      (s) => s.preferences.showProjectsInCalendar,
    );
    final dayProjects = showProjects
        ? projectsProv.projects.where((p) {
            if (p.status != ProjectStatus.active) return false;
            final d = p.deadline;
            if (d == null) return false;
            return d.year == _selectedDay!.year &&
                d.month == _selectedDay!.month &&
                d.day == _selectedDay!.day;
          }).toList()
        : <Project>[];

    final dayEvents =
        (_hasActiveFilters
                ? _filteredEvents(
                    eventsProv,
                  ).where((e) => e.occursOn(_selectedDay!)).toList()
                : eventsProv.getEventsForDate(_selectedDay!))
            .toList()
          ..sort(compareEventsOnDay);

    final totalPages = _pageSize > 0
        ? (dayEvents.length / _pageSize).ceil().clamp(1, 9999)
        : 1;
    if (_currentPage >= totalPages) {
      _currentPage = (totalPages - 1).clamp(0, totalPages - 1);
    }
    final start = _currentPage * _pageSize;
    final end = (start + _pageSize).clamp(0, dayEvents.length);
    final pageEvents = start < dayEvents.length
        ? dayEvents.sublist(start, end)
        : <Event>[];

    final dateStr = _weekdayDate(context, _selectedDay!);
    final isToday =
        _selectedDay ==
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 16,
                color: isToday ? colors.accentText : colors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dateStr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isToday ? colors.accentText : colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: colors.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _showCreateOptions(context, _selectedDay!),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 15, color: colors.accent),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).newLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.accentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (dayEvents.isEmpty && dayTasks.isEmpty && dayProjects.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.event_busy_rounded,
                      size: 32,
                      color: colors.textTertiary.withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).noActivities,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppLocalizations.of(context).longPressToAdd,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              _openNewEvent(context, _selectedDay!),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: Text(AppLocalizations.of(context).newEvent),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              unawaited(_openNewTask(context, _selectedDay!)),
                          icon: const Icon(Icons.checklist_rounded, size: 18),
                          label: Text(AppLocalizations.of(context).createTask),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (dayEvents.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionLabel(
              icon: Icons.event_rounded,
              label: AppLocalizations.of(context).labelWithCount(
                AppLocalizations.of(context).events,
                dayEvents.length,
              ),
              color: colors.textPrimary,
            ),
            const SizedBox(height: 8),
            ...pageEvents.map(
              (event) => SelectableCard(
                selectionMode: _selectionMode,
                selected: _selectedIds.contains(event.id),
                onLongPress: () => _enterSelection(event.id),
                onSelect: () => _toggleSelection(event.id),
                child: _EventTile(
                  event: event,
                  typeConfig: typeConfigsProv.getConfigForEventType(
                    event.eventType,
                  ),
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/event',
                    arguments: event.id,
                  ),
                ),
              ),
            ),
            if (totalPages > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: PaginationControls(
                  currentPage: _currentPage,
                  totalPages: totalPages,
                  totalItems: dayEvents.length,
                  pageSize: _pageSize,
                  onPageChanged: (p) => setState(() => _currentPage = p),
                  onPageSizeChanged: (s) => setState(() {
                    _pageSize = s;
                    _currentPage = 0;
                  }),
                ),
              ),
          ],
          if (dayTasks.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionLabel(
              icon: Icons.checklist_rounded,
              label: AppLocalizations.of(context).labelWithCount(
                AppLocalizations.of(context).tasks,
                dayTasks.length,
              ),
              color: colors.blue,
            ),
            const SizedBox(height: 8),
            ...dayTasks.map(
              (task) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: TaskCard(
                  task: task,
                  onTap: () =>
                      Navigator.pushNamed(context, '/task', arguments: task.id),
                  onToggle: () => tasksProv.toggleTaskStatus(task.id),
                ),
              ),
            ),
          ],
          if (dayProjects.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionLabel(
              icon: Icons.folder_open_rounded,
              label: AppLocalizations.of(context).labelWithCount(
                AppLocalizations.of(context).projects,
                dayProjects.length,
              ),
              color: colors.orange,
            ),
            const SizedBox(height: 8),
            ...dayProjects.map(
              (project) => _ItemTile(
                icon: Icons.folder_open_rounded,
                title: project.title,
                subtitle: AppLocalizations.of(context).project,
                color: colors.orange,
                onTap: () => Navigator.pushNamed(
                  context,
                  '/project',
                  arguments: project.id,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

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
            ],
          ),
        ),
      ),
    );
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

    for (final type in _typeFilters) {
      chips.add(
        CollectionActiveFilterChip(
          label: type.labelOf(l10n),
          onRemove: () => setState(() {
            _typeFilters.remove(type);
            _currentPage = 0;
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
            _currentPage = 0;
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
            _currentPage = 0;
          }),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: CollectionActiveFilters(
        chips: chips,
        onClear: _clearFilters,
        clearLabel: l10n.clearFilters,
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
      _currentPage = 0;
    });
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SectionLabel({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 12, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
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
    this.taskCount = 0,
    this.projectCount = 0,
    this.holidayName,
  });

  final List<Event> events;
  final int taskCount;
  final int projectCount;
  final String? holidayName;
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
