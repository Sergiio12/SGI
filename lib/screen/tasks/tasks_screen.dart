// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/daily_planner_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/bulk_pdf_exporter.dart';
import '../../utils/bulk_excel_exporter.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/single_item_pdf_exporter.dart';
import '../../utils/status_helpers.dart';
import '../../utils/task_rescheduling.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/pagination_bar.dart';
import '../../widgets/project_picker.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/search_field.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/task_card.dart';
import '../../widgets/task_drag_handle.dart';
import 'task_agenda_view.dart';
import 'task_info_sheet.dart';
import 'tasks_create_sheet.dart';
import 'tasks_filter_sheet.dart';
import '../../widgets/load_error_screen.dart';

enum _TasksView { list, agenda }

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _searchDebounce;
  Set<TaskPriority> _selectedPriorities = TaskPriority.values.toSet();
  TaskStatus? _selectedStatus;
  DateTimeRange? _dueDateRange;
  DateTimeRange? _createdDateRange;
  bool _onlyWithDescription = false;
  bool _onlyWithProject = false;
  bool _onlyFavorites = false;
  String? _selectedProjectId;
  TaskSortOption _sortOption = TaskSortOption.priority;
  bool _selectionMode = false;
  final Set<String> _selectedTaskIds = {};
  _TasksView _view = _TasksView.list;
  late DateTime _agendaDate;
  int _currentPage = 0;
  int _pageSize = 20;
  late final int _weekStart;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _weekStart = settings.weekStart;
    _agendaDate = _today;
    _view = switch (settings.screenDefault('tasks_view')) {
      'list' => _TasksView.list,
      _ => _TasksView.agenda,
    };
    _sortOption = TaskSortOption.values.firstWhere(
      (option) => option.name == settings.screenDefault('tasks_sort'),
      orElse: () => TaskSortOption.priority,
    );
  }

  /// Keeps the task list of a project in sync when a task is moved between
  /// projects: the project shows its tasks from that list.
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
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesSearch(Task task) {
    if (_searchQuery.isEmpty) return true;
    final query = _searchQuery.toLowerCase();
    return task.title.toLowerCase().contains(query) ||
        task.description.toLowerCase().contains(query);
  }

  bool _matchesPriority(Task task) =>
      _selectedPriorities.contains(task.priority);

  bool _matchesStatus(Task task) =>
      _selectedStatus == null || task.status == _selectedStatus;

  bool _matchesDueDate(Task task) =>
      matchesDateRange(task.dueDate, _dueDateRange);

  bool _matchesCreatedDate(Task task) =>
      matchesDateRange(task.createdAt, _createdDateRange);

  bool _matchesDescription(Task task) =>
      !_onlyWithDescription || task.description.isNotEmpty;

  bool _matchesProject(Task task) =>
      !_onlyWithProject || task.projectId != null;

  bool _matchesFavorites(Task task) => !_onlyFavorites || task.isFavorite;

  bool _matchesSelectedProject(Task task) =>
      _selectedProjectId == null || task.projectId == _selectedProjectId;

  List<Task> _filteredTasks(List<Task> tasks) {
    return tasks.where((task) {
      return _matchesSearch(task) &&
          _matchesPriority(task) &&
          _matchesStatus(task) &&
          _matchesDueDate(task) &&
          _matchesCreatedDate(task) &&
          _matchesDescription(task) &&
          _matchesProject(task) &&
          _matchesFavorites(task) &&
          _matchesSelectedProject(task);
    }).toList();
  }

  int _compareTasks(Task a, Task b) {
    switch (_sortOption) {
      case TaskSortOption.priority:
        final pc = b.priority.index.compareTo(a.priority.index);
        if (pc != 0) return pc;
        break;
      case TaskSortOption.dueDate:
        final aD = a.dueDate ?? DateTime(9999);
        final bD = b.dueDate ?? DateTime(9999);
        final dc = aD.compareTo(bD);
        if (dc != 0) return dc;
        break;
      case TaskSortOption.createdAt:
        return b.createdAt.compareTo(a.createdAt);
      case TaskSortOption.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
    return b.createdAt.compareTo(a.createdAt);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<TasksProvider, DailyPlannerProvider>(
      builder: (context, provider, planner, _) {
        if (provider.loadFailed) {
          return LoadErrorView(
            compact: true,
            onRetry: () => provider.loadTasks(),
          );
        }
        if (!provider.isLoaded) return const SkeletonList();
        final l10n = AppLocalizations.of(context);
        final filteredTasks = _filteredTasks(provider.tasks);

        return SelectionScaffold(
          count: _selectedTaskIds.length,
          onClear: () => setState(() {
            _selectionMode = false;
            _selectedTaskIds.clear();
          }),
          allSelected:
              filteredTasks.isNotEmpty &&
              filteredTasks.every((task) => _selectedTaskIds.contains(task.id)),
          onSelectAll: () => _toggleSelectAll(filteredTasks),
          actions: [
            SelectionAction(
              icon: Icons.check_circle_outline,
              label: l10n.complete,
              color: BrainColors.of(context).green,
              onPressed: () {
                provider.batchComplete(_selectedTaskIds.toList());
                setState(() {
                  _selectionMode = false;
                  _selectedTaskIds.clear();
                });
              },
            ),
            SelectionAction(
              icon: Icons.picture_as_pdf_outlined,
              label: l10n.sharePdf,
              onPressed: () {
                final selected = provider.tasks
                    .where((task) => _selectedTaskIds.contains(task.id))
                    .toList();
                unawaited(
                  BulkPdfExporter.shareTasksPdf(selected).whenComplete(() {
                    if (mounted) {
                      setState(() {
                        _selectionMode = false;
                        _selectedTaskIds.clear();
                      });
                    }
                  }),
                );
              },
            ),
            SelectionAction(
              icon: Icons.table_view_outlined,
              label: l10n.exportExcel,
              color: BrainColors.of(context).green,
              onPressed: () {
                final selected = provider.tasks
                    .where((task) => _selectedTaskIds.contains(task.id))
                    .toList();
                unawaited(
                  BulkExcelExporter.shareTasksExcel(selected).whenComplete(() {
                    if (mounted) {
                      setState(() {
                        _selectionMode = false;
                        _selectedTaskIds.clear();
                      });
                    }
                  }),
                );
              },
            ),
            SelectionAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              color: BrainColors.of(context).red,
              onPressed: () => _deleteSelectedTasks(provider),
            ),
          ],
          child: ResponsiveContent(
            maxWidth: 980,
            child: CollectionTopLayout(
              tipScreenId: 'tasks',
              header: _buildHeader(context, l10n),
              // The agenda grid scrolls inside the page; its offset must not
              // collapse the notices and leave an empty band above the month.
              collapseMessagesOnScroll: _view == _TasksView.list,
              builder: (context, topInset) => DragTarget<Task>(
                onWillAcceptWithDetails: (details) =>
                    !planner.isTaskPlanned(details.data.id),
                onAcceptWithDetails: (details) {
                  planner.addTaskToDay(details.data.id);
                  HapticHelper.light();
                },
                builder: (context, candidateData, rejectedData) {
                  return switch (_view) {
                    _TasksView.agenda => _buildAgenda(
                      context,
                      provider,
                      topInset,
                    ),
                    _TasksView.list => _buildList(context, provider, topInset),
                  };
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, AppLocalizations l10n) {
    final projects = context.watch<ProjectsProvider>();
    final selectedProject = _selectedProjectId != null
        ? projects.getProjectById(_selectedProjectId!)
        : null;
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchTasks,
      onChanged: (v) {
        _searchDebounce?.cancel();
        _searchDebounce = Timer(const Duration(milliseconds: 200), () {
          if (mounted) {
            setState(() {
              _searchQuery = v.toLowerCase();
              _currentPage = 0;
            });
          }
        });
      },
      onCleared: () {
        _searchDebounce?.cancel();
        setState(() {
          _searchQuery = '';
          _currentPage = 0;
        });
      },
      actions: [
        CollectionToolbarButton(
          icon: Icons.folder_rounded,
          label: selectedProject?.title ?? l10n.allProjects,
          isActive: _selectedProjectId != null,
          onTap: _pickProject,
        ),
        CollectionToolbarButton(
          icon: Icons.filter_alt_outlined,
          label: l10n.filter,
          isActive: _activeFilterCount() > 0,
          badgeCount: _activeFilterCount(),
          onTap: _showAdvancedFilters,
        ),
        CollectionToolbarButton(
          icon: Icons.add_rounded,
          label: l10n.createTask,
          isActive: false,
          onTap: () => _showInlineCreateTask(
            context,
            TaskStatus.pending,
            context.read<TasksProvider>(),
          ),
        ),
      ],
      selector: CollectionSegmentedSelector<_TasksView>(
        segments: [
          ButtonSegment(
            value: _TasksView.list,
            icon: const Icon(Icons.view_list_rounded, size: 16),
            label: Text(l10n.tasksListView),
          ),
          ButtonSegment(
            value: _TasksView.agenda,
            icon: const Icon(Icons.calendar_view_day_rounded, size: 16),
            label: Text(l10n.tasksAgendaView),
          ),
        ],
        selected: {_view},
        onSelectionChanged: (selection) {
          setState(() => _view = selection.first);
        },
      ),
      activeFilters: _buildFilterChips(context),
      onClearFilters: _clearFilters,
      clearLabel: l10n.clear,
    );
  }

  Future<void> _pickProject() async {
    final selected = await showProjectPickerModal(
      context,
      selectedProjectId: _selectedProjectId,
      allowAll: true,
    );
    if (!mounted) return;
    setState(() {
      _selectedProjectId = selected;
      _currentPage = 0;
    });
  }

  Widget _buildList(
    BuildContext context,
    TasksProvider provider,
    double topInset,
  ) {
    final allFiltered = _filteredTasks(provider.tasks)..sort(_compareTasks);
    final totalPages = _pageSize > 0
        ? (allFiltered.length / _pageSize).ceil().clamp(1, 9999)
        : 1;
    final tasks = _paginate(allFiltered);

    if (allFiltered.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: _buildEmptyState(context, provider),
      );
    }

    return RefreshIndicator(
      key: const ValueKey('tasks-list'),
      onRefresh: () => provider.loadTasks(),
      edgeOffset: topInset,
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 12 + topInset, 16, 80),
              itemCount: tasks.length,
              itemBuilder: (context, index) {
                final task = tasks[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _buildTaskCard(context, task, provider),
                );
              },
            ),
          ),
          PaginationControls(
            currentPage: _currentPage,
            totalPages: totalPages,
            totalItems: allFiltered.length,
            pageSize: _pageSize,
            onPageChanged: (p) => setState(() => _currentPage = p),
            onPageSizeChanged: (s) => setState(() {
              _pageSize = s;
              _currentPage = 0;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAgenda(
    BuildContext context,
    TasksProvider provider,
    double topInset,
  ) {
    final tasks = _filteredTasks(provider.tasks).where((task) {
      return task.dueDate != null &&
          !task.isDeleted &&
          task.status != TaskStatus.cancelled;
    }).toList();

    return Padding(
      padding: EdgeInsets.only(top: topInset),
      child: RefreshIndicator(
        onRefresh: provider.loadTasks,
        child: TaskAgendaView(
          selectedDate: _agendaDate,
          tasks: tasks,
          weekStart: _weekStart,
          selectedTaskIds: _selectedTaskIds,
          onDateChanged: (date) {
            if (!mounted) return;
            setState(
              () => _agendaDate = DateTime(date.year, date.month, date.day),
            );
          },
          onSelectTask: (task) {
            HapticHelper.medium();
            setState(() {
              if (_selectedTaskIds.remove(task.id)) {
                if (_selectedTaskIds.isEmpty) _selectionMode = false;
              } else {
                _selectionMode = true;
                _selectedTaskIds.add(task.id);
              }
            });
          },
          onToggleSelect: _selectionMode
              ? (task) => _toggleSelection(task.id)
              : null,
          onOpenTask: (task) =>
              Navigator.pushNamed(context, '/task', arguments: task.id),
          onCreateTaskAt: (date) => _showInlineCreateTask(
            context,
            TaskStatus.pending,
            provider,
            dueDate: date,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, TasksProvider provider) {
    final l10n = AppLocalizations.of(context);
    final query = _searchController.text.trim();
    final hasActiveFilters = _activeFilterCount() > 0;
    if (hasActiveFilters) {
      return AppSearchEmptyState(
        icon: Icons.search_off_rounded,
        title: query.isEmpty ? l10n.noResults : l10n.noResultsForQuery(query),
        message: l10n.adjustFilters,
        actionLabel: l10n.clearFilters,
        actionIcon: Icons.filter_alt_off_rounded,
        onAction: _clearFilters,
      );
    }
    return AppSearchEmptyState(
      icon: Icons.fact_check_rounded,
      title: l10n.allCaughtUp,
      message: l10n.allCaughtUpMessage,
      actionLabel: l10n.createTask,
      actionIcon: Icons.add_rounded,
      onAction: () =>
          _showInlineCreateTask(context, TaskStatus.pending, provider),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    Task task,
    TasksProvider provider,
  ) {
    final l10n = AppLocalizations.of(context);
    return TaskCard(
      task: task,
      action: _selectionMode ? null : TaskDragHandle(task: task),
      isSelected: _selectedTaskIds.contains(task.id),
      onSelect: _selectionMode ? (v) => _toggleSelection(task.id) : null,
      onToggle: _selectionMode
          ? null
          : () => provider.toggleTaskStatus(task.id),
      onTap: () => showTaskInfoSheet(context, task),
      onLongPress: () {
        HapticHelper.medium();
        setState(() {
          if (!_selectionMode) _selectionMode = true;
          _selectedTaskIds.add(task.id);
        });
      },
      onDismissed: () async {
        if (_selectionMode) return;
        final confirm = await showDeleteConfirmation(
          context,
          itemName: task.title,
        );
        if (confirm != true || !context.mounted) return;
        provider.deleteTask(task.id).then((deleted) {
          if (!deleted || !mounted) return;
          showSuccessNotification(
            l10n.taskDeleted,
            actionLabel: l10n.undo,
            onAction: () => provider.restoreTask(task.id),
          );
        });
      },
      onDuplicate: _selectionMode
          ? null
          : () async {
              final result = await provider.duplicateTask(task.id);
              if (result.isSuccess) {
                showSuccessNotification(l10n.taskDuplicated);
              }
            },
      onEdit: _selectionMode
          ? null
          : () => Navigator.pushNamed(context, '/task', arguments: task.id),
      onReschedule: _selectionMode || !task.isActive
          ? null
          : () => _rescheduleTask(context, task, provider),
      onToggleFavorite: _selectionMode
          ? null
          : () => provider.toggleFavorite(task.id),
      onSharePdf: _selectionMode
          ? null
          : () => SingleItemPdfExporter.shareTaskPdf(task),
      onDelete: _selectionMode
          ? null
          : () async {
              final confirm = await showDeleteConfirmation(
                context,
                itemName: task.title,
              );
              if (confirm == true && context.mounted) {
                final deleted = await provider.deleteTask(task.id);
                if (!deleted || !context.mounted) return;
                showSuccessNotification(
                  l10n.taskDeleted,
                  actionLabel: l10n.undo,
                  onAction: () => provider.restoreTask(task.id),
                );
              }
            },
      onMoveToProject: _selectionMode
          ? null
          : (_) => _showMoveTaskToProject(context, task, provider),
    );
  }

  Future<void> _rescheduleTask(
    BuildContext context,
    Task task,
    TasksProvider provider,
  ) async {
    final dueDate = await pickTaskRescheduleDate(context, task);
    if (!mounted || dueDate == null || dueDate == task.dueDate) return;

    final saved = await provider.updateTask(task.copyWith(dueDate: dueDate));
    if (!context.mounted) return;
    if (saved) {
      showSuccessNotification(
        AppLocalizations.of(context).notificationTaskUpdated,
      );
    }
  }

  void _showMoveTaskToProject(
    BuildContext context,
    Task task,
    TasksProvider provider,
  ) {
    final colors = BrainColors.of(context);
    final projects = context.read<ProjectsProvider>().projects;
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(ctx).moveTaskToProject,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ListView.builder(
                  shrinkWrap: true,
                  // One optional "no project" row in front of the list, which
                  // is every project in the app: build them on demand.
                  itemCount: projects.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      if (task.projectId == null) {
                        return const SizedBox.shrink();
                      }
                      return ListTile(
                        leading: Icon(Icons.clear_outlined, color: colors.red),
                        title: Text(
                          AppLocalizations.of(ctx).noProject,
                          style: TextStyle(color: colors.textSecondary),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          final previousProjectId = task.projectId;
                          provider.updateTask(
                            task.copyWith(clearProjectId: true),
                          );
                          unawaited(
                            _syncProjectLink(
                              projectId: previousProjectId,
                              taskId: task.id,
                              linked: false,
                            ),
                          );
                          showSuccessNotification(
                            AppLocalizations.of(ctx).taskMovedToProject(
                              AppLocalizations.of(ctx).noProject,
                            ),
                          );
                        },
                      );
                    }
                    final p = projects[index - 1];
                    return ListTile(
                      leading: Text(
                        p.emoji,
                        style: const TextStyle(fontSize: 20),
                      ),
                      title: Text(
                        p.title,
                        style: TextStyle(
                          color: p.id == task.projectId
                              ? colors.accent
                              : colors.textPrimary,
                        ),
                      ),
                      selected: p.id == task.projectId,
                      onTap: () {
                        Navigator.pop(ctx);
                        final previousProjectId = task.projectId;
                        provider.updateTask(task.copyWith(projectId: p.id));
                        unawaited(
                          _syncProjectLink(
                            projectId: previousProjectId,
                            taskId: task.id,
                            linked: false,
                          ),
                        );
                        unawaited(
                          _syncProjectLink(projectId: p.id, taskId: task.id),
                        );
                        showSuccessNotification(
                          AppLocalizations.of(ctx).taskMovedToProject(p.title),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInlineCreateTask(
    BuildContext context,
    TaskStatus status,
    TasksProvider provider, {
    DateTime? dueDate,
  }) async {
    await showTaskCreateSheet(
      context,
      status,
      provider,
      initialDueDate: dueDate,
    );
  }

  Future<void> _showAdvancedFilters() async {
    final result = await showTaskFilterSheet(
      context,
      initialPriorities: _selectedPriorities,
      initialStatus: _selectedStatus,
      initialDueDateRange: _dueDateRange,
      initialCreatedDateRange: _createdDateRange,
      initialDescription: _onlyWithDescription,
      initialProject: _onlyWithProject,
      initialFavorites: _onlyFavorites,
      initialSort: _sortOption,
    );
    if (!mounted || result == null) return;
    if (result.clearAll) {
      _clearFilters();
      return;
    }
    setState(() {
      _selectedPriorities = result.selectedPriorities;
      _selectedStatus = result.selectedStatus;
      _dueDateRange = result.dueDateRange;
      _createdDateRange = result.createdDateRange;
      _onlyWithDescription = result.onlyWithDescription;
      _onlyWithProject = result.onlyWithProject;
      _onlyFavorites = result.onlyFavorites;
      _sortOption = result.sortOption;
      _currentPage = 0;
    });
  }

  List<Task> _paginate(List<Task> items) {
    final tp = _pageSize > 0 ? (items.length / _pageSize).ceil() : 1;
    if (_currentPage >= tp && tp > 0) _currentPage = (tp - 1).clamp(0, tp - 1);
    final start = _currentPage * _pageSize;
    final end = (start + _pageSize).clamp(0, items.length);
    if (start >= items.length) return [];
    return items.sublist(start, end);
  }

  int _activeFilterCount() {
    var c = 0;
    if (_searchQuery.isNotEmpty) c++;
    if (_selectedPriorities.length != TaskPriority.values.length) c++;
    if (_selectedStatus != null) c++;
    if (_dueDateRange != null) c++;
    if (_createdDateRange != null) c++;
    if (_onlyWithDescription) c++;
    if (_onlyWithProject) c++;
    if (_onlyFavorites) c++;
    if (_selectedProjectId != null) c++;
    return c;
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedPriorities = TaskPriority.values.toSet();
      _selectedStatus = null;
      _dueDateRange = null;
      _createdDateRange = null;
      _onlyWithDescription = false;
      _onlyWithProject = false;
      _onlyFavorites = false;
      _selectedProjectId = null;
      _sortOption = TaskSortOption.priority;
      _currentPage = 0;
    });
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_selectedPriorities.length != TaskPriority.values.length) {
      final labels = _selectedPriorities
          .map(
            (p) => switch (p) {
              TaskPriority.low => l10n.priorityLow,
              TaskPriority.medium => l10n.priorityMedium,
              TaskPriority.high => l10n.priorityHigh,
              TaskPriority.urgent => l10n.priorityUrgent,
            },
          )
          .join(', ');
      chips.add(
        _buildChip(
          '${l10n.filterPriority}: $labels',
          () =>
              setState(() => _selectedPriorities = TaskPriority.values.toSet()),
        ),
      );
    }
    if (_selectedStatus != null) {
      chips.add(
        _buildChip(
          '${l10n.status}: ${_selectedStatus!.label(context)}',
          () => setState(() => _selectedStatus = null),
        ),
      );
    }
    if (_dueDateRange != null) {
      chips.add(
        _buildChip(
          '${l10n.filterDueDate}: ${dateRangeLabel(_dueDateRange!)}',
          () => setState(() => _dueDateRange = null),
        ),
      );
    }
    if (_createdDateRange != null) {
      chips.add(
        _buildChip(
          '${l10n.sortCreatedAt}: ${dateRangeLabel(_createdDateRange!)}',
          () => setState(() => _createdDateRange = null),
        ),
      );
    }
    if (_selectedProjectId != null) {
      final project = context.read<ProjectsProvider>().getProjectById(
        _selectedProjectId!,
      );
      chips.add(
        _buildChip(
          project?.title ?? l10n.project,
          () => setState(() => _selectedProjectId = null),
        ),
      );
    }
    if (_onlyWithDescription) {
      chips.add(
        _buildChip(
          l10n.onlyWithDescription,
          () => setState(() => _onlyWithDescription = false),
        ),
      );
    }
    if (_onlyWithProject) {
      chips.add(
        _buildChip(
          l10n.onlyWithProject,
          () => setState(() => _onlyWithProject = false),
        ),
      );
    }
    if (_onlyFavorites) {
      chips.add(
        _buildChip(
          l10n.favoritesOnly,
          () => setState(() => _onlyFavorites = false),
        ),
      );
    }
    if (_searchQuery.isNotEmpty) {
      chips.add(
        _buildChip('"$_searchQuery"', () {
          _searchController.clear();
          setState(() {
            _searchQuery = '';
            _currentPage = 0;
          });
        }),
      );
    }
    return chips;
  }

  Widget _buildChip(String label, VoidCallback onRemove) {
    final colors = BrainColors.of(context);
    return InputChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onDeleted: onRemove,
      deleteIcon: const Icon(Icons.close, size: 14),
      backgroundColor: colors.card,
      labelStyle: TextStyle(color: colors.textPrimary),
      visualDensity: VisualDensity.compact,
    );
  }

  void _toggleSelection(String taskId) {
    setState(() {
      if (_selectedTaskIds.contains(taskId)) {
        _selectedTaskIds.remove(taskId);
        if (_selectedTaskIds.isEmpty) _selectionMode = false;
      } else {
        _selectedTaskIds.add(taskId);
      }
    });
  }

  void _toggleSelectAll(List<Task> tasks) {
    setState(() {
      final all =
          tasks.isNotEmpty &&
          tasks.every((task) => _selectedTaskIds.contains(task.id));
      if (all) {
        _selectedTaskIds.removeAll(tasks.map((task) => task.id));
        if (_selectedTaskIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedTaskIds.addAll(tasks.map((task) => task.id));
      }
    });
  }

  Future<void> _deleteSelectedTasks(TasksProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final ids = _selectedTaskIds.toList();
    final deleted = await provider.batchDelete(ids);
    if (!deleted || !mounted) return;
    setState(() {
      _selectionMode = false;
      _selectedTaskIds.clear();
    });
    showSuccessNotification(
      l10n.tasksDeleted(ids.length),
      actionLabel: l10n.undo,
      onAction: () {
        for (final id in ids) {
          provider.restoreTask(id);
        }
      },
    );
  }
}
