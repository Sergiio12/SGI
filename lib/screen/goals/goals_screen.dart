// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/routes.dart';
import '../../models/goal.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../providers/goals_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/bulk_pdf_exporter.dart';
import '../../utils/bulk_excel_exporter.dart';
import '../../utils/goal_schedule.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/single_item_pdf_exporter.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/goal_card.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/pagination_bar.dart';
import '../../widgets/search_field.dart';
import 'widgets/goals_overview.dart';
import '../../widgets/app_chrome.dart';

enum _GoalSortBy { updatedAt, title, progress, target }

enum _ProgressFilter { all, notStarted, inProgress, completed, behind }

enum _GoalsView { list, board }

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _searchDebounce;
  late GoalHorizon _selectedHorizon;
  int? _yearFilter;
  _GoalsView _view = _GoalsView.list;
  _GoalSortBy _sortBy = _GoalSortBy.updatedAt;
  Set<String> _selectedTagIds = {};
  _ProgressFilter _progressFilter = _ProgressFilter.all;
  String? _selectedProjectId;
  bool _selectionMode = false;
  final Set<String> _selectedGoalIds = {};
  int _othersPage = 0;
  int _othersPageSize = 10;

  @override
  void initState() {
    super.initState();
    AppNavigation.registerCreationAction(
      'goals',
      label: (l10n) => l10n.createGoal,
      action: () => Navigator.pushNamed(context, '/goal'),
    );
    final settings = context.read<SettingsProvider>();
    _sortBy = settings.screenDefault('goals_sort') == 'title'
        ? _GoalSortBy.title
        : _GoalSortBy.updatedAt;
    _view = settings.screenDefault('goals_view') == 'board'
        ? _GoalsView.board
        : _GoalsView.list;
    _selectedHorizon = GoalHorizon.values.firstWhere(
      (horizon) => context.read<GoalsProvider>().goals.any(
        (goal) => goal.horizon == horizon,
      ),
      orElse: () => GoalHorizon.monthly,
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('goals');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<GoalsProvider, ProjectsProvider, TasksProvider>(
      builder: (context, goalsProvider, projectsProvider, tasksProvider, _) {
        if (goalsProvider.loadFailed) {
          return LoadErrorView(
            compact: true,
            onRetry: () => goalsProvider.loadGoals(),
          );
        }
        if (!goalsProvider.isLoaded) return const SkeletonList();
        final tagsProvider = context.watch<TagsProvider>();
        final allGoals = goalsProvider.goals;
        final years =
            allGoals.map((goal) => goal.updatedAt.year).toSet().toList()
              ..sort((a, b) => b.compareTo(a));
        final yearGoals = allGoals
            .where(
              (goal) =>
                  _yearFilter == null || goal.updatedAt.year == _yearFilter,
            )
            .toList();
        final query = _searchController.text.trim();
        final hasFilters = _activeFilterCount() > 0;

        final filtered = allGoals.where((goal) {
          if (_yearFilter != null && goal.updatedAt.year != _yearFilter) {
            return false;
          }
          if (_searchQuery.isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            if (!goal.title.toLowerCase().contains(q) &&
                !goal.description.toLowerCase().contains(q) &&
                !goal.metricLabel.toLowerCase().contains(q)) {
              return false;
            }
          }
          if (_selectedTagIds.isNotEmpty) {
            if (!goal.tags.any((t) => _selectedTagIds.contains(t))) {
              return false;
            }
          }
          switch (_progressFilter) {
            case _ProgressFilter.notStarted:
              if (goal.progress > 0) return false;
            case _ProgressFilter.inProgress:
              if (goal.progress <= 0 || goal.progress >= 1) return false;
            case _ProgressFilter.completed:
              if (goal.progress < 1) return false;
            case _ProgressFilter.behind:
              if (!GoalSchedule.current(goal.horizon).isBehind(goal.progress)) {
                return false;
              }
            case _ProgressFilter.all:
              break;
          }
          if (_selectedProjectId != null &&
              !goal.projectIds.contains(_selectedProjectId)) {
            return false;
          }
          return true;
        }).toList()..sort(_compareGoals);

        final horizonGoals = filtered
            .where((goal) => goal.horizon == _selectedHorizon)
            .toList();
        final tasksByGoal = <String, List<Task>>{};
        for (final task in tasksProvider.tasks) {
          if (task.isDeleted) continue;
          for (final goalId in task.linkedGoalIds) {
            tasksByGoal.putIfAbsent(goalId, () => []).add(task);
          }
        }

        return SelectionScaffold(
          count: _selectedGoalIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              horizonGoals.isNotEmpty &&
              horizonGoals.every((goal) => _selectedGoalIds.contains(goal.id)),
          onSelectAll: () => _toggleSelectAll(horizonGoals),
          actions: [
            SelectionAction(
              icon: Icons.picture_as_pdf_outlined,
              label: AppLocalizations.of(context).sharePdf,
              onPressed: () {
                final selected = goalsProvider.goals
                    .where((goal) => _selectedGoalIds.contains(goal.id))
                    .toList();
                unawaited(BulkPdfExporter.shareGoalsPdf(selected));
              },
            ),
            SelectionAction(
              icon: Icons.table_view_outlined,
              label: AppLocalizations.of(context).exportExcel,
              color: BrainColors.of(context).green,
              onPressed: () {
                final selected = goalsProvider.goals
                    .where((goal) => _selectedGoalIds.contains(goal.id))
                    .toList();
                unawaited(BulkExcelExporter.shareGoalsExcel(selected));
              },
            ),
            SelectionAction(
              icon: Icons.delete_outline,
              label: AppLocalizations.of(context).delete,
              color: BrainColors.of(context).red,
              onPressed: () => _deleteSelected(goalsProvider),
            ),
          ],
          child: ResponsiveContent(
            child: CollectionTopLayout(
              tipScreenId: 'goals',
              header: _buildFilterBar(),
              collapseMessagesOnScroll: _view != _GoalsView.board,
              builder: (context, topInset) => GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                child: _view == _GoalsView.board
                    ? _buildGoalsBoard(
                        context,
                        goalsProvider,
                        projectsProvider,
                        filtered,
                        topInset,
                      )
                    : _buildDashboard(
                        context,
                        goalsProvider,
                        projectsProvider,
                        tasksProvider,
                        tagsProvider,
                        yearGoals,
                        filtered,
                        horizonGoals,
                        tasksByGoal,
                        years,
                        query,
                        hasFilters,
                        topInset,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  int _compareGoals(Goal a, Goal b) {
    switch (_sortBy) {
      case _GoalSortBy.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _GoalSortBy.progress:
        return a.progress.compareTo(b.progress);
      case _GoalSortBy.target:
        return a.targetValue.compareTo(b.targetValue);
      case _GoalSortBy.updatedAt:
        return b.updatedAt.compareTo(a.updatedAt);
    }
  }

  Widget _buildDashboard(
    BuildContext context,
    GoalsProvider goalsProvider,
    ProjectsProvider projectsProvider,
    TasksProvider tasksProvider,
    TagsProvider tagsProvider,
    List<Goal> yearGoals,
    List<Goal> filtered,
    List<Goal> horizonGoals,
    Map<String, List<Task>> tasksByGoal,
    List<int> years,
    String query,
    bool hasFilters,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final completed = yearGoals.where((goal) => goal.progress >= 1).length;
    final inProgress = yearGoals
        .where((goal) => goal.progress > 0 && goal.progress < 1)
        .length;
    final pending = yearGoals.where((goal) => goal.progress <= 0).length;
    final averageProgress = yearGoals.isEmpty
        ? 0.0
        : yearGoals.fold<double>(0, (sum, goal) => sum + goal.progress) /
              yearGoals.length;

    Goal? mainGoal;
    if (horizonGoals.isNotEmpty) {
      final favorites = horizonGoals.where((goal) => goal.isFavorite).toList();
      final candidates = favorites.isNotEmpty ? favorites : horizonGoals;
      mainGoal = candidates.firstWhere(
        (goal) => (tasksByGoal[goal.id] ?? const <Task>[]).isNotEmpty,
        orElse: () => candidates.first,
      );
    }
    final otherGoals = horizonGoals
        .where((goal) => goal.id != mainGoal?.id)
        .toList();
    final otherTotalPages = (otherGoals.length / _othersPageSize)
        .ceil()
        .clamp(1, 9999)
        .toInt();
    final otherPage = _othersPage.clamp(0, otherTotalPages - 1).toInt();
    final otherStart = otherPage * _othersPageSize;
    final otherEnd = (otherStart + _othersPageSize)
        .clamp(0, otherGoals.length)
        .toInt();
    final pageOthers = otherGoals.sublist(otherStart, otherEnd);
    final completedInHorizon = horizonGoals
        .where((goal) => goal.progress >= 1)
        .length;

    return RefreshIndicator(
      onRefresh: goalsProvider.loadGoals,
      edgeOffset: topInset,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 6, 16, 96),
        children: [
          GoalsOverviewHero(
            progress: averageProgress,
            completed: completed,
            inProgress: inProgress,
            pending: pending,
            years: years,
            selectedYear: _yearFilter,
            onYearChanged: (year) => setState(() => _yearFilter = year),
            onStatistics: () =>
                Navigator.pushNamed(context, AppRoutes.statsGoals),
          ),
          const SizedBox(height: 14),
          GoalsHorizonTabs(
            selected: _selectedHorizon,
            counts: {
              for (final horizon in GoalHorizon.values)
                horizon: filtered
                    .where((goal) => goal.horizon == horizon)
                    .length,
            },
            onChanged: (horizon) => setState(() {
              _selectedHorizon = horizon;
              _othersPage = 0;
            }),
          ),
          const SizedBox(height: 20),
          if (horizonGoals.isEmpty)
            _buildEmptyState(
              context,
              hasFilters: hasFilters,
              title: hasFilters
                  ? (query.isEmpty
                        ? l10n.noResults
                        : l10n.noResultsForQuery(query))
                  : (filtered.any((goal) => goal.horizon != _selectedHorizon)
                        ? l10n.goalsHorizonEmpty
                        : l10n.defineAGoal),
              message: hasFilters
                  ? l10n.financeNoResultsMsg
                  : l10n.goalsEmptySubtitle,
            )
          else ...[
            _buildSectionHeader(
              context,
              l10n.goalsFeatured,
              completed: completedInHorizon,
              total: horizonGoals.length,
            ),
            const SizedBox(height: 10),
            if (mainGoal != null)
              GoalFocusCard(
                goal: mainGoal,
                tasks: tasksByGoal[mainGoal.id] ?? const <Task>[],
                tag: _firstTag(tagsProvider, mainGoal),
                projectCount: projectsProvider
                    .getProjectsByGoal(mainGoal.id)
                    .length,
                isSelected: _selectedGoalIds.contains(mainGoal.id),
                selectionMode: _selectionMode,
                onTap: () => _selectionMode
                    ? _toggleSelection(mainGoal!.id)
                    : _openGoal(mainGoal!),
                onLongPress: () => _selectGoal(mainGoal!),
                onToggleTask: (task) => tasksProvider.toggleTaskStatus(task.id),
                onOpenTask: (task) =>
                    Navigator.pushNamed(context, '/task', arguments: task.id),
              ),
            if (otherGoals.isNotEmpty) ...[
              const SizedBox(height: 18),
              _buildSectionHeader(context, l10n.goalsOthers),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 10.0;
                  final columns = constraints.maxWidth >= 760 ? 2 : 1;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 0,
                    children: [
                      for (final goal in pageOthers)
                        SizedBox(
                          width: width,
                          child: GoalCompactTile(
                            goal: goal,
                            tag: _firstTag(tagsProvider, goal),
                            isSelected: _selectedGoalIds.contains(goal.id),
                            onTap: () => _selectionMode
                                ? _toggleSelection(goal.id)
                                : _openGoal(goal),
                            onLongPress: () => _selectGoal(goal),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (otherTotalPages > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PaginationControls(
                    currentPage: otherPage,
                    totalPages: otherTotalPages,
                    totalItems: otherGoals.length,
                    pageSize: _othersPageSize,
                    onPageChanged: (page) => setState(() => _othersPage = page),
                    onPageSizeChanged: (size) => setState(() {
                      _othersPageSize = size;
                      _othersPage = 0;
                    }),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            GoalsMotivationBanner(
              completed: completedInHorizon,
              total: horizonGoals.length,
              onTap: () => Navigator.pushNamed(context, AppRoutes.statsGoals),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required bool hasFilters,
    required String title,
    required String message,
  }) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 300,
      child: AppSearchEmptyState(
        icon: hasFilters
            ? Icons.search_off_rounded
            : Icons.track_changes_rounded,
        title: title,
        message: message,
        actionLabel: hasFilters ? l10n.clearFilters : l10n.createGoal,
        actionIcon: hasFilters
            ? Icons.filter_alt_off_rounded
            : Icons.add_rounded,
        onAction: hasFilters
            ? _clearFilters
            : () => Navigator.pushNamed(context, '/goal'),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    int? completed,
    int? total,
  }) {
    final colors = BrainColors.of(context);
    final ratio = (completed != null && total != null && total > 0)
        ? completed / total
        : 0.0;
    return Row(
      children: [
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (completed != null && total != null) ...[
          Text(
            '$completed / $total',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 52,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                backgroundColor: colors.border.withValues(alpha: 0.55),
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Tag? _firstTag(TagsProvider tags, Goal goal) {
    for (final id in goal.tags) {
      final tag = tags.getById(id);
      if (tag != null) return tag;
    }
    return null;
  }

  void _openGoal(Goal goal) {
    Navigator.pushNamed(context, '/goal', arguments: goal.id);
  }

  void _selectGoal(Goal goal) {
    HapticHelper.medium();
    setState(() {
      _selectionMode = true;
      _selectedGoalIds.add(goal.id);
    });
  }

  void _duplicateGoal(BuildContext context, Goal goal) async {
    final provider = context.read<GoalsProvider>();
    final projects = context.read<ProjectsProvider>();
    final result = await provider.duplicateGoal(goal.id);
    // The provider shows its own error; only claim success when there is one.
    if (!result.isSuccess) return;
    final copy = result.unwrap();
    for (final projectId in copy.projectIds) {
      await projects.syncGoalLink(projectId: projectId, goalId: copy.id);
    }
    if (context.mounted) {
      showSuccessNotification(AppLocalizations.of(context).goalDuplicated);
    }
  }

  Widget _buildGoalsBoard(
    BuildContext context,
    GoalsProvider goalsProvider,
    ProjectsProvider projectsProvider,
    List<Goal> filtered,
    double topInset,
  ) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (filtered.isEmpty) {
      final hasFilters = _activeFilterCount() > 0;
      final query = _searchController.text.trim();
      return RefreshIndicator(
        onRefresh: goalsProvider.loadGoals,
        edgeOffset: topInset,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, topInset + 6, 16, 80),
          children: [
            _buildEmptyState(
              context,
              hasFilters: hasFilters,
              title: hasFilters
                  ? (query.isEmpty
                        ? l10n.noResults
                        : l10n.noResultsForQuery(query))
                  : l10n.defineAGoal,
              message: hasFilters
                  ? l10n.financeNoResultsMsg
                  : l10n.goalsEmptySubtitle,
            ),
          ],
        ),
      );
    }
    final monthly = filtered
        .where((goal) => goal.horizon == GoalHorizon.monthly)
        .toList();
    final quarterly = filtered
        .where((goal) => goal.horizon == GoalHorizon.quarterly)
        .toList();
    final yearly = filtered
        .where((goal) => goal.horizon == GoalHorizon.yearly)
        .toList();
    final columns = <({GoalHorizon horizon, List<Goal> goals})>[
      if (monthly.isNotEmpty) (horizon: GoalHorizon.monthly, goals: monthly),
      if (quarterly.isNotEmpty)
        (horizon: GoalHorizon.quarterly, goals: quarterly),
      if (yearly.isNotEmpty) (horizon: GoalHorizon.yearly, goals: yearly),
    ];
    return RefreshIndicator(
      onRefresh: () => goalsProvider.loadGoals(),
      edgeOffset: topInset,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 80),
        children: [
          for (final column in columns)
            SizedBox(
              width: 300,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CollectionSectionHeader(
                      title: column.horizon.labelOf(l10n),
                      count: column.goals.length,
                      color: switch (column.horizon) {
                        GoalHorizon.monthly => colors.green,
                        GoalHorizon.quarterly => colors.accent,
                        GoalHorizon.yearly => colors.blue,
                      },
                      icon: switch (column.horizon) {
                        GoalHorizon.monthly => Icons.calendar_view_month,
                        GoalHorizon.quarterly => Icons.view_week_outlined,
                        GoalHorizon.yearly => Icons.event_available_outlined,
                      },
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final goal in column.goals)
                            _goalCard(context, goal, projectsProvider),
                        ],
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

  Widget _goalCard(
    BuildContext context,
    Goal goal,
    ProjectsProvider projectsProvider,
  ) {
    return GoalCard(
      goal: goal,
      projectCount: projectsProvider.getProjectsByGoal(goal.id).length,
      isSelected: _selectedGoalIds.contains(goal.id),
      onSelect: _selectionMode ? (v) => _toggleSelection(goal.id) : null,
      onTap: () => Navigator.pushNamed(context, '/goal', arguments: goal.id),
      onLongPress: () {
        setState(() {
          if (!_selectionMode) _selectionMode = true;
          _selectedGoalIds.add(goal.id);
        });
      },
      onEdit: _selectionMode
          ? null
          : () => Navigator.pushNamed(context, '/goal', arguments: goal.id),
      onDuplicate: _selectionMode ? null : () => _duplicateGoal(context, goal),
      onToggleFavorite: _selectionMode
          ? null
          : () => context.read<GoalsProvider>().toggleFavorite(goal.id),
      onSharePdf: _selectionMode
          ? null
          : () => SingleItemPdfExporter.shareGoalPdf(goal),
      onDelete: _selectionMode ? null : () => _deleteGoal(context, goal),
    );
  }

  Future<void> _deleteGoal(BuildContext context, Goal goal) async {
    final l10n = AppLocalizations.of(context);
    final goals = context.read<GoalsProvider>();
    final confirm = await showDeleteConfirmation(context, itemName: goal.title);
    if (confirm == true) {
      final gid = goal.id;
      final deleted = await goals.deleteGoal(gid);
      if (deleted && context.mounted) {
        showSuccessNotification(
          l10n.goalDeleted,
          actionLabel: l10n.undo,
          onAction: () => goals.restoreGoal(gid),
        );
      }
    }
  }

  void _toggleSelection(String goalId) {
    setState(() {
      if (_selectedGoalIds.contains(goalId)) {
        _selectedGoalIds.remove(goalId);
        if (_selectedGoalIds.isEmpty) _selectionMode = false;
      } else {
        _selectedGoalIds.add(goalId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedGoalIds.clear();
    });
  }

  void _toggleSelectAll(List<Goal> goals) {
    setState(() {
      final all =
          goals.isNotEmpty &&
          goals.every((goal) => _selectedGoalIds.contains(goal.id));
      if (all) {
        _selectedGoalIds.removeAll(goals.map((goal) => goal.id));
        if (_selectedGoalIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedGoalIds.addAll(goals.map((goal) => goal.id));
      }
    });
  }

  Future<void> _deleteSelected(GoalsProvider provider) async {
    final ids = _selectedGoalIds.toList();
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final deleted = await provider.batchDelete(ids);
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      '${ids.length} ${l10n.goalsDeleted}',
      actionLabel: l10n.undo,
      onAction: () {
        for (final id in ids) {
          provider.restoreGoal(id);
        }
      },
    );
  }

  Widget _buildFilterBar() {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchInGoals,
      onChanged: (v) {
        _searchDebounce?.cancel();
        _searchDebounce = Timer(const Duration(milliseconds: 200), () {
          if (mounted) setState(() => _searchQuery = v.toLowerCase());
        });
      },
      onCleared: () {
        _searchDebounce?.cancel();
        setState(() => _searchQuery = '');
      },
      actions: [
        CollectionToolbarButton(
          icon: _view == _GoalsView.list
              ? Icons.view_kanban_outlined
              : Icons.view_agenda_outlined,
          label: _view == _GoalsView.list
              ? l10n.settingsViewBoard
              : l10n.listView,
          isActive: _view == _GoalsView.board,
          onTap: _toggleView,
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

  void _toggleView() {
    final next = _view == _GoalsView.list ? _GoalsView.board : _GoalsView.list;
    setState(() => _view = next);
    context.read<SettingsProvider>().setScreenDefault(
      'goals_view',
      next == _GoalsView.board ? 'board' : 'list',
    );
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _yearFilter = null;
      _selectedTagIds = {};
      _progressFilter = _ProgressFilter.all;
      _selectedProjectId = null;
      _sortBy = _GoalSortBy.updatedAt;
    });
  }

  int _activeFilterCount() {
    var count = 0;
    if (_searchQuery.isNotEmpty) count++;
    if (_selectedTagIds.isNotEmpty) count++;
    if (_progressFilter != _ProgressFilter.all) count++;
    if (_selectedProjectId != null) count++;
    if (_yearFilter != null) count++;
    return count;
  }

  Future<void> _showAdvancedFilters() async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final selectedTagIds = _selectedTagIds.toSet();
    var progressFilter = _progressFilter;
    var selectedProjectId = _selectedProjectId;
    var localSort = _sortBy;

    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.label_outline_rounded,
              title: l10n.tags,
              actionLabel: l10n.all,
              onAction: () => setModalState(selectedTagIds.clear),
              child: Consumer<TagsProvider>(
                builder: (context, tagsProvider, _) {
                  final allTags = tagsProvider.tags;
                  if (allTags.isEmpty) {
                    return Text(
                      l10n.goalNoTagsAvailable,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                      ),
                    );
                  }
                  return Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final tag in allTags)
                        CollectionFilterOptionChip(
                          label: tag.name,
                          color: tag.color,
                          selected: selectedTagIds.contains(tag.id),
                          onTap: () => setModalState(() {
                            if (!selectedTagIds.remove(tag.id)) {
                              selectedTagIds.add(tag.id);
                            }
                          }),
                        ),
                    ],
                  );
                },
              ),
            ),
            CollectionFilterSection(
              icon: Icons.trending_up_rounded,
              title: l10n.goalsProgress,
              actionLabel: l10n.all,
              onAction: () =>
                  setModalState(() => progressFilter = _ProgressFilter.all),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final filter in _ProgressFilter.values)
                    CollectionFilterOptionChip(
                      label: _progressFilterLabel(filter, l10n),
                      color: colors.accent,
                      selected: progressFilter == filter,
                      onTap: () => setModalState(() => progressFilter = filter),
                    ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.folder_outlined,
              title: l10n.project,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => selectedProjectId = null),
              child: Consumer<ProjectsProvider>(
                builder: (context, projectsProvider, _) {
                  final projects = projectsProvider.projects;
                  if (projects.isEmpty) {
                    return Text(
                      l10n.emptyState,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                      ),
                    );
                  }
                  return Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      CollectionFilterOptionChip(
                        label: l10n.all,
                        color: colors.accent,
                        selected: selectedProjectId == null,
                        onTap: () =>
                            setModalState(() => selectedProjectId = null),
                      ),
                      for (final project in projects)
                        CollectionFilterOptionChip(
                          emoji: project.emoji,
                          label: project.title,
                          color: Color(project.colorValue),
                          selected: selectedProjectId == project.id,
                          onTap: () => setModalState(
                            () => selectedProjectId =
                                selectedProjectId == project.id
                                ? null
                                : project.id,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            CollectionFilterSection(
              icon: Icons.sort_rounded,
              title: l10n.sortBy,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  CollectionFilterOptionChip(
                    label: l10n.itemUpdated,
                    color: colors.accent,
                    selected: localSort == _GoalSortBy.updatedAt,
                    onTap: () =>
                        setModalState(() => localSort = _GoalSortBy.updatedAt),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: localSort == _GoalSortBy.title,
                    onTap: () =>
                        setModalState(() => localSort = _GoalSortBy.title),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.progress,
                    color: colors.accent,
                    selected: localSort == _GoalSortBy.progress,
                    onTap: () =>
                        setModalState(() => localSort = _GoalSortBy.progress),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.goal,
                    color: colors.accent,
                    selected: localSort == _GoalSortBy.target,
                    onTap: () =>
                        setModalState(() => localSort = _GoalSortBy.target),
                  ),
                ],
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
      _selectedTagIds = selectedTagIds;
      _progressFilter = progressFilter;
      _selectedProjectId = selectedProjectId;
      _sortBy = localSort;
    });
  }

  String _progressFilterLabel(_ProgressFilter filter, AppLocalizations l10n) {
    switch (filter) {
      case _ProgressFilter.all:
        return l10n.all;
      case _ProgressFilter.notStarted:
        return l10n.goalNotStarted;
      case _ProgressFilter.inProgress:
        return l10n.goalInProgress;
      case _ProgressFilter.completed:
        return l10n.statusCompleted;
      case _ProgressFilter.behind:
        return l10n.goalBehindSchedule;
    }
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_searchQuery.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '"$_searchQuery"',
          onRemove: () {
            _searchController.clear();
            setState(() => _searchQuery = '');
          },
        ),
      );
    }
    if (_selectedTagIds.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '${l10n.tags}: ${_selectedTagIds.length}',
          onRemove: () {
            setState(() => _selectedTagIds = {});
          },
        ),
      );
    }
    if (_progressFilter != _ProgressFilter.all) {
      chips.add(
        CollectionActiveFilterChip(
          label: _progressFilterLabel(_progressFilter, l10n),
          onRemove: () {
            setState(() => _progressFilter = _ProgressFilter.all);
          },
        ),
      );
    }
    if (_selectedProjectId != null) {
      chips.add(
        CollectionActiveFilterChip(
          label: l10n.project,
          onRemove: () {
            setState(() => _selectedProjectId = null);
          },
        ),
      );
    }
    if (_yearFilter != null) {
      chips.add(
        CollectionActiveFilterChip(
          label: '$_yearFilter',
          onRemove: () {
            setState(() => _yearFilter = null);
          },
        ),
      );
    }
    return chips;
  }
}
