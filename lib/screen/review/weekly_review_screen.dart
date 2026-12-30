// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../models/event_type_config.dart';
import '../../models/goal.dart';
import '../../models/project.dart';
import '../../models/task.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/pagination_bar.dart';
import '../../widgets/selection_header.dart';
import '../../providers/events_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/app_chrome.dart';

/// A focused weekly check-in: what is overdue, what is coming, which projects
/// need a next step, how the goals and events look. It is read-only except for
/// the "take action" bulk edits on the two task sections, and links back to
/// the module where each item can be edited individually.
class WeeklyReviewScreen extends StatefulWidget {
  const WeeklyReviewScreen({super.key});

  @override
  State<WeeklyReviewScreen> createState() => _WeeklyReviewScreenState();
}

class _WeeklyReviewScreenState extends State<WeeklyReviewScreen> {
  final _selectedTaskIds = <String>{};
  final _selectedProjectIds = <String>{};
  final _selectedEventIds = <String>{};
  bool _overdueAscending = true;
  bool _dueAscending = true;

  int get _selectionCount =>
      _selectedTaskIds.length + _selectedProjectIds.length + _selectedEventIds.length;
  bool get _selecting => _selectionCount > 0;

  void _clearSelection() {
    setState(() {
      _selectedTaskIds.clear();
      _selectedProjectIds.clear();
      _selectedEventIds.clear();
    });
  }

  bool _isSelected(String kind, String id) => switch (kind) {
    'task' => _selectedTaskIds.contains(id),
    'project' => _selectedProjectIds.contains(id),
    'event' => _selectedEventIds.contains(id),
    _ => false,
  };

  void _toggleSelection(String kind, String id) {
    final set = switch (kind) {
      'task' => _selectedTaskIds,
      'project' => _selectedProjectIds,
      'event' => _selectedEventIds,
      _ => <String>{},
    };
    setState(() {
      if (!set.remove(id)) set.add(id);
    });
  }

  void _startSelection(String kind, String id) {
    HapticHelper.medium();
    setState(() {
      _selectedTaskIds.clear();
      _selectedProjectIds.clear();
      _selectedEventIds.clear();
      _toggleSelectionNoNotify(kind, id);
    });
  }

  void _toggleSelectionNoNotify(String kind, String id) {
    switch (kind) {
      case 'task':
        _selectedTaskIds.add(id);
      case 'project':
        _selectedProjectIds.add(id);
      case 'event':
        _selectedEventIds.add(id);
    }
  }

  void _onRowTap(String kind, String id, VoidCallback open) {
    if (_selecting) {
      _toggleSelection(kind, id);
    } else {
      open();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final tasksProv = context.watch<TasksProvider>();
    final projectsProv = context.watch<ProjectsProvider>();
    final goalsProv = context.watch<GoalsProvider>();
    final eventsProv = context.watch<EventsProvider>();
    final settings = context.watch<SettingsProvider>();

    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final weekStart = startOfWeek(today, weekStart: settings.weekStart);
    final weekEnd = addCalendarDays(weekStart, 6);
    final nextWeekEnd = addCalendarDays(weekStart, 7);

    final overdue = List<Task>.from(tasksProv.overdueTasks)
      ..sort((a, b) => _overdueAscending
          ? (a.dueDate ?? DateTime.now()).compareTo(b.dueDate ?? DateTime.now())
          : (b.dueDate ?? DateTime.now()).compareTo(a.dueDate ?? DateTime.now()));
    final dueThisWeek = tasksProv.tasks.where((task) {
      if (task.isDeleted || task.dueDate == null) return false;
      if (task.status == TaskStatus.completed ||
          task.status == TaskStatus.cancelled) {
        return false;
      }
      final due = DateTime(
        task.dueDate!.year,
        task.dueDate!.month,
        task.dueDate!.day,
      );
      return !due.isBefore(todayStart) && due.isBefore(nextWeekEnd);
    }).toList()..sort((a, b) => _dueAscending
        ? a.dueDate!.compareTo(b.dueDate!)
        : b.dueDate!.compareTo(a.dueDate!));
    final activeProjects = projectsProv.activeProjects;
    final projectsWithoutNextAction = activeProjects.where((project) {
      final projectTasks = tasksProv.getTasksByProject(project.id);
      return !projectTasks.any(
        (task) =>
            !task.isDeleted &&
            task.status != TaskStatus.completed &&
            task.status != TaskStatus.cancelled,
      );
    }).toList();
    final goals =
        goalsProv.goals
            .where((goal) => !goal.isDeleted && goal.progress < 1)
            .toList()
          ..sort((a, b) => a.progress.compareTo(b.progress));
    final events = eventsProv.activeEvents.where((event) {
      final start = DateTime(
        event.startDate.year,
        event.startDate.month,
        event.startDate.day,
      );
      final end = event.endDate == null
          ? start
          : DateTime(
              event.endDate!.year,
              event.endDate!.month,
              event.endDate!.day,
            );
      return !end.isBefore(weekStart) && !start.isAfter(weekEnd);
    }).toList()..sort((a, b) => a.startDate.compareTo(b.startDate));
    final completedThisWeek = tasksProv.tasks.where((task) {
      if (task.isDeleted || task.status != TaskStatus.completed) return false;
      final updated = DateTime(
        task.updatedAt.year,
        task.updatedAt.month,
        task.updatedAt.day,
      );
      return !updated.isBefore(weekStart) && !updated.isAfter(weekEnd);
    }).length;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(
        title: Text(l10n.weeklyReviewTitle),
        actions: [
          IconButton(
            tooltip: l10n.weeklyReviewTitle,
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: colors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  l10n.weeklyReviewTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                content: Text(
                  l10n.weeklyReviewSubtitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: colors.textSecondary,
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.close),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SelectionScaffold(
        count: _selectionCount,
        onClear: _clearSelection,
        actions: [
          SelectionAction(
            icon: Icons.task_alt_rounded,
            label: l10n.weeklyReviewTakeAction,
            primary: true,
            onPressed: () {
              final selectedTasks = tasksProv.tasks
                  .where((task) => _selectedTaskIds.contains(task.id))
                  .toList();
              final selectedProjects = projectsProv.activeProjects
                  .where((project) => _selectedProjectIds.contains(project.id))
                  .toList();
              final selectedEvents = eventsProv.activeEvents
                  .where((event) => _selectedEventIds.contains(event.id))
                  .toList();
              unawaited(_showSelectionActionSheet(
                context,
                selectedTasks,
                selectedProjects,
                selectedEvents,
              ));
            },
          ),
        ],
        child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            _ReviewHeader(
              weekLabel:
                  '${FormatPrefs.formatDate(weekStart)} – ${FormatPrefs.formatDate(weekEnd)}',
              overdueCount: overdue.length,
              dueThisWeekCount: dueThisWeek.length,
              activeProjectsCount: activeProjects.length,
              completedThisWeek: completedThisWeek,
            ),
            const SizedBox(height: 18),
            _ReviewSection(
              icon: Icons.pending_actions_rounded,
              title: l10n.weeklyReviewOverdue,
              itemCount: overdue.length,
              sortAscending: _overdueAscending,
              onToggleSort: () =>
                  setState(() => _overdueAscending = !_overdueAscending),
              actionLabel: overdue.isEmpty ? null : l10n.weeklyReviewTakeAction,
              onAction: () => _showTakeActionDialog(
                context,
                tasksProv,
                overdue,
                l10n.weeklyReviewOverdue,
              ),
              empty: _ReviewEmpty(text: l10n.weeklyReviewNoOverdue),
              itemsBuilder: (start, end) => Column(
                      children: [
                        for (final task in overdue.sublist(start, end))
                          _ReviewTaskTile(
                            task: task,
                            selected: _isSelected('task', task.id),
                            selectionMode: _selecting,
                            onLongPress: () => _startSelection('task', task.id),
                            onTap: () => _onRowTap('task', task.id, () =>
                              Navigator.pushNamed(
                                context,
                                AppRoutes.taskDetail,
                                arguments: task.id,
                              ),
                            ),
                          ),
                      ],
            ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.event_available_rounded,
              title: l10n.weeklyReviewDueThisWeek,
              itemCount: dueThisWeek.length,
              sortAscending: _dueAscending,
              onToggleSort: () =>
                  setState(() => _dueAscending = !_dueAscending),
              actionLabel:
                  dueThisWeek.isEmpty ? null : l10n.weeklyReviewTakeAction,
              onAction: () => _showTakeActionDialog(
                context,
                tasksProv,
                dueThisWeek,
                l10n.weeklyReviewDueThisWeek,
              ),
              empty: _ReviewEmpty(text: l10n.weeklyReviewNoDueThisWeek),
              itemsBuilder: (start, end) => Column(
                      children: [
                        for (final task in dueThisWeek.sublist(start, end))
                          _ReviewTaskTile(
                            task: task,
                            showDueDate: true,
                            selected: _isSelected('task', task.id),
                            selectionMode: _selecting,
                            onLongPress: () => _startSelection('task', task.id),
                            onTap: () => _onRowTap('task', task.id, () =>
                              Navigator.pushNamed(
                                context,
                                AppRoutes.taskDetail,
                                arguments: task.id,
                              ),
                            ),
                          ),
                      ],
            ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.folder_open_outlined,
              title: l10n.weeklyReviewProjects,
              itemCount: activeProjects.length,
              actionLabel: activeProjects.isEmpty
                  ? null
                  : l10n.weeklyReviewManage,
              onAction: () => AppNavigation.openTab(context, 'projects'),
              empty: _ReviewEmpty(text: l10n.weeklyReviewNoProjects),
              headerExtra: projectsWithoutNextAction.isEmpty
                  ? null
                  : SystemMessageCard(
                      type: NotificationType.warning,
                      title: '',
                      message: l10n.weeklyReviewProjectsWithoutNext(
                        projectsWithoutNextAction.length,
                      ),
                    ),
              itemsBuilder: (start, end) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final project in activeProjects.sublist(start, end))
                          _ReviewProjectTile(
                            project: project,
                            selected: _isSelected('project', project.id),
                            selectionMode: _selecting,
                            onLongPress: () =>
                                _startSelection('project', project.id),
                            onTap: () => _onRowTap('project', project.id, () =>
                              Navigator.pushNamed(
                                context,
                                AppRoutes.projectDetail,
                                arguments: project.id,
                              ),
                            ),
                          ),
                      ],
            ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.track_changes_rounded,
              title: l10n.weeklyReviewGoals,
              itemCount: goals.length,
              actionLabel: goals.isEmpty ? null : l10n.weeklyReviewManage,
              onAction: () => AppNavigation.openTab(context, 'goals'),
              empty: _ReviewEmpty(text: l10n.weeklyReviewNoGoals),
              itemsBuilder: (start, end) => Column(
                      children: [
                        for (final goal in goals.sublist(start, end))
                          _ReviewGoalTile(
                            goal: goal,
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.goalDetail,
                              arguments: goal.id,
                            ),
                          ),
                      ],
            ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.calendar_month_rounded,
              title: l10n.weeklyReviewEvents,
              itemCount: events.length,
              actionLabel: events.isEmpty ? null : l10n.weeklyReviewManage,
              onAction: () => AppNavigation.openTab(context, 'calendar'),
              empty: _ReviewEmpty(text: l10n.weeklyReviewNoEvents),
              itemsBuilder: (start, end) => Column(
                      children: [
                        for (final event in events.sublist(start, end))
                          _ReviewEventTile(
                            event: event,
                            selected: _isSelected('event', event.id),
                            selectionMode: _selecting,
                            onLongPress: () =>
                                _startSelection('event', event.id),
                            onTap: () => _onRowTap('event', event.id, () =>
                              Navigator.pushNamed(
                                context,
                                AppRoutes.eventDetail,
                                arguments: event.id,
                              ),
                            ),
                          ),
                      ],
            ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Future<void> _showSelectionActionSheet(
    BuildContext context,
    List<Task> tasks,
    List<Project> projects,
    List<Event> events,
  ) async {
    final allowedChoices = tasks.isEmpty
        ? const <String>{'postpone', 'close'}
        : (projects.isEmpty && events.isEmpty)
            ? const <String>{'postpone', 'complete', 'tomorrow', 'close'}
            : const <String>{'postpone', 'close'};
    await _showBulkActionSheet(
      context: context,
      title: AppLocalizations.of(context).weeklyReviewTakeAction,
      itemTitles: [
        ...tasks.map((t) => t.title),
        ...projects.map((p) => p.title),
        ...events.map((e) => e.title),
      ],
      allowedChoices: allowedChoices,
      message: AppLocalizations.of(context).weeklyReviewSelectionActionMessage(
        tasks.length + projects.length + events.length,
      ),
      tasks: tasks,
      projects: projects,
      events: events,
    );
    if (mounted) _clearSelection();
  }

  Future<void> _showTakeActionDialog(
    BuildContext context,
    TasksProvider tasksProv,
    List<Task> tasks,
    String sectionTitle,
  ) {
    return _showBulkActionSheet(
      context: context,
      title: sectionTitle,
      itemTitles: tasks.map((t) => t.title).toList(),
      allowedChoices: const {'postpone', 'complete', 'tomorrow', 'close'},
      tasks: tasks,
    );
  }

  Future<void> _showBulkActionSheet({
    required BuildContext context,
    required String title,
    required List<String> itemTitles,
    required Set<String> allowedChoices,
    String? message,
    List<Task> tasks = const [],
    List<Project> projects = const [],
    List<Event> events = const [],
  }) async {
    final colors = BrainColors.of(context);
    final tasksProv = context.read<TasksProvider>();
    final projectsProv = context.read<ProjectsProvider>();
    final eventsProv = context.read<EventsProvider>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TakeActionSheet(
        sectionTitle: title,
        itemTitles: itemTitles,
        allowedChoices: allowedChoices,
        message: message,
      ),
    );
    if (choice == null) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final updates = <Future<Object?>>[];
    if (tasks.isNotEmpty) {
      updates.add(tasksProv.updateTasks(tasks.map((task) {
        final due = task.dueDate;
        return switch (choice) {
          'postpone' => task.copyWith(
            dueDate: (due ?? now).add(const Duration(days: 7)),
          ),
          'tomorrow' => task.copyWith(
            dueDate: DateTime(
              tomorrow.year,
              tomorrow.month,
              tomorrow.day,
              due?.hour ?? 0,
              due?.minute ?? 0,
            ),
          ),
          'complete' => task.copyWith(status: TaskStatus.completed),
          'close' => task.copyWith(status: TaskStatus.cancelled),
          _ => task,
        };
      }).toList()));
    }
    if (projects.isNotEmpty) {
      final provider = projectsProv;
      for (final project in projects) {
        updates.add(switch (choice) {
          'postpone' => provider.updateProject(
            project.copyWith(
              deadline: (project.deadline ?? now).add(const Duration(days: 7)),
            ),
          ),
          'close' => provider.updateProject(
            project.copyWith(status: ProjectStatus.abandoned),
          ),
          _ => Future<bool>.value(true),
        });
      }
    }
    if (events.isNotEmpty) {
      final provider = eventsProv;
      if (choice == 'close') {
        updates.add(provider.batchDelete(events.map((e) => e.id).toList()));
      } else if (choice == 'postpone') {
        for (final event in events) {
          final end = event.endDate;
          updates.add(provider.updateEvent(event.copyWith(
            startDate: event.startDate.add(const Duration(days: 7)),
            endDate: end == null ? null : end.add(const Duration(days: 7)),
          )));
        }
      }
    }
    await Future.wait(updates);
  }
}

class _TakeActionSheet extends StatefulWidget {
  const _TakeActionSheet({
    required this.itemTitles,
    required this.sectionTitle,
    required this.allowedChoices,
    this.message,
  });

  final List<String> itemTitles;
  final String sectionTitle;
  final Set<String> allowedChoices;
  final String? message;

  @override
  State<_TakeActionSheet> createState() => _TakeActionSheetState();
}

class _TakeActionSheetState extends State<_TakeActionSheet> {
  String _choice = 'postpone';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final options = <({String id, IconData icon, String label, Color? color})>[
      if (widget.allowedChoices.contains('postpone'))
      (
        id: 'postpone',
        icon: Icons.event_repeat_rounded,
        label: l10n.weeklyReviewActionPostpone,
        color: null,
      ),
      if (widget.allowedChoices.contains('complete'))
      (
        id: 'complete',
        icon: Icons.check_circle_outline_rounded,
        label: l10n.weeklyReviewActionComplete,
        color: null,
      ),
      if (widget.allowedChoices.contains('tomorrow'))
      (
        id: 'tomorrow',
        icon: Icons.schedule_rounded,
        label: l10n.weeklyReviewActionTomorrow,
        color: null,
      ),
      if (widget.allowedChoices.contains('close'))
      (
        id: 'close',
        icon: Icons.cancel_outlined,
        label: l10n.weeklyReviewActionClose,
        color: colors.red,
      ),
    ];
    final selectedLabel =
        options.firstWhere((option) => option.id == _choice).label;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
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
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.red.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 24,
                      color: colors.red,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.sectionTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                widget.message ??
                    l10n.weeklyReviewActionMessage(widget.itemTitles.length),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final title in widget.itemTitles)
                      _ReviewItemTile(
                        leading: Icon(
                          Icons.error_outline_rounded,
                          size: 20,
                          color: colors.red,
                        ),
                        title: title,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < options.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          color: colors.border.withValues(alpha: 0.6),
                        ),
                      InkWell(
                        onTap: () => setState(() => _choice = options[i].id),
                        child: Container(
                          color: options[i].id == _choice
                              ? colors.accent.withValues(alpha: 0.12)
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                options[i].icon,
                                size: 21,
                                color: options[i].color ?? colors.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  options[i].label,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: options[i].color ??
                                        colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(color: colors.border),
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        l10n.cancel,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, _choice),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        selectedLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  final String weekLabel;
  final int overdueCount;
  final int dueThisWeekCount;
  final int activeProjectsCount;
  final int completedThisWeek;

  const _ReviewHeader({
    required this.weekLabel,
    required this.overdueCount,
    required this.dueThisWeekCount,
    required this.activeProjectsCount,
    required this.completedThisWeek,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.accent.withValues(alpha: 0.18),
            colors.blue.withValues(alpha: 0.07),
            colors.card,
          ],
          stops: const [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
        border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.event_repeat_rounded,
                  color: colors.accentText,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.weeklyReviewTitle,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      weekLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.weeklyReviewSubtitle,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryOverdue,
                  value: '$overdueCount',
                  color: overdueCount > 0 ? colors.red : colors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryDue,
                  value: '$dueThisWeekCount',
                  color: colors.accentText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryProjects,
                  value: '$activeProjectsCount',
                  color: colors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryCompleted,
                  value: '$completedThisWeek',
                  color: colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewSection extends StatefulWidget {
  const _ReviewSection({
    required this.icon,
    required this.title,
    required this.itemCount,
    required this.itemsBuilder,
    this.empty,
    this.headerExtra,
    this.actionLabel,
    this.onAction,
    this.sortAscending,
    this.onToggleSort,
  });

  final IconData icon;
  final String title;
  final int itemCount;
  final Widget Function(int start, int end) itemsBuilder;
  final Widget? empty;
  final Widget? headerExtra;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool? sortAscending;
  final VoidCallback? onToggleSort;

  @override
  State<_ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<_ReviewSection> {
  int _page = 0;
  int _pageSize = 5;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final totalPages = (widget.itemCount / _pageSize).ceil();
    final page = totalPages == 0 ? 0 : (_page >= totalPages ? totalPages - 1 : _page);
    final start = page * _pageSize;
    final end = (start + _pageSize).clamp(0, widget.itemCount);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.border.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(widget.icon, size: 18, color: colors.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (widget.itemCount > 0) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${widget.itemCount}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.accentText,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.onToggleSort != null &&
                  widget.itemCount > 1 &&
                  widget.sortAscending != null)
                IconButton(
                  tooltip: widget.sortAscending!
                      ? AppLocalizations.of(context).weeklyReviewSortNewestFirst
                      : AppLocalizations.of(context).weeklyReviewSortOldestFirst,
                  onPressed: widget.onToggleSort,
                  icon: Icon(
                    widget.sortAscending!
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 17,
                    color: colors.textSecondary,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 32,
                  ),
                ),
              if (widget.actionLabel != null && widget.onAction != null)
                TextButton(
                  onPressed: widget.onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accentText,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text('${widget.actionLabel} →'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (widget.headerExtra != null) ...[
            const SizedBox(height: 8),
            widget.headerExtra!,
          ],
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: widget.itemCount == 0
                ? (widget.empty ?? const SizedBox.shrink())
                : widget.itemsBuilder(start, end),
          ),
          if (widget.itemCount > 0)
            PaginationControls(
              currentPage: page,
              totalPages: totalPages,
              totalItems: widget.itemCount,
              pageSize: _pageSize,
              onPageChanged: (next) => setState(() => _page = next),
              onPageSizeChanged: (size) => setState(() {
                _pageSize = size;
                _page = 0;
              }),
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 2),
            ),
        ],
      ),
    );
  }
}

class _ReviewEmpty extends StatelessWidget {
  final String text;

  const _ReviewEmpty({required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 17,
            color: colors.green,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTaskTile extends StatelessWidget {
  final Task task;
  final bool showDueDate;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ReviewTaskTile({
    required this.task,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
    required this.selectionMode,
    this.showDueDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final overdue = task.isOverdue;
    final due = task.dueDate;
    final daysLate = due == null
        ? 0
        : DateTime.now().difference(DateTime(due.year, due.month, due.day)).inDays;
    final isToday = due != null &&
        due.year == DateTime.now().year &&
        due.month == DateTime.now().month &&
        due.day == DateTime.now().day;

    return _ReviewItemTile(
      selected: selected,
      selectionMode: selectionMode,
      onLongPress: onLongPress,
      leading: Icon(
        overdue ? Icons.alarm_rounded : Icons.hourglass_bottom_rounded,
        size: 18,
        color: overdue ? colors.red : colors.orange,
      ),
      title: task.title,
      chip: overdue
          ? _ReviewChip(
              label: daysLate <= 1
                  ? l10n.weeklyReviewOverdueYesterday
                  : l10n.weeklyReviewOverdueDays(daysLate),
              color: colors.red,
            )
          : showDueDate && due != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      FormatPrefs.formatDate(due),
                      style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      const Text('·'),
                      const SizedBox(width: 6),
                      _ReviewChip(label: l10n.today, color: colors.yellow),
                    ],
                  ],
                )
              : null,
      onTap: onTap,
    );
  }
}

class _ReviewChip extends StatelessWidget {
  final String label;
  final Color color;

  const _ReviewChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ReviewProjectTile extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ReviewProjectTile({
    required this.project,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
    required this.selectionMode,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ReviewItemTile(
      selected: selected,
      selectionMode: selectionMode,
      onLongPress: onLongPress,
      leading: Text(project.emoji, style: const TextStyle(fontSize: 18)),
      title: project.title,
      subtitle: project.deadline == null
          ? l10n.weeklyReviewProjectNoDeadline
          : FormatPrefs.formatDate(project.deadline!),
      onTap: onTap,
    );
  }
}

class _ReviewGoalTile extends StatelessWidget {
  final Goal goal;
  final VoidCallback onTap;

  const _ReviewGoalTile({required this.goal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return _ReviewItemTile(
      leading: const SizedBox.shrink(),
      title: goal.title,
      bottom: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: goal.progress,
          minHeight: 5,
          backgroundColor: colors.border,
          valueColor: AlwaysStoppedAnimation<Color>(Color(goal.colorValue)),
        ),
      ),
      trailing: Text(
        '${(goal.progress * 100).round()}%',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _ReviewEventTile extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ReviewEventTile({
    required this.event,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
    required this.selectionMode,
  });

  @override
  Widget build(BuildContext context) {
    return _ReviewItemTile(
      selected: selected,
      selectionMode: selectionMode,
      onLongPress: onLongPress,
      leading: Icon(
        EventTypeConfig.fromBuiltIn(event.eventType).resolvedIcon,
        size: 18,
      ),
      title: event.title,
      subtitle: FormatPrefs.formatDate(event.startDate),
      onTap: onTap,
    );
  }
}

class _ReviewItemTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? chip;
  final Widget? bottom;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ReviewItemTile({
    required this.leading,
    required this.title,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
    this.subtitle,
    this.chip,
    this.bottom,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            if (selectionMode)
              Icon(
                selected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 20,
                color: selected ? colors.accentText : colors.textTertiary,
              )
            else
              leading,
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (chip != null) ...[
                        const SizedBox(width: 8),
                        chip!,
                      ],
                    ],
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: colors.textTertiary,
                      ),
                    ),
                  if (bottom != null) ...[const SizedBox(height: 5), bottom!],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 10),
              trailing!,
            ] else
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
          ],
        ),
      ),
    );
  }
}
