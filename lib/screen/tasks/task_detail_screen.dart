// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/status_helpers.dart';
import '../../models/recurrence_rule.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../providers/tags_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/goals_provider.dart';
import '../../widgets/entity_gone_view.dart';
import '../../widgets/expandable_detail_section.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/task_project_selector.dart';
import '../../widgets/contextual_relations_panel.dart';
import '../../widgets/relation_field.dart';
import '../../widgets/save_status_badge.dart';

import 'widgets/task_form_card.dart';
import 'widgets/task_form_section.dart';
import 'widgets/task_form_field.dart';
import 'widgets/task_header_sliver.dart';
import 'widgets/task_tag_manager_sheet.dart';
import 'widgets/task_link_notes_sheet.dart';
import 'widgets/task_link_goals_sheet.dart';
import '../../widgets/task_color_picker_sheet.dart';
import '../../utils/app_pickers.dart';

class _TaskFormSnapshot {
  final String title;
  final String desc;
  final TaskPriority priority;
  final TaskStatus status;
  final bool isMilestone;
  final DateTime? dueDate;
  final bool dueHasTime;
  final String? projectId;
  final String estimatedHours;
  final String actualHours;
  final String reminder;
  final List<SubTask> subtasks;
  final List<String> linkedNoteIds;
  final List<String> linkedGoalIds;
  final List<String> selectedTags;
  final RecurrenceFrequency? recurrenceFrequency;
  final String recurrenceInterval;
  final int recurrenceEndCondition;
  final String recurrenceCount;
  final DateTime? recurrenceEndDate;
  final int? colorValue;

  const _TaskFormSnapshot({
    required this.title,
    required this.desc,
    required this.priority,
    required this.status,
    this.isMilestone = false,
    this.dueDate,
    this.dueHasTime = false,
    this.projectId,
    required this.estimatedHours,
    required this.actualHours,
    required this.reminder,
    required this.subtasks,
    required this.linkedNoteIds,
    required this.linkedGoalIds,
    required this.selectedTags,
    this.recurrenceFrequency,
    required this.recurrenceInterval,
    required this.recurrenceEndCondition,
    required this.recurrenceCount,
    this.recurrenceEndDate,
    this.colorValue,
  });

  static const empty = _TaskFormSnapshot(
    title: '',
    desc: '',
    priority: TaskPriority.medium,
    status: TaskStatus.pending,
    estimatedHours: '1',
    actualHours: '',
    reminder: '',
    subtasks: [],
    linkedNoteIds: [],
    linkedGoalIds: [],
    selectedTags: [],
    recurrenceInterval: '1',
    recurrenceEndCondition: 0,
    recurrenceCount: '',
  );

  @override
  bool operator ==(Object other) {
    if (other is! _TaskFormSnapshot) return false;
    return other.title == title &&
        other.desc == desc &&
        other.priority == priority &&
        other.status == status &&
        other.isMilestone == isMilestone &&
        other.dueDate == dueDate &&
        other.dueHasTime == dueHasTime &&
        other.projectId == projectId &&
        other.estimatedHours == estimatedHours &&
        other.actualHours == actualHours &&
        other.reminder == reminder &&
        _listEq(other.subtasks, subtasks) &&
        _listEq(other.linkedNoteIds, linkedNoteIds) &&
        _listEq(other.linkedGoalIds, linkedGoalIds) &&
        _listEq(other.selectedTags, selectedTags) &&
        other.recurrenceFrequency == recurrenceFrequency &&
        other.recurrenceInterval == recurrenceInterval &&
        other.recurrenceEndCondition == recurrenceEndCondition &&
        other.recurrenceCount == recurrenceCount &&
        other.recurrenceEndDate == recurrenceEndDate &&
        other.colorValue == colorValue;
  }

  @override
  int get hashCode => Object.hash(
    title,
    desc,
    priority,
    status,
    isMilestone,
    dueDate,
    dueHasTime,
    projectId,
    estimatedHours,
    actualHours,
    reminder,
    Object.hashAll(subtasks),
    Object.hashAll(linkedNoteIds),
    Object.hashAll(linkedGoalIds),
    Object.hashAll(selectedTags),
    recurrenceFrequency,
    recurrenceInterval,
    recurrenceEndCondition,
    recurrenceCount,
    recurrenceEndDate,
  );

  static bool _listEq<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class TaskDetailScreen extends StatefulWidget {
  final String taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _subtaskController = TextEditingController();
  final _estimatedHoursController = TextEditingController(text: '1');
  final _actualHoursController = TextEditingController();
  final _reminderController = TextEditingController();
  final _quickSubtaskController = TextEditingController();

  TaskPriority _priority = TaskPriority.medium;
  int? _colorValue;
  TaskStatus _status = TaskStatus.pending;
  bool _isMilestone = false;
  DateTime? _dueDate;
  bool _dueHasTime = false;
  String? _estimatedError;
  String? _actualError;
  String? _dueDateError;
  String? _projectId;
  String _projectSearchQuery = '';
  List<SubTask> _subtasks = [];
  List<String> _linkedNoteIds = [];
  List<String> _linkedGoalIds = [];
  List<String> _selectedTags = [];
  bool _showForm = false;
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();
  final GlobalKey _dueDateFieldKey = GlobalKey();
  final GlobalKey _estimatedFieldKey = GlobalKey();
  final GlobalKey _actualFieldKey = GlobalKey();

  RecurrenceFrequency? _recurrenceFrequency;
  List<int>? _recurrenceDaysOfWeek;
  int? _recurrenceDayOfMonth;
  final _recurrenceIntervalController = TextEditingController(text: '1');
  int _recurrenceEndCondition = 0;
  final _recurrenceCountController = TextEditingController();
  DateTime? _recurrenceEndDate;

  _TaskFormSnapshot _initialSnapshot = _TaskFormSnapshot.empty;
  bool _lastDirty = false;

  _TaskFormSnapshot get _currentSnapshot {
    return _TaskFormSnapshot(
      title: _titleController.text,
      desc: _descController.text,
      priority: _priority,
      status: _status,
      isMilestone: _isMilestone,
      dueDate: _dueDate,
      dueHasTime: _dueHasTime,
      projectId: _projectId,
      estimatedHours: _estimatedHoursController.text,
      actualHours: _actualHoursController.text,
      reminder: _reminderController.text,
      subtasks: List.of(_subtasks),
      linkedNoteIds: List.of(_linkedNoteIds),
      linkedGoalIds: List.of(_linkedGoalIds),
      selectedTags: List.of(_selectedTags),
      recurrenceFrequency: _recurrenceFrequency,
      recurrenceInterval: _recurrenceIntervalController.text,
      recurrenceEndCondition: _recurrenceEndCondition,
      recurrenceCount: _recurrenceCountController.text,
      recurrenceEndDate: _recurrenceEndDate,
      colorValue: _colorValue,
    );
  }

  bool get _hasUnsavedChanges => _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    for (final c in [
      _titleController,
      _descController,
      _estimatedHoursController,
      _actualHoursController,
      _reminderController,
      _recurrenceIntervalController,
      _recurrenceCountController,
    ]) {
      c.addListener(_onFieldChanged);
    }


    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final task = context.read<TasksProvider>().getTaskById(widget.taskId);
      if (task != null) {
        setState(() {
          _titleController.text = task.title;
          _descController.text = task.description;
          _priority = task.priority;
          _colorValue = task.colorValue;
          _status = task.status;
          _isMilestone = task.isMilestone;
          _dueDate = task.dueDate;
          _dueHasTime = task.dueDate != null && !task.isDateOnlyDue;
          _estimatedHoursController.text = FormatPrefs.formatNumber(
            task.estimatedHours,
          );
          _actualHoursController.text = task.actualHours != null
              ? FormatPrefs.formatNumber(task.actualHours!)
              : '';
          _reminderController.text =
              task.reminderMinutesBefore?.toString() ?? '';
          _projectId = task.projectId;
          _subtasks = List.from(task.subtasks);
          _selectedTags = List.from(task.tags);
          _linkedNoteIds = List.from(task.linkedNoteIds);
          _linkedGoalIds = List.from(task.linkedGoalIds);
          _recurrenceFrequency = task.recurrence?.frequency;
          _recurrenceDaysOfWeek = task.recurrence?.daysOfWeek;
          _recurrenceDayOfMonth = task.recurrence?.dayOfMonth;
          _recurrenceIntervalController.text = (task.recurrence?.interval ?? 1)
              .toString();
          if (task.recurrence?.count != null) {
            _recurrenceEndCondition = 1;
            _recurrenceCountController.text = task.recurrence!.count.toString();
          } else if (task.recurrence?.endDate != null) {
            _recurrenceEndCondition = 2;
            _recurrenceEndDate = task.recurrence!.endDate;
          } else {
            _recurrenceEndCondition = 0;
          }
          _initialSnapshot = _currentSnapshot;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tagsProv = context.read<TagsProvider>();
      if (!tagsProv.isLoaded) tagsProv.loadTags();
    });
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final colors = BrainColors.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(ctx).discardTitle),
        content: Text(AppLocalizations.of(ctx).discardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(ctx).discard),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _subtaskController.dispose();
    _estimatedHoursController.dispose();
    _actualHoursController.dispose();
    _reminderController.dispose();
    _recurrenceIntervalController.dispose();
    _recurrenceCountController.dispose();
    _quickSubtaskController.dispose();
    super.dispose();
  }

  RecurrenceRule? _buildRecurrence() {
    if (_recurrenceFrequency == null) return null;
    int? count;
    DateTime? endDate;
    if (_recurrenceEndCondition == 1) {
      count = _readNullableInt(_recurrenceCountController.text);
    } else if (_recurrenceEndCondition == 2) {
      endDate = _recurrenceEndDate;
    }
    return RecurrenceRule(
      frequency: _recurrenceFrequency!,
      interval: RecurrenceRule.safeInterval(
        _readNullableInt(_recurrenceIntervalController.text),
      ),
      count: count,
      endDate: endDate,
      daysOfWeek: _recurrenceDaysOfWeek,
      dayOfMonth: _recurrenceDayOfMonth,
    );
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty) {
      setState(() => _titleError = AppLocalizations.of(context).titleRequired);
      revealValidationError(_titleFieldKey);
      return;
    }

    final provider = context.read<TasksProvider>();
    final estimatedText = _estimatedHoursController.text.trim();
    final parsedEstimated = _readNullableDouble(estimatedText);
    final estimatedHours = parsedEstimated ?? 1;
    final actualHours = _readNullableDouble(_actualHoursController.text);
    // A text field that cannot parse silently became "1 hour"; negative hours
    // then poison the agenda height, stats and totals.
    final estimatedInvalid =
        (estimatedText.isNotEmpty && parsedEstimated == null) ||
        !estimatedHours.isFinite ||
        estimatedHours < 0;
    final actualInvalid =
        actualHours != null && (!actualHours.isFinite || actualHours < 0);
    if (estimatedInvalid || actualInvalid) {
      final l10n = AppLocalizations.of(context);
      setState(() {
        _estimatedError = estimatedInvalid ? l10n.invalidNumber : null;
        _actualError = actualInvalid ? l10n.invalidNumber : null;
      });
      revealValidationError(
        estimatedInvalid ? _estimatedFieldKey : _actualFieldKey,
      );
      return;
    }
    final reminderMinutes = _readNullableInt(_reminderController.text);
    final recurrence = _buildRecurrence();
    if (recurrence != null && _dueDate == null) {
      setState(
        () => _dueDateError = AppLocalizations.of(
          context,
        ).recurrenceDueDateRequired,
      );
      revealValidationError(_dueDateFieldKey);
      return;
    }

    final task = provider.getTaskById(widget.taskId);
    if (task == null) {
      showErrorDialog(AppLocalizations.of(context).taskNotFound);
      return;
    }
    final previousProjectId = task.projectId;
    final saved = await provider.updateTask(
      task.copyWith(
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        priority: _priority,
        status: _status,
        isMilestone: _isMilestone,
        dueDate: _dueDate,
        clearDueDate: _dueDate == null,
        // This form edits the calendar day, not the clock time. Keep the
        // explicit all-day/timed answer in sync with the value it can show.
        dateOnlyDueOverride: _dueDate == null ? null : !_dueHasTime,
        clearDateOnlyDueOverride: _dueDate == null,
        estimatedHours: estimatedHours,
        actualHours: actualHours,
        reminderMinutesBefore: reminderMinutes,
        clearActualHours: actualHours == null,
        clearReminder: reminderMinutes == null,
        lastActivityAt: DateTime.now(),
        projectId: _projectId,
        clearProjectId: _projectId == null,
        subtasks: _subtasks,
        linkedNoteIds: _linkedNoteIds,
        linkedGoalIds: _linkedGoalIds,
        tags: _selectedTags,
        recurrence: recurrence,
        clearRecurrence: recurrence == null,
        colorValue: _colorValue,
        clearColorValue: _colorValue == null,
      ),
    );
    if (!saved) return;
    // The project keeps the list of its tasks: a task moved to another
    // project must leave the old one.
    if (previousProjectId != _projectId) {
      await _syncProjectLink(
        projectId: previousProjectId,
        taskId: task.id,
        linked: false,
      );
      await _syncProjectLink(projectId: _projectId, taskId: task.id);
    }
    if (mounted) {
      _initialSnapshot = _currentSnapshot;
      Navigator.pop(context);
    }
  }

  /// Keeps the task list of a project in sync with the task that was linked
  /// from here.
  Future<void> _syncProjectLink({
    required String? projectId,
    required String taskId,
    bool linked = true,
  }) async {
    if (projectId == null) return;
    try {
      await context.read<ProjectsProvider>().syncItemLink(
        projectId: projectId,
        taskId: taskId,
        linked: linked,
      );
    } catch (error, stack) {
      AppLogger().error(
        'Could not sync the task link with its project',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = context.select<TasksProvider, Task?>(
      (p) => p.getTaskById(widget.taskId),
    );

    if (task == null) {
      // Lookups are synchronous: once loaded, null means the task is gone,
      // not that it is still arriving.
      final tasksProv = context.read<TasksProvider>();
      if (!tasksProv.isLoaded) {
        if (tasksProv.loadFailed) {
          return LoadErrorScreen(onRetry: () => tasksProv.loadTasks());
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return Scaffold(
        backgroundColor: BrainColors.of(context).scaffoldBackground,
        appBar: AppBar(
          leading: const BackButton(),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const SafeArea(child: EntityGoneView()),
      );
    }

    if (_showForm) {
      return _buildFormView(task);
    }

    return _buildDetailView(task);
  }

  Widget _buildDetailView(Task task) {
    final colors = BrainColors.of(context);
    final priColor = priorityColor(task.priority.index, colors);
    final subtaskDone = task.subtasks.where((s) => s.isDone).length;
    final subtaskProgress = task.subtasks.isEmpty
        ? 0.0
        : subtaskDone / task.subtasks.length;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildDetailHeader(task, priColor, colors),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMetaRow(task, subtaskProgress, subtaskDone, colors),
                    const SizedBox(height: 14),
                    _buildQuickCombos(task, colors, priColor),
                    _buildDescriptionSection(task, colors),
                    _buildDetailInfoSection(task, colors),
                    _buildSubtasksSection(task, colors),
                    _buildStatsSection(task, colors),
                    _buildTagsSection(task, colors),
                    ContextualRelationsPanel(
                      entityType: ContextualRelationEntity.task,
                      entityId: task.id,
                      margin: const EdgeInsets.only(top: 0, bottom: 0),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailHeader(Task task, Color priColor, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            priColor.withValues(alpha: 0.30),
            priColor.withValues(alpha: 0.10),
            colors.scaffoldBackground,
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border(
          bottom: BorderSide(color: priColor.withValues(alpha: 0.18)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.goBack,
                icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
                onPressed: () => Navigator.pop(context),
              ),
              const Spacer(),
              IconButton(
                tooltip: task.isFavorite
                    ? l10n.removeFromFavorites
                    : l10n.addToFavorites,
                icon: Icon(
                  task.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: task.isFavorite
                      ? colors.priorityMedium
                      : colors.textSecondary,
                ),
                onPressed: () =>
                    context.read<TasksProvider>().toggleFavorite(task.id),
              ),
              PopupMenuButton<String>(
                key: const ValueKey('task-more-menu'),
                tooltip: l10n.moreOptions,
                color: colors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.border),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'duplicate':
                      unawaited(_duplicateTask(task));
                    case 'favorite':
                      unawaited(
                        context.read<TasksProvider>().toggleFavorite(task.id),
                      );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Row(
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 17,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(l10n.duplicate),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'favorite',
                    child: Row(
                      children: [
                        Icon(
                          Icons.star_outline_rounded,
                          size: 17,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          task.isFavorite
                              ? l10n.removeFromFavorites
                              : l10n.addToFavorites,
                        ),
                      ],
                    ),
                  ),
                ],
                icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
              ),
              IconButton(
                tooltip: l10n.edit,
                icon: Icon(Icons.edit_rounded, color: colors.textSecondary),
                onPressed: () => setState(() => _showForm = true),
              ),
              IconButton(
                tooltip: l10n.delete,
                icon: Icon(Icons.delete_outline_rounded, color: colors.red),
                onPressed: () => _deleteTask(task),
              ),
              const SizedBox(width: 2),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: priColor.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: priColor.withValues(alpha: 0.42),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    task.status == TaskStatus.completed
                        ? Icons.check_circle_rounded
                        : Icons.task_alt_rounded,
                    color: colors.readableText(priColor),
                    size: 27,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          height: 1.2,
                          color: colors.textPrimary,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildBadge(
                            task.status.label(context),
                            task.status.color,
                            task.status.icon,
                          ),
                          _buildBadge(
                            task.priority.label(context),
                            priColor,
                            Icons.flag_rounded,
                          ),
                          if (task.isOverdue)
                            _buildBadge(
                              l10n.overdue,
                              colors.red,
                              Icons.error_outline_rounded,
                            ),
                          if (task.isMilestone)
                            _buildBadge(
                              l10n.taskMilestone,
                              priColor,
                              Icons.flag_circle_rounded,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String label, Color badgeColor, IconData icon) {
    final colors = BrainColors.of(context);
    final foreground = colors.readableText(badgeColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCombos(Task task, BrainColors colors, Color priColor) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            DetailComboChip<TaskStatus>(
              icon: task.status.icon,
              label: l10n.status,
              value: task.status.label(context),
              color: task.status.color,
              menuKey: const ValueKey('task-quick-status'),
              options: [
                for (final status in TaskStatus.values)
                  DetailComboOption(
                    value: status,
                    label: status.label(context),
                    icon: status.icon,
                    color: status.color,
                  ),
              ],
              onSelected: (status) {
                if (status == task.status) return;
                HapticHelper.selection();
                unawaited(
                  context.read<TasksProvider>().moveTaskToStatus(
                    task.id,
                    status,
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            DetailComboChip<TaskPriority>(
              icon: Icons.flag_rounded,
              label: l10n.sortPriority,
              value: task.priority.label(context),
              color: priColor,
              menuKey: const ValueKey('task-quick-priority'),
              options: [
                for (final priority in TaskPriority.values)
                  DetailComboOption(
                    value: priority,
                    label: priority.label(context),
                    icon: Icons.flag_rounded,
                    color: priorityColor(priority.index, colors),
                  ),
              ],
              onSelected: (priority) async {
                if (priority == task.priority) return;
                HapticHelper.selection();
                final ok = await context.read<TasksProvider>().updateTask(
                  task.copyWith(priority: priority),
                );
                if (!ok && mounted) showErrorDialog(l10n.errorOccurred);
              },
            ),
            const SizedBox(width: 8),
            Material(
              color: colors.priorityMedium.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
              child: InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () {
                  HapticHelper.selection();
                  unawaited(
                    context.read<TasksProvider>().toggleFavorite(task.id),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        task.isFavorite
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 15,
                        color: colors.priorityMedium,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        l10n.favorite,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.readableText(colors.priorityMedium),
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
    );
  }

  Future<void> _duplicateTask(Task task) async {
    final result = await context.read<TasksProvider>().duplicateTask(task.id);
    if (!mounted) return;
    if (result.isSuccess) {
      HapticHelper.light();
      await Navigator.pushReplacementNamed(
        context,
        '/task',
        arguments: result.unwrap().id,
      );
    } else {
      showErrorDialog(AppLocalizations.of(context).errorOccurred);
    }
  }
  Widget _buildMetaRow(
    Task task,
    double subtaskProgress,
    int subtaskDone,
    BrainColors colors,
  ) {
    final l10n = AppLocalizations.of(context);
    final tiles = <(IconData, String, String, Color)>[
      (
        Icons.checklist_rounded,
        '$subtaskDone/${task.subtasks.length}',
        l10n.subtasks,
        colors.accent,
      ),
      (
        Icons.timer_outlined,
        '${task.estimatedHours.toStringAsFixed(1)}h',
        l10n.estimated,
        colors.blue,
      ),
      (
        Icons.schedule_rounded,
        task.actualHours != null
            ? '${task.actualHours!.toStringAsFixed(1)}h'
            : '\u2014',
        l10n.actual,
        colors.orange,
      ),
      (
        task.dueDate != null
            ? (task.isOverdue
                  ? Icons.error_outline_rounded
                  : Icons.event_rounded)
            : Icons.event_busy_rounded,
        task.dueDate != null
            ? _date('dd MMM').format(task.dueDate!)
            : '\u2014',
        l10n.dueDate,
        task.isOverdue ? colors.red : colors.cyan,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final columns = constraints.maxWidth >= 620 ? 4 : 2;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        final rows = <Widget>[];
        for (var start = 0; start < tiles.length; start += columns) {
          final rowTiles = tiles.skip(start).take(columns).toList();
          if (rows.isNotEmpty) rows.add(const SizedBox(height: spacing));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < rowTiles.length; index++) ...[
                    if (index > 0) const SizedBox(width: spacing),
                    SizedBox(
                      width: width,
                      child: _buildMetaTile(
                        rowTiles[index].$1,
                        rowTiles[index].$2,
                        rowTiles[index].$3,
                        rowTiles[index].$4,
                        colors,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildMetaTile(
    IconData icon,
    String value,
    String label,
    Color color,
    BrainColors colors,
  ) {
    final foreground = colors.readableText(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: foreground),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                    letterSpacing: -0.3,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.textSecondary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(double progress, BrainColors colors) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return LinearProgressIndicator(
            value: value,
            minHeight: 4,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation(
              progress >= 1.0 ? colors.green : colors.accent,
            ),
          );
        },
      ),
    );
  }

  Widget _buildDescriptionSection(Task task, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    final description = task.description.trim();
    return ExpandableDetailSection(
      key: const ValueKey('task-section-description'),
      title: l10n.description,
      icon: Icons.description_outlined,
      accentColor: colors.accent,
      subtitle: description.isEmpty ? null : description,
      children: [
        Text(
          description.isEmpty ? '\u2014' : description,
          style: TextStyle(
            fontSize: 13.5,
            color: colors.textSecondary,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailInfoSection(Task task, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return ExpandableDetailSection(
      key: const ValueKey('task-section-details'),
      title: l10n.details,
      icon: Icons.info_outline_rounded,
      accentColor: colors.blue,
      subtitle: '${task.status.label(context)} · ${task.priority.label(context)}',
      children: [
        _detailRow(
          Icons.calendar_today_outlined,
          l10n.itemCreated,
          '${_date('dd MMM yyyy').format(task.createdAt)}, '
          '${FormatPrefs.formatTime(task.createdAt)}',
          colors,
        ),
        const SizedBox(height: 8),
        _detailRow(
          Icons.update_rounded,
          l10n.itemUpdated,
          '${_date('dd MMM yyyy').format(task.updatedAt)}, '
          '${FormatPrefs.formatTime(task.updatedAt)}',
          colors,
        ),
        if (task.dueDate != null) ...[
          const SizedBox(height: 8),
          _detailRow(
            task.isOverdue ? Icons.error_outline_rounded : Icons.event_rounded,
            l10n.dueDate,
            task.isDateOnlyDue
                ? _date('dd MMM yyyy').format(task.dueDate!)
                : '${_date('dd MMM yyyy').format(task.dueDate!)} · '
                      '${FormatPrefs.formatTime(task.dueDate!)}',
            colors,
            valueColor: task.isOverdue ? colors.red : null,
          ),
        ],
        const SizedBox(height: 8),
        _detailRow(
          Icons.timer_outlined,
          l10n.estimated,
          '${task.estimatedHours.toStringAsFixed(1)}h',
          colors,
        ),
        if (task.actualHours != null) ...[
          const SizedBox(height: 8),
          _detailRow(
            Icons.schedule_rounded,
            l10n.actual,
            '${task.actualHours!.toStringAsFixed(1)}h',
            colors,
          ),
        ],
        if (task.projectId != null) ...[
          const SizedBox(height: 8),
          Consumer<ProjectsProvider>(
            builder: (context, pp, _) {
              final project = pp.getProjectById(task.projectId!);
              return _detailRow(
                Icons.folder_outlined,
                l10n.project,
                project != null ? '${project.emoji} ${project.title}' : '\u2014',
                colors,
              );
            },
          ),
        ],
        if (task.reminderMinutesBefore != null) ...[
          const SizedBox(height: 8),
          _detailRow(
            Icons.notifications_outlined,
            l10n.reminderLabel,
            _reminderLabel(task.reminderMinutesBefore!),
            colors,
          ),
        ],
        if (task.recurrence != null) ...[
          const SizedBox(height: 8),
          _detailRow(
            Icons.repeat_rounded,
            l10n.repeatLabel,
            _recurrenceLabel(task.recurrence!),
            colors,
          ),
        ],
      ],
    );
  }

  String _formatHours(double? value) {
    if (value == null) return '\u2014';
    return '${value.toStringAsFixed(1)}h';
  }

  String _reminderLabel(int minutes) {
    final l10n = AppLocalizations.of(context);
    if (minutes <= 0) return l10n.reminderAtTime;
    if (minutes == 60) return l10n.reminderOneHour;
    if (minutes == 1440) return l10n.reminderOneDay;
    if (minutes % 1440 == 0) return l10n.reminderDaysBefore(minutes ~/ 1440);
    if (minutes % 60 == 0) return l10n.reminderHoursBefore(minutes ~/ 60);
    return l10n.reminderMinutesBefore(minutes);
  }

  String _recurrenceLabel(RecurrenceRule r) {
    final l10n = AppLocalizations.of(context);
    final freq =
        {
          RecurrenceFrequency.daily: l10n.recurrenceDaily,
          RecurrenceFrequency.weekly: l10n.recurrenceWeekly,
          RecurrenceFrequency.monthly: l10n.recurrenceMonthly,
          RecurrenceFrequency.yearly: l10n.recurrenceYearly,
        }[r.frequency] ??
        '';
    final label = r.interval > 1 ? l10n.everyInterval(r.interval, freq) : freq;
    if (r.count != null) return '$label (${l10n.timesCount(r.count!)})';
    if (r.endDate != null) {
      final date = _date('dd MMM').format(r.endDate!);
      return '$label ${l10n.untilDate(date)}';
    }
    return label;
  }

  /// Dates on this screen follow the language selected in Settings, so a task
  /// created in English does not read "26 Sep 2026" in a Spanish session.
  DateFormat _date(String pattern) =>
      DateFormat(pattern, AppLocalizations.of(context).localeName);

  Widget _detailRow(
    IconData icon,
    String label,
    String value,
    BrainColors colors, {
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: colors.textTertiary),
        ),
        const SizedBox(width: 9),
        Expanded(
          flex: 5,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.3,
              color: colors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: valueColor != null
                  ? colors.readableText(valueColor)
                  : colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsSection(Task task, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    final subtaskDone = task.subtasks.where((s) => s.isDone).length;
    final subtaskProgress = task.subtasks.isEmpty
        ? 0.0
        : subtaskDone / task.subtasks.length;
    return ExpandableDetailSection(
      key: const ValueKey('task-section-stats'),
      title: l10n.statistics,
      icon: Icons.analytics_outlined,
      accentColor: colors.cyan,
      initiallyExpanded: false,
      subtitle:
          '${l10n.estimated}: ${_formatHours(task.estimatedHours)} · '
          '${l10n.actual}: ${_formatHours(task.actualHours)}',
      children: [
        _detailRow(
          Icons.timer_outlined,
          l10n.estimated,
          _formatHours(task.estimatedHours),
          colors,
        ),
        const SizedBox(height: 8),
        _detailRow(
          Icons.schedule_rounded,
          l10n.actual,
          _formatHours(task.actualHours),
          colors,
        ),
        const SizedBox(height: 8),
        _detailRow(
          Icons.checklist_rounded,
          l10n.progress,
          '${(subtaskProgress * 100).round()}% '
          '($subtaskDone/${task.subtasks.length})',
          colors,
        ),
        const SizedBox(height: 8),
        _detailRow(
          Icons.flag_circle_outlined,
          l10n.status,
          task.status.label(context),
          colors,
          valueColor: task.status.color,
        ),
        const SizedBox(height: 8),
        _detailRow(
          Icons.flag_rounded,
          l10n.sortPriority,
          task.priority.label(context),
          colors,
          valueColor: priorityColor(task.priority.index, colors),
        ),
        if (task.completedAt != null) ...[
          const SizedBox(height: 8),
          _detailRow(
            Icons.task_alt_rounded,
            l10n.statusCompleted,
            '${_date('dd MMM yyyy').format(task.completedAt!)}, '
            '${FormatPrefs.formatTime(task.completedAt!)}',
            colors,
          ),
        ],
      ],
    );
  }

  Widget _buildSubtasksSection(Task task, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    final subtasks = task.subtasks;
    final subtaskDone = subtasks.where((s) => s.isDone).length;
    final progress = subtasks.isEmpty ? 0.0 : subtaskDone / subtasks.length;
    return ExpandableDetailSection(
      key: const ValueKey('task-section-subtasks'),
      title: '${l10n.subtasks} ($subtaskDone/${subtasks.length})',
      icon: Icons.checklist_rounded,
      accentColor: colors.accent,
      subtitle: subtasks.isEmpty ? l10n.noSubtasks : null,
      trailing: subtasks.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: colors.accentText,
                ),
              ),
            ),
      children: [
        if (subtasks.isEmpty)
          Text(
            l10n.noSubtasks,
            style: TextStyle(fontSize: 13, color: colors.textTertiary),
          )
        else ...[
          _buildProgressBar(progress, colors),
          const SizedBox(height: 6),
          ...subtasks.map(
            (subtask) => Padding(
              padding: const EdgeInsets.only(top: 2),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticHelper.light();
                  unawaited(
                    context.read<TasksProvider>().toggleSubtask(
                      task.id,
                      subtask.id,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: subtask.isDone
                              ? colors.green
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: subtask.isDone
                                ? colors.green
                                : colors.border,
                            width: 2,
                          ),
                        ),
                        child: subtask.isDone
                            ? Icon(
                                Icons.check,
                                size: 11,
                                color: BrainColors.readableOn(colors.green),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          subtask.title,
                          style: TextStyle(
                            fontSize: 13,
                            color: subtask.isDone
                                ? colors.textTertiary
                                : colors.textPrimary,
                            decoration: subtask.isDone
                                ? TextDecoration.lineThrough
                                : null,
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
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('task-quick-subtask-field'),
                controller: _quickSubtaskController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submitQuickSubtask(task),
                decoration: InputDecoration(
                  hintText: l10n.addSubtask,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const ValueKey('task-quick-subtask-add'),
              tooltip: l10n.addSubtask,
              onPressed: () => _submitQuickSubtask(task),
              icon: Icon(Icons.add_circle_outline_rounded, color: colors.accent),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _submitQuickSubtask(Task task) async {
    final title = _quickSubtaskController.text.trim();
    if (title.isEmpty) return;
    await context.read<TasksProvider>().addSubtask(task.id, title);
    if (!mounted) return;
    _quickSubtaskController.clear();
    HapticHelper.light();
  }

  Widget _buildTagsSection(Task task, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return ExpandableDetailSection(
      key: const ValueKey('task-section-tags'),
      title: l10n.tags,
      icon: Icons.sell_outlined,
      accentColor: colors.pink,
      initiallyExpanded: false,
      subtitle: task.tags.isEmpty ? l10n.noTags : null,
      children: [
        Consumer<TagsProvider>(
          builder: (context, tp, _) {
            final tags = task.tags
                .map((id) => tp.getById(id))
                .whereType<Tag>()
                .toList();
            if (tags.isEmpty) {
              return Text(
                l10n.noTags,
                style: TextStyle(fontSize: 13, color: colors.textTertiary),
              );
            }
            return Wrap(
              spacing: 5,
              runSpacing: 5,
              children: tags
                  .map(
                    (tag) => DetailPill(
                      label: tag.name,
                      color: tag.color,
                      icon: Icons.sell_outlined,
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFormView(Task task) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final subtaskDone = _subtasks.where((s) => s.isDone).length;
    final subtaskProgress = _subtasks.isEmpty
        ? 0.0
        : subtaskDone / _subtasks.length;

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (!shouldPop) return;
        if (!mounted) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context).editTask),
          actions: [
            SaveStatusBadge(
              isSaving: false,
              hasChanges: _hasUnsavedChanges,
              savedLabel: l10n.diarySaved,
              unsavedLabel: l10n.diaryUnsaved,
              savingLabel: l10n.saving,
            ),
            IconButton(
              icon: Icon(Icons.delete_outline, color: colors.red),
              tooltip: AppLocalizations.of(context).delete,
              onPressed: () => _deleteTask(task),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _save,
          tooltip: l10n.save,
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          child: const Icon(Icons.check),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
            child: Column(
              children: [
                TaskFormCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeyedSubtree(
                        key: _titleFieldKey,
                        child: TextField(
                          selectAllOnFocus: false,
                          textInputAction: TextInputAction.next,
                          controller: _titleController,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            letterSpacing: -0.5,
                          ),
                          decoration: validationErrorDecoration(
                            context,
                            InputDecoration(
                              hintText: AppLocalizations.of(context).titleField,
                              border: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.zero,
                            ),
                            _titleError,
                          ),
                          onChanged: (_) {
                            if (_titleError != null) {
                              setState(() => _titleError = null);
                            }
                          },
                          autofocus: false,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.next,
                        controller: _descController,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textSecondary,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(context).description,
                          border: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                        maxLines: null,
                        minLines: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TaskFormSection(
                  title: AppLocalizations.of(context).details,
                  icon: Icons.tune,
                  initiallyExpanded: true,
                  children: [
                    _buildStatusSelector(),
                    const SizedBox(height: 8),
                    _buildMilestoneToggle(),
                    const SizedBox(height: 8),
                    _buildPrioritySelector(),
                    const SizedBox(height: 12),
                    _buildColorSelector(),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: _dueDateFieldKey,
                      child: _buildDateField(),
                    ),
                    if (_dueDateError != null) ...[
                      const SizedBox(height: 6),
                      fieldErrorText(context, _dueDateError)!,
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                TaskFormSection(
                  title: AppLocalizations.of(context).linkedItems,
                  icon: Icons.hub_outlined,
                  initiallyExpanded: true,
                  children: [
                    _buildProjectField(),
                    const SizedBox(height: 14),
                    Consumer<GoalsProvider>(
                      builder: (context, goalsProv, _) {
                        return Column(
                          children: [
                            if (_linkedGoalIds.isNotEmpty)
                              ..._linkedGoalIds.map((id) {
                                final goal = goalsProv.getGoalById(id);
                                if (goal == null) {
                                  return const SizedBox.shrink();
                                }
                                return RelationSelectedTile(
                                  leading: Icon(
                                    Icons.track_changes_rounded,
                                    size: 20,
                                    color: Color(goal.colorValue),
                                  ),
                                  title: goal.title,
                                  subtitle: goal.horizon.label(context),
                                  accent: Color(goal.colorValue),
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    '/goal',
                                    arguments: goal.id,
                                  ),
                                  onRemove: () =>
                                      setState(() => _linkedGoalIds.remove(id)),
                                  removeTooltip: l10n.unlink,
                                );
                              }),
                            RelationField(
                              icon: Icons.track_changes_outlined,
                              label: AppLocalizations.of(context).linkedGoals,
                              value: AppLocalizations.of(context).linkToGoal,
                              isSet: _linkedGoalIds.isNotEmpty,
                              accent: colors.purple,
                              onTap: () => showLinkGoalsSheet(
                                context,
                                linkedGoalIds: _linkedGoalIds,
                                onChanged: (ids) =>
                                    setState(() => _linkedGoalIds = ids),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Consumer<NotesProvider>(
                      builder: (context, notesProv, _) {
                        return Column(
                          children: [
                            if (_linkedNoteIds.isNotEmpty)
                              ..._linkedNoteIds.map((id) {
                                final note = notesProv.getNoteById(id);
                                if (note == null) {
                                  return const SizedBox.shrink();
                                }
                                return RelationSelectedTile(
                                  leading: Text(
                                    note.emoji,
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                  title: note.title,
                                  subtitle: note.notebook,
                                  accent: colors.blue,
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    '/note-detail',
                                    arguments: note.id,
                                  ),
                                  onRemove: () =>
                                      setState(() => _linkedNoteIds.remove(id)),
                                  removeTooltip: l10n.unlink,
                                );
                              }),
                            RelationField(
                              icon: Icons.link,
                              label: AppLocalizations.of(context).notes,
                              value: AppLocalizations.of(context).linkNotes,
                              accent: colors.blue,
                              onTap: () => showLinkNotesSheet(
                                context,
                                linkedNoteIds: _linkedNoteIds,
                                onChanged: (ids) =>
                                    setState(() => _linkedNoteIds = ids),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Consumer<TagsProvider>(
                      builder: (context, tagsProv, _) {
                        final selected = tagsProv.tags
                            .where((t) => _selectedTags.contains(t.id))
                            .toList();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (selected.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: selected.map((tag) {
                                    return RelationTagChip(
                                      label: tag.name,
                                      color: tag.color,
                                      onRemove: () => setState(
                                        () => _selectedTags.remove(tag.id),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            RelationField(
                              icon: Icons.label_outline,
                              label: AppLocalizations.of(context).tags,
                              value: AppLocalizations.of(context).addTagHint,
                              isSet: selected.isNotEmpty,
                              accent: selected.isNotEmpty
                                  ? selected.first.color
                                  : colors.blue,
                              onTap: () => showTagManagerSheet(
                                context,
                                selectedTags: _selectedTags,
                                onTagsChanged: (tags) =>
                                    setState(() => _selectedTags = tags),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TaskFormSection(
                  title: AppLocalizations.of(context).notifications,
                  icon: Icons.timer_outlined,
                  initiallyExpanded: true,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: KeyedSubtree(
                            key: _estimatedFieldKey,
                            child: TaskFormField(
                              controller: _estimatedHoursController,
                              textInputAction: TextInputAction.next,
                              label: AppLocalizations.of(
                                context,
                              ).estimatedHours,
                              icon: Icons.timer_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              errorText: _estimatedError,
                              onChanged: (_) {
                                if (_estimatedError != null) {
                                  setState(() => _estimatedError = null);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: KeyedSubtree(
                            key: _actualFieldKey,
                            child: TaskFormField(
                              controller: _actualHoursController,
                              textInputAction: TextInputAction.next,
                              label: AppLocalizations.of(context).actualHours,
                              icon: Icons.schedule,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              errorText: _actualError,
                              onChanged: (_) {
                                if (_actualError != null) {
                                  setState(() => _actualError = null);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TaskFormField(
                            controller: _reminderController,
                            textInputAction: TextInputAction.done,
                            label: AppLocalizations.of(context).reminderMinutes,
                            icon: Icons.notifications_outlined,
                            keyboardType: TextInputType.number,
                            hint: '60',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TaskFormSection(
                  title: AppLocalizations.of(context).repeatLabel,
                  icon: Icons.repeat,
                  initiallyExpanded: false,
                  children: [_buildRecurrenceSelector()],
                ),
                const SizedBox(height: 12),
                TaskFormSection(
                  title: AppLocalizations.of(context).subtasks,
                  icon: Icons.checklist,
                  trailing: Text(
                    '$subtaskDone/${_subtasks.length}',
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                  initiallyExpanded: false,
                  children: [
                    if (_subtasks.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: subtaskProgress),
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) {
                            return LinearProgressIndicator(
                              value: value,
                              minHeight: 4,
                              backgroundColor: colors.border,
                              valueColor: AlwaysStoppedAnimation(
                                subtaskProgress >= 1.0
                                    ? colors.green
                                    : colors.accent,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    ..._subtasks.asMap().entries.map((entry) {
                      final subtask = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Semantics(
                              checked: subtask.isDone,
                              label: subtask.isDone
                                  ? AppLocalizations.of(context).markAsPending
                                  : AppLocalizations.of(context).markAsDone,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _subtasks[entry.key] = subtask.copyWith(
                                      isDone: !subtask.isDone,
                                    );
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: subtask.isDone
                                          ? colors.green
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: subtask.isDone
                                            ? colors.green
                                            : colors.border,
                                        width: 2,
                                      ),
                                    ),
                                    child: subtask.isDone
                                        ? Icon(
                                            Icons.check,
                                            size: 12,
                                            color: colors.onAccent,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                subtask.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: subtask.isDone
                                      ? colors.textTertiary
                                      : colors.textPrimary,
                                  decoration: subtask.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.close,
                              icon: Icon(
                                Icons.close,
                                size: 16,
                                color: colors.textTertiary,
                              ),
                              onPressed: () =>
                                  setState(() => _subtasks.removeAt(entry.key)),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            selectAllOnFocus: false,
                            textInputAction: TextInputAction.done,
                            controller: _subtaskController,
                            decoration: InputDecoration(
                              hintText: AppLocalizations.of(context).addSubtask,
                              border: InputBorder.none,
                              filled: false,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                              isDense: true,
                            ),
                            onSubmitted: (_) => _addSubtask(),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.addSubtask,
                          icon: Icon(Icons.add_circle, color: colors.accent),
                          onPressed: _addSubtask,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMilestoneToggle() {
    final colors = BrainColors.of(context);
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: _isMilestone,
      onChanged: (value) => setState(() => _isMilestone = value),
      secondary: Icon(Icons.flag_outlined, color: colors.orange, size: 18),
      title: Text(
        AppLocalizations.of(context).taskMilestone,
        style: TextStyle(fontSize: 13, color: colors.textSecondary),
      ),
    );
  }

  Widget _buildStatusSelector() {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(Icons.flag_outlined, size: 16, color: colors.textTertiary),
        const SizedBox(width: 8),
        SizedBox(
          width: 70,
          child: Text(
            AppLocalizations.of(context).status,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: DropdownButton<TaskStatus>(
              value: _status,
              dropdownColor: colors.card,
              underline: const SizedBox.shrink(),
              isExpanded: true,
              items: TaskStatus.values
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          Icon(s.icon, size: 16, color: s.color),
                          const SizedBox(width: 8),
                          Text(s.label(context)),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _status = value!),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrioritySelector() {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.priority_high, size: 16, color: colors.textTertiary),
            const SizedBox(width: 8),
            Text(
              AppLocalizations.of(context).sortPriority,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: TaskPriority.values.map((priority) {
            final isSelected = priority == _priority;
            final color = priorityColor(priority.index, colors);
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _priority = priority),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withValues(alpha: 0.15)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? color.withValues(alpha: 0.5)
                          : colors.border,
                    ),
                  ),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: isSelected ? 10 : 8,
                        height: isSelected ? 10 : 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.4),
                                    blurRadius: 6,
                                  ),
                                ]
                              : [],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        priority.label(context),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected ? color : colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildColorSelector() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final selected = _colorValue ?? 0;
    final swatch = selected == 0 ? colors.textTertiary : Color(selected);
    return Row(
      children: [
        Icon(Icons.palette_outlined, size: 16, color: colors.textTertiary),
        const SizedBox(width: 8),
        Text(
          l10n.taskColor,
          style: TextStyle(fontSize: 13, color: colors.textSecondary),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: l10n.taskColor,
          child: GestureDetector(
            onTap: () async {
              final result = await showTaskColorPickerSheet(
                context,
                selectedValue: selected,
              );
              if (result == null || !mounted) return;
              setState(() => _colorValue = result == 0 ? null : result);
            },
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: selected == 0 ? colors.card : swatch,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
              ),
              child: selected == 0
                  ? Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: colors.textSecondary,
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          selected == 0 ? l10n.taskCardColorPriority : l10n.taskCardColorCustom,
          style: TextStyle(fontSize: 12, color: colors.textTertiary),
        ),
      ],
    );
  }

  Widget _buildDateField() {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.calendar_today_outlined,
          size: 16,
          color: colors.textTertiary,
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 70,
          child: Text(
            AppLocalizations.of(context).dueDate,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () async {
              final date = await showAppDateTimePicker(
                context: context,
                initialDate: _dueDate ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
              );
              if (date != null) {
                setState(() {
                  _dueDate = date;
                  _dueHasTime = true;
                  _dueDateError = null;
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _dueDateError != null
                      ? BrainColors.validationError
                      : colors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _dueDate != null &&
                            Task.isOverdueDate(_dueDate!, DateTime.now())
                        ? Icons.error_outline
                        : Icons.event,
                    size: 14,
                    color:
                        _dueDate != null &&
                            Task.isOverdueDate(_dueDate!, DateTime.now())
                        ? colors.red
                        : colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _dueDate != null
                        ? (_dueHasTime
                              ? FormatPrefs.formatDateTime(_dueDate!)
                              : FormatPrefs.formatDate(_dueDate!))
                        : AppLocalizations.of(context).noDueDate,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  if (_dueDate != null) ...[
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: AppLocalizations.of(context).clear,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _dueDate = null;
                          _dueHasTime = false;
                          _dueDateError = null;
                        }),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProjectField() {
    return Consumer<ProjectsProvider>(
      builder: (context, projects, _) {
        return TaskProjectSelector(
          projects: projects.projects,
          selectedProjectId: _projectId,
          searchQuery: _projectSearchQuery,
          onSelected: (value) => setState(() {
            _projectId = value;
            _projectSearchQuery = '';
          }),
          onSearchChanged: (value) => setState(() {
            _projectSearchQuery = value;
          }),
          emptyLabel: AppLocalizations.of(context).noProject,
        );
      },
    );
  }

  Widget _buildRecurrenceSelector() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final freqLabels = <RecurrenceFrequency?, String>{
      null: l10n.noRepeat,
      RecurrenceFrequency.daily: l10n.recurrenceDaily,
      RecurrenceFrequency.weekly: l10n.recurrenceWeekly,
      RecurrenceFrequency.monthly: l10n.recurrenceMonthly,
      RecurrenceFrequency.yearly: l10n.recurrenceYearly,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.repeat, size: 16, color: colors.textTertiary),
            const SizedBox(width: 8),
            SizedBox(
              width: 70,
              child: Text(
                l10n.repeatLabel,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: DropdownButton<RecurrenceFrequency?>(
                  value: _recurrenceFrequency,
                  dropdownColor: colors.card,
                  underline: const SizedBox.shrink(),
                  isExpanded: true,
                  items: [null, ...RecurrenceFrequency.values]
                      .map(
                        (f) => DropdownMenuItem(
                          value: f,
                          child: Text(
                            freqLabels[f]!,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _recurrenceFrequency = value;
                    if (value == null) {
                      _recurrenceEndCondition = 0;
                      _dueDateError = null;
                    }
                  }),
                ),
              ),
            ),
          ],
        ),
        if (_recurrenceFrequency != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                l10n.everyLabel,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 60,
                child: TextField(
                  selectAllOnFocus: false,
                  textInputAction: TextInputAction.next,
                  controller: _recurrenceIntervalController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: colors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    filled: true,
                    fillColor: colors.surface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _intervalUnitLabel(),
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.stop_circle_outlined,
                size: 16,
                color: colors.textTertiary,
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 70,
                child: Text(
                  l10n.endsLabel,
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border),
                  ),
                  child: DropdownButton<int>(
                    value: _recurrenceEndCondition,
                    dropdownColor: colors.card,
                    underline: const SizedBox.shrink(),
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(value: 0, child: Text(l10n.neverLabel)),
                      DropdownMenuItem(
                        value: 1,
                        child: Text(l10n.afterOccurrences),
                      ),
                      DropdownMenuItem(
                        value: 2,
                        child: Text(l10n.specificDate),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _recurrenceEndCondition = value!),
                  ),
                ),
              ),
            ],
          ),
          if (_recurrenceEndCondition == 1) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 102),
                SizedBox(
                  width: 80,
                  child: TextField(
                    selectAllOnFocus: false,
                    textInputAction: TextInputAction.done,
                    controller: _recurrenceCountController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: colors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'N',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      filled: true,
                      fillColor: colors.surface,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  AppLocalizations.of(context).occurrences,
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ],
            ),
          ],
          if (_recurrenceEndCondition == 2) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 102),
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final date = await showAppDatePicker(
                        context: context,
                        initialDate: _recurrenceEndDate ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(
                          const Duration(days: 365 * 3),
                        ),
                      );
                      if (date != null) {
                        setState(() => _recurrenceEndDate = date);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event,
                            size: 14,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _recurrenceEndDate != null
                                ? _date(
                                    'dd MMM yyyy',
                                  ).format(_recurrenceEndDate!)
                                : AppLocalizations.of(context).selectDate,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                          if (_recurrenceEndDate != null) ...[
                            const SizedBox(width: 6),
                            Semantics(
                              button: true,
                              label: AppLocalizations.of(context).clear,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _recurrenceEndDate = null),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  String _intervalUnitLabel() {
    switch (_recurrenceFrequency) {
      case RecurrenceFrequency.daily:
        return AppLocalizations.of(context).unitDays;
      case RecurrenceFrequency.weekly:
        return AppLocalizations.of(context).unitWeeks;
      case RecurrenceFrequency.monthly:
        return AppLocalizations.of(context).unitMonths;
      case RecurrenceFrequency.yearly:
        return AppLocalizations.of(context).unitYears;
      default:
        return '';
    }
  }

  Future<void> _deleteTask(Task task) async {
    final tasks = context.read<TasksProvider>();
    final confirm = await showDeleteConfirmation(context, itemName: task.title);
    if (confirm == true) {
      final tid = task.id;
      final deleted = await tasks.deleteTask(tid);
      if (deleted && mounted) {
        final l10n = AppLocalizations.of(context);
        final provider = tasks;
        Navigator.pop(context);
        showSuccessNotification(
          l10n.taskDeleted,
          actionLabel: l10n.undo,
          onAction: () => provider.restoreTask(tid),
        );
      }
    }
  }

  void _addSubtask() {
    final title = _subtaskController.text.trim();
    if (title.isEmpty) return;
    setState(() {
      _subtasks.add(SubTask(id: const Uuid().v4(), title: title));
      _subtaskController.clear();
    });
  }

  double? _readNullableDouble(String value) {
    return FormatPrefs.parseFiniteDouble(value);
  }

  int? _readNullableInt(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }
}
