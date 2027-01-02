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
import '../../utils/notification_service_v2.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/project_picker.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/load_error_screen.dart';
import 'task_agenda_view.dart';
import 'tasks_create_sheet.dart';
import 'tasks_filter_sheet.dart';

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
  bool _selectionMode = false;
  final Set<String> _selectedTaskIds = {};
  late DateTime _agendaDate;
  late final int _weekStart;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _weekStart = context.read<SettingsProvider>().weekStart;
    _agendaDate = _today;
    AppNavigation.registerCreationAction(
      'tasks',
      label: (l10n) => l10n.createTask,
      action: () => _showInlineCreateTask(
        context,
        TaskStatus.pending,
        context.read<TasksProvider>(),
      ),
    );
  }

  @override
  void dispose() {
    AppNavigation.unregisterCreationAction('tasks');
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

  List<Task> _agendaTasks(List<Task> tasks) {
    return tasks.where((task) {
      return _matchesSearch(task) &&
          _matchesPriority(task) &&
          _matchesStatus(task) &&
          _matchesDueDate(task) &&
          _matchesCreatedDate(task) &&
          _matchesDescription(task) &&
          _matchesProject(task) &&
          _matchesFavorites(task) &&
          _matchesSelectedProject(task) &&
          task.dueDate != null &&
          !task.isDeleted &&
          task.status != TaskStatus.cancelled;
    }).toList();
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
        final filteredTasks = _agendaTasks(provider.tasks);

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
              collapseMessagesOnScroll: false,
              builder: (context, topInset) => DragTarget<Task>(
                onWillAcceptWithDetails: (details) =>
                    !planner.isTaskPlanned(details.data.id),
                onAcceptWithDetails: (details) {
                  planner.addTaskToDay(details.data.id);
                  HapticHelper.light();
                },
                builder: (context, candidateData, rejectedData) =>
                    _buildAgenda(context, provider, topInset),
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
            });
          }
        });
      },
      onCleared: () {
        _searchDebounce?.cancel();
        setState(() => _searchQuery = '');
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
      ],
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
    setState(() => _selectedProjectId = selected);
  }

  Widget _buildAgenda(
    BuildContext context,
    TasksProvider provider,
    double topInset,
  ) {
    return Padding(
      padding: EdgeInsets.only(top: topInset),
      child: RefreshIndicator(
        onRefresh: provider.loadTasks,
        child: TaskAgendaView(
          selectedDate: _agendaDate,
          tasks: _agendaTasks(provider.tasks),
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
    });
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
          setState(() => _searchQuery = '');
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