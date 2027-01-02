// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/routes.dart';
import '../../models/project.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../providers/goals_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/item_context_menu.dart';
import '../../widgets/project_card.dart';
import '../../widgets/responsive_content.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/project_rules.dart';
import '../../utils/search_text.dart';
import '../../utils/single_item_pdf_exporter.dart';
import '../../utils/status_helpers.dart';
import '../../utils/bulk_excel_exporter.dart';
import '../../utils/bulk_pdf_exporter.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/search_field.dart';
import 'widgets/projects_overview.dart';
import '../../widgets/app_chrome.dart';

enum _ProjectSortBy { updatedAt, title, deadline, progress, priority }

enum _ProjectsView { list, board }

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _searchInput = '';
  Timer? _searchDebounce;
  ProjectStatus? _statusFilter;
  _ProjectsView _view = _ProjectsView.list;
  Set<TaskPriority> _selectedPriorities = TaskPriority.values.toSet();
  bool _onlyFavorites = false;
  String? _selectedGoalId;
  Set<String> _selectedTagIds = {};
  _ProjectSortBy _sortBy = _ProjectSortBy.updatedAt;
  bool _sortAscending = false;
  bool _selectionMode = false;
  final Set<String> _selectedProjectIds = {};
  late final PageController _carouselController;
  int _carouselIndex = 0;
  bool _showAllProjects = false;
  late final SettingsProvider _settings;
  late String _lastSettingsView;
  late String _lastSettingsSort;

  @override
  void initState() {
    super.initState();
    _carouselController = PageController(viewportFraction: 0.84);
    AppNavigation.registerCreationAction(
      'projects',
      label: (l10n) => l10n.createProject,
      action: () => Navigator.pushNamed(context, '/project'),
    );
    _settings = context.read<SettingsProvider>();
    _lastSettingsView = _settings.screenDefault('projects_view');
    _lastSettingsSort = _settings.screenDefault('projects_sort');
    _view = _lastSettingsView == 'board'
        ? _ProjectsView.board
        : _ProjectsView.list;
    _sortBy = _lastSettingsSort == 'title'
        ? _ProjectSortBy.title
        : _ProjectSortBy.updatedAt;
    // Title preference reads A-Z by default; updated reads newest first.
    _sortAscending = _sortBy == _ProjectSortBy.title;
    _settings.addListener(_onSettingsChanged);
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final viewPref = _settings.screenDefault('projects_view');
    final sortPref = _settings.screenDefault('projects_sort');
    if (viewPref == _lastSettingsView && sortPref == _lastSettingsSort) return;
    var sortChanged = false;
    setState(() {
      if (viewPref != _lastSettingsView) {
        _lastSettingsView = viewPref;
        _view = viewPref == 'board' ? _ProjectsView.board : _ProjectsView.list;
      }
      if (sortPref != _lastSettingsSort) {
        _lastSettingsSort = sortPref;
        _sortBy = sortPref == 'title'
            ? _ProjectSortBy.title
            : _ProjectSortBy.updatedAt;
        _sortAscending = _sortBy == _ProjectSortBy.title;
        sortChanged = true;
      }
    });
    if (sortChanged) _resetCarousel();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _searchDebounce?.cancel();
    _searchController.dispose();
    _carouselController.dispose();
    AppNavigation.unregisterCreationAction('projects');
    super.dispose();
  }

  int _activeFilterCount({bool includeStatus = true}) {
    var c = 0;
    if (_searchQuery.isNotEmpty) c++;
    if (includeStatus && _statusFilter != null) c++;
    if (_selectedPriorities.length != TaskPriority.values.length) c++;
    if (_onlyFavorites) c++;
    if (_selectedGoalId != null) c++;
    if (_selectedTagIds.isNotEmpty) c++;
    return c;
  }

  bool _hasNonStatusFilters() =>
      _searchQuery.isNotEmpty ||
      _selectedPriorities.length != TaskPriority.values.length ||
      _onlyFavorites ||
      _selectedGoalId != null ||
      _selectedTagIds.isNotEmpty;

  void _clearSelectionInState() {
    _selectedProjectIds.clear();
    _selectionMode = false;
  }

  void _clearFilters() {
    final defaultSort = _lastSettingsSort == 'title'
        ? _ProjectSortBy.title
        : _ProjectSortBy.updatedAt;
    setState(() {
      _searchQuery = '';
      _searchInput = '';
      _searchController.clear();
      _statusFilter = null;
      _selectedPriorities = TaskPriority.values.toSet();
      _onlyFavorites = false;
      _selectedGoalId = null;
      _selectedTagIds = {};
      _sortBy = defaultSort;
      _sortAscending = defaultSort == _ProjectSortBy.title;
      _showAllProjects = false;
      _clearSelectionInState();
    });
    _resetCarousel();
  }

  Map<String, String> _projectTagNames(BuildContext context) => {
    for (final tag in context.read<TagsProvider>().tags) tag.id: tag.name,
  };

  void _resetCarousel() {
    _carouselIndex = 0;
    if (_carouselController.hasClients) {
      _carouselController.jumpToPage(0);
    }
  }

  void _setStatusFilter(ProjectStatus? status) {
    if (_statusFilter == status) return;
    setState(() {
      _statusFilter = status;
      _showAllProjects = false;
      _clearSelectionInState();
    });
    _resetCarousel();
  }

  Widget _buildFilterBar() {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchInProjects,
      onChanged: (v) {
        _searchDebounce?.cancel();
        // Changing the search narrows what is visible: drop any selection at
        // once so it can never act on a project that is about to disappear.
        if (_selectionMode || _selectedProjectIds.isNotEmpty) {
          setState(_clearSelectionInState);
        }
        _searchDebounce = Timer(const Duration(milliseconds: 200), () {
          if (!mounted) return;
          setState(() {
            _searchInput = v.trim();
            _searchQuery = normalizeSearchText(_searchInput);
            _showAllProjects = false;
            _clearSelectionInState();
          });
          _resetCarousel();
        });
      },
      onCleared: () {
        _searchDebounce?.cancel();
        setState(() {
          _searchController.clear();
          _searchInput = '';
          _searchQuery = '';
          _showAllProjects = false;
          _clearSelectionInState();
        });
        _resetCarousel();
      },
      actions: [
        CollectionToolbarButton(
          icon: _view == _ProjectsView.list
              ? Icons.view_kanban_outlined
              : Icons.view_agenda_outlined,
          label: _view == _ProjectsView.list
              ? l10n.settingsViewBoard
              : l10n.listView,
          isActive: _view == _ProjectsView.board,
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
    final next = _view == _ProjectsView.list
        ? _ProjectsView.board
        : _ProjectsView.list;
    final pref = next == _ProjectsView.board ? 'board' : 'list';
    setState(() => _view = next);
    _lastSettingsView = pref;
    unawaited(_settings.setScreenDefault('projects_view', pref));
  }

  Future<void> _showAdvancedFilters() async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final localPriorities = Set<TaskPriority>.from(_selectedPriorities);
    var localFavorites = _onlyFavorites;
    var localGoalId = _selectedGoalId;
    final localTagIds = Set<String>.from(_selectedTagIds);
    var localSort = _sortBy;
    var localAscending = _sortAscending;
    final goals = context.read<GoalsProvider>().goals;
    final tags = context.read<TagsProvider>().getTags(TagType.project);

    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.flag_rounded,
              title: l10n.sortPriority,
              actionLabel: l10n.all,
              onAction: () => setModalState(
                () => localPriorities
                  ..clear()
                  ..addAll(TaskPriority.values),
              ),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final priority in TaskPriority.values)
                    CollectionFilterOptionChip(
                      label: switch (priority) {
                        TaskPriority.low => l10n.priorityLow,
                        TaskPriority.medium => l10n.priorityMedium,
                        TaskPriority.high => l10n.priorityHigh,
                        TaskPriority.urgent => l10n.priorityUrgent,
                      },
                      color: projectPriorityColor(priority, colors),
                      selected: localPriorities.contains(priority),
                      onTap: () => setModalState(() {
                        if (!localPriorities.remove(priority)) {
                          localPriorities.add(priority);
                        }
                      }),
                    ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.track_changes_rounded,
              title: l10n.goals,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => localGoalId = null),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  CollectionFilterOptionChip(
                    label: l10n.all,
                    color: colors.accent,
                    selected: localGoalId == null,
                    onTap: () => setModalState(() => localGoalId = null),
                  ),
                  for (final goal in goals)
                    CollectionFilterOptionChip(
                      label: goal.title,
                      color: Color(goal.colorValue),
                      selected: localGoalId == goal.id,
                      onTap: () => setModalState(
                        () => localGoalId = localGoalId == goal.id
                            ? null
                            : goal.id,
                      ),
                    ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.label_outline_rounded,
              title: l10n.tags,
              actionLabel: l10n.all,
              onAction: () => setModalState(localTagIds.clear),
              child: tags.isEmpty
                  ? Text(
                      l10n.goalNoTagsAvailable,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                      ),
                    )
                  : Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final tag in tags)
                          CollectionFilterOptionChip(
                            label: tag.name,
                            color: tag.color,
                            selected: localTagIds.contains(tag.id),
                            onTap: () => setModalState(() {
                              if (!localTagIds.remove(tag.id)) {
                                localTagIds.add(tag.id);
                              }
                            }),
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
                    setModalState(() => localFavorites = value),
              ),
            ),
            CollectionFilterSection(
              icon: Icons.sort_rounded,
              title: l10n.sortBy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final option in _ProjectSortBy.values)
                        CollectionFilterOptionChip(
                          label: switch (option) {
                            _ProjectSortBy.updatedAt => l10n.itemUpdated,
                            _ProjectSortBy.title => l10n.sortTitle,
                            _ProjectSortBy.deadline => l10n.dueDate,
                            _ProjectSortBy.progress => l10n.progress,
                            _ProjectSortBy.priority => l10n.sortPriority,
                          },
                          color: colors.accent,
                          selected: localSort == option,
                          onTap: () => setModalState(() => localSort = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      CollectionFilterOptionChip(
                        icon: Icons.arrow_upward_rounded,
                        label: l10n.ascending,
                        color: colors.accent,
                        selected: localAscending,
                        onTap: () => setModalState(() => localAscending = true),
                      ),
                      CollectionFilterOptionChip(
                        icon: Icons.arrow_downward_rounded,
                        label: l10n.descending,
                        color: colors.accent,
                        selected: !localAscending,
                        onTap: () =>
                            setModalState(() => localAscending = false),
                      ),
                    ],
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
      _selectedPriorities = localPriorities;
      _onlyFavorites = localFavorites;
      _selectedGoalId = localGoalId;
      _selectedTagIds = localTagIds;
      _sortBy = localSort;
      _sortAscending = localAscending;
      _showAllProjects = false;
      _clearSelectionInState();
    });
    _resetCarousel();
  }

  String _statusFilterLabel(BuildContext context, ProjectStatus status) {
    final l10n = AppLocalizations.of(context);
    return switch (status) {
      ProjectStatus.active => l10n.inProgressTasks,
      ProjectStatus.paused => l10n.projectsPausedCount,
      ProjectStatus.completed => l10n.projectsCompletedCount,
      ProjectStatus.abandoned => l10n.abandoned,
    };
  }

  void _removeChip(void Function() update) {
    setState(() {
      update();
      _showAllProjects = false;
      _clearSelectionInState();
    });
    _resetCarousel();
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_statusFilter != null) {
      chips.add(
        CollectionActiveFilterChip(
          key: const ValueKey('project-active-status-chip'),
          label:
              '${l10n.status}: ${_statusFilterLabel(context, _statusFilter!)}',
          onRemove: () => _removeChip(() => _statusFilter = null),
        ),
      );
    }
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
        CollectionActiveFilterChip(
          label: '${l10n.sortPriority}: $labels',
          onRemove: () => _removeChip(
            () => _selectedPriorities = TaskPriority.values.toSet(),
          ),
        ),
      );
    }
    if (_onlyFavorites) {
      chips.add(
        CollectionActiveFilterChip(
          label: l10n.favorites,
          onRemove: () => _removeChip(() => _onlyFavorites = false),
        ),
      );
    }
    if (_selectedGoalId != null) {
      final goal = context.read<GoalsProvider>().getGoalById(_selectedGoalId!);
      chips.add(
        CollectionActiveFilterChip(
          label: goal?.title ?? l10n.goals,
          onRemove: () => _removeChip(() => _selectedGoalId = null),
        ),
      );
    }
    if (_selectedTagIds.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '${l10n.tags}: ${_selectedTagIds.length}',
          onRemove: () => _removeChip(() => _selectedTagIds = {}),
        ),
      );
    }
    if (_searchInput.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '"$_searchInput"',
          onRemove: () {
            _searchDebounce?.cancel();
            _searchController.clear();
            _removeChip(() {
              _searchQuery = '';
              _searchInput = '';
            });
          },
        ),
      );
    }
    return chips;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer4<
      ProjectsProvider,
      TasksProvider,
      GoalsProvider,
      TagsProvider
    >(
      builder:
          (context, provider, tasksProvider, goalsProvider, tagsProvider, _) {
            if (provider.loadFailed) {
              return LoadErrorView(
                compact: true,
                onRetry: () => provider.loadProjects(),
              );
            }
            if (!provider.isLoaded) return const SkeletonList(itemCount: 4);
            final allProjects = provider.projects;
            final colors = BrainColors.of(context);

            bool matchesSearch(Project project) {
              if (_searchQuery.isEmpty) return true;
              bool contains(String value) =>
                  normalizeSearchText(value).contains(_searchQuery);
              if (contains(project.title) ||
                  contains(project.description) ||
                  contains(project.objective)) {
                return true;
              }
              if (project.areas.any(contains)) return true;
              for (final tagId in project.tags) {
                final tag = tagsProvider.getById(tagId);
                if (tag != null && contains(tag.name)) return true;
              }
              for (final goalId in project.goalIds) {
                final goal = goalsProvider.getGoalById(goalId);
                if (goal != null && contains(goal.title)) return true;
              }
              return false;
            }

            final filtered = allProjects.where((project) {
              if (_statusFilter != null && project.status != _statusFilter) {
                return false;
              }
              if (!_selectedPriorities.contains(project.priority)) return false;
              if (_onlyFavorites && !project.isFavorite) return false;
              if (_selectedGoalId != null &&
                  !project.goalIds.contains(_selectedGoalId)) {
                return false;
              }
              if (_selectedTagIds.isNotEmpty &&
                  !project.tags.any(_selectedTagIds.contains)) {
                return false;
              }
              return matchesSearch(project);
            }).toList()..sort((a, b) => _compareProjects(a, b, tasksProvider));

            // Never let a selection outlive the visible result set. Actions also
            // receive only the intersection below, so a stale id can never be
            // exported or deleted.
            final visibleIds = {for (final project in filtered) project.id};
            final visibleSelectedIds = _selectedProjectIds
                .where(visibleIds.contains)
                .toSet();
            if (visibleSelectedIds.length != _selectedProjectIds.length) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() {
                  _selectedProjectIds.removeWhere(
                    (id) => !visibleIds.contains(id),
                  );
                  if (_selectedProjectIds.isEmpty) _selectionMode = false;
                });
              });
            }
            final selectedProjects = filtered
                .where((project) => visibleSelectedIds.contains(project.id))
                .toList();

            return SelectionScaffold(
              count: visibleSelectedIds.length,
              onClear: _exitSelectionMode,
              allSelected:
                  filtered.isNotEmpty &&
                  filtered.every(
                    (project) => visibleSelectedIds.contains(project.id),
                  ),
              onSelectAll: () => _toggleSelectAll(filtered),
              actions: [
                SelectionAction(
                  icon: Icons.picture_as_pdf_outlined,
                  label: AppLocalizations.of(context).sharePdf,
                  onPressed: selectedProjects.isEmpty
                      ? null
                      : () => unawaited(
                          BulkPdfExporter.shareProjectsPdf(
                            selectedProjects,
                            tagNames: _projectTagNames(context),
                          ),
                        ),
                ),
                SelectionAction(
                  icon: Icons.table_view_outlined,
                  label: AppLocalizations.of(context).exportExcel,
                  color: colors.green,
                  onPressed: selectedProjects.isEmpty
                      ? null
                      : () => unawaited(
                          BulkExcelExporter.shareProjectsExcel(
                            selectedProjects,
                            tagNames: _projectTagNames(context),
                          ),
                        ),
                ),
                SelectionAction(
                  icon: Icons.delete_outline,
                  label: AppLocalizations.of(context).delete,
                  color: colors.red,
                  onPressed: selectedProjects.isEmpty
                      ? null
                      : () => _deleteSelected(
                          provider,
                          selectedProjects
                              .map((project) => project.id)
                              .toList(),
                        ),
                ),
              ],
              child: ResponsiveContent(
                child: CollectionTopLayout(
                  tipScreenId: 'projects',
                  header: _buildFilterBar(),
                  collapseMessagesOnScroll: _view != _ProjectsView.board,
                  builder: (context, topInset) => GestureDetector(
                    onTap: () => FocusScope.of(context).unfocus(),
                    child: _view == _ProjectsView.board
                        ? _buildProjectsBoard(
                            context,
                            provider,
                            filtered,
                            topInset,
                          )
                        : _buildProjectsDashboard(
                            context,
                            provider,
                            tasksProvider,
                            goalsProvider,
                            allProjects,
                            filtered,
                            topInset,
                          ),
                  ),
                ),
              ),
            );
          },
    );
  }

  int _compareProjects(Project a, Project b, TasksProvider tasksProvider) {
    final field = switch (_sortBy) {
      _ProjectSortBy.updatedAt => ProjectSortField.updatedAt,
      _ProjectSortBy.title => ProjectSortField.title,
      _ProjectSortBy.deadline => ProjectSortField.deadline,
      _ProjectSortBy.progress => ProjectSortField.progress,
      _ProjectSortBy.priority => ProjectSortField.priority,
    };
    return compareProjectsForSort(
      a,
      b,
      field: field,
      ascending: _sortAscending,
      progressOf: (project) => _projectProgress(project, tasksProvider),
    );
  }

  double _projectProgress(Project project, TasksProvider tasksProvider) {
    final counts = tasksProvider.projectTaskCounts(project.id);
    return projectProgress(
      project,
      completedTasks: counts.completed,
      totalTasks: counts.total,
    );
  }

  ({
    String title,
    String message,
    String actionLabel,
    IconData actionIcon,
    VoidCallback onAction,
  })
  _emptyState(BuildContext context, List<Project> allProjects) {
    final l10n = AppLocalizations.of(context);
    final hasFilters = _activeFilterCount() > 0;
    if (allProjects.isEmpty && !hasFilters) {
      return (
        title: l10n.startAProject,
        message: l10n.projectsEmptySubtitle,
        actionLabel: l10n.createProject,
        actionIcon: Icons.add_rounded,
        onAction: () => Navigator.pushNamed(context, '/project'),
      );
    }
    if (_searchInput.isNotEmpty) {
      return (
        title: l10n.noResultsForQuery(_searchInput),
        message: l10n.financeNoResultsMsg,
        actionLabel: l10n.clearFilters,
        actionIcon: Icons.filter_alt_off_rounded,
        onAction: _clearFilters,
      );
    }
    if (_statusFilter != null && !_hasNonStatusFilters()) {
      return (
        title: l10n.projectsFilterEmpty,
        message: l10n.financeNoResultsMsg,
        actionLabel: l10n.clearFilters,
        actionIcon: Icons.filter_alt_off_rounded,
        onAction: _clearFilters,
      );
    }
    return (
      title: l10n.noResults,
      message: l10n.financeNoResultsMsg,
      actionLabel: l10n.clearFilters,
      actionIcon: Icons.filter_alt_off_rounded,
      onAction: _clearFilters,
    );
  }

  Widget _buildProjectsDashboard(
    BuildContext context,
    ProjectsProvider provider,
    TasksProvider tasksProvider,
    GoalsProvider goalsProvider,
    List<Project> allProjects,
    List<Project> filtered,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (filtered.isNotEmpty && _carouselIndex >= filtered.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _carouselIndex = 0);
        if (_carouselController.hasClients) {
          _carouselController.jumpToPage(0);
        }
      });
    }
    final total = allProjects.length;
    final active = allProjects
        .where((project) => project.status == ProjectStatus.active)
        .length;
    final paused = allProjects
        .where((project) => project.status == ProjectStatus.paused)
        .length;
    final completed = allProjects
        .where((project) => project.status == ProjectStatus.completed)
        .length;
    final globalProgress = total == 0
        ? 0.0
        : allProjects.fold<double>(
                0,
                (sum, project) =>
                    sum + _projectProgress(project, tasksProvider),
              ) /
              total;

    final currentIndex = filtered.isEmpty
        ? 0
        : _carouselIndex.clamp(0, filtered.length - 1);
    final current = filtered.isEmpty ? null : filtered[currentIndex];
    final others = filtered
        .where((project) => project.id != current?.id)
        .toList();
    final visibleOthers = _showAllProjects ? others : others.take(3).toList();
    final empty = _emptyState(context, allProjects);

    return RefreshIndicator(
      onRefresh: provider.loadProjects,
      edgeOffset: topInset,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          topInset + 6,
          16,
          120 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ProjectsHero(
            progress: globalProgress,
            total: total,
            active: active,
            paused: paused,
            completed: completed,
            onStatistics: () =>
                Navigator.pushNamed(context, AppRoutes.statsProjects),
          ),
          const SizedBox(height: 14),
          ProjectStatusFilters(
            selected: _statusFilter,
            onChanged: _setStatusFilter,
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            SizedBox(
              height: 300,
              child: AppSearchEmptyState(
                icon: _searchInput.isNotEmpty
                    ? Icons.search_off_rounded
                    : Icons.folder_outlined,
                title: empty.title,
                message: empty.message,
                actionLabel: empty.actionLabel,
                actionIcon: empty.actionIcon,
                onAction: empty.onAction,
              ),
            )
          else ...[
            SizedBox(
              height: 300,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _carouselController,
                    itemCount: filtered.length,
                    onPageChanged: (index) =>
                        setState(() => _carouselIndex = index),
                    itemBuilder: (context, index) {
                      final project = filtered[index];
                      final counts = tasksProvider.projectTaskCounts(
                        project.id,
                      );
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ProjectFeatureCard(
                          project: project,
                          totalTasks: counts.total,
                          completedTasks: counts.completed,
                          goalTitle: _linkedGoalTitle(goalsProvider, project),
                          isSelected: _selectedProjectIds.contains(project.id),
                          selectionMode: _selectionMode,
                          onTap: () => _selectionMode
                              ? _toggleSelection(project.id)
                              : _openProject(project),
                          onLongPress: () => _startProjectSelection(project),
                          onMore: () =>
                              _showProjectMenu(context, project, provider),
                        ),
                      );
                    },
                  ),
                  if (filtered.length > 1) ...[
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _CarouselArrow(
                          icon: Icons.chevron_left_rounded,
                          enabled: currentIndex > 0,
                          onTap: () => reduceMotion
                              ? _carouselController.jumpToPage(currentIndex - 1)
                              : _carouselController.previousPage(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOut,
                                ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _CarouselArrow(
                          icon: Icons.chevron_right_rounded,
                          enabled: currentIndex < filtered.length - 1,
                          onTap: () => reduceMotion
                              ? _carouselController.jumpToPage(currentIndex + 1)
                              : _carouselController.nextPage(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOut,
                                ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (filtered.length > 1) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < filtered.length; index++)
                    AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      width: index == currentIndex ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: index == currentIndex
                            ? BrainColors.of(context).accent
                            : BrainColors.of(
                                context,
                              ).border.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ],
            if (others.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.projectsSecondaryTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: BrainColors.of(context).textPrimary,
                      ),
                    ),
                  ),
                  if (filtered.length > 1)
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _showAllProjects = !_showAllProjects),
                      iconAlignment: IconAlignment.end,
                      icon: Icon(
                        _showAllProjects
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.arrow_forward_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _showAllProjects
                            ? l10n.projectsShowLess
                            : l10n.projectsViewAll,
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: BrainColors.of(context).accentText,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (final project in visibleOthers)
                ProjectCompactTile(
                  project: project,
                  totalTasks: tasksProvider.projectTaskCounts(project.id).total,
                  completedTasks: tasksProvider
                      .projectTaskCounts(project.id)
                      .completed,
                  isSelected: _selectedProjectIds.contains(project.id),
                  selectionMode: _selectionMode,
                  onTap: () => _selectionMode
                      ? _toggleSelection(project.id)
                      : _openProject(project),
                  onLongPress: () => _startProjectSelection(project),
                  onMore: () => _showProjectMenu(context, project, provider),
                ),
            ],
          ],
        ],
      ),
    );
  }

  String? _linkedGoalTitle(GoalsProvider goalsProvider, Project project) {
    for (final goalId in project.goalIds) {
      final goal = goalsProvider.getGoalById(goalId);
      if (goal != null) return goal.title;
    }
    return null;
  }

  void _openProject(Project project) {
    Navigator.pushNamed(context, '/project', arguments: project.id);
  }

  Future<void> _duplicateProject(
    BuildContext context,
    Project project,
    ProjectsProvider provider,
  ) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(l10n.duplicateProjectTitle),
        content: Text(l10n.duplicateProjectMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.duplicate),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final tagsProvider = context.read<TagsProvider>();
    final tags = tagsProvider.isLoaded
        ? project.tags.where((id) => tagsProvider.getById(id) != null).toList()
        : List<String>.from(project.tags);
    await provider.addProject(
      title: l10n.projectCopyTitle(project.title),
      description: project.description,
      objective: project.objective,
      emoji: project.emoji,
      colorValue: project.colorValue,
      status: project.status,
      priority: project.priority,
      startDate: dateOnly(project.startDate),
      deadline: project.deadline == null ? null : dateOnly(project.deadline!),
      goalIds: List<String>.from(project.goalIds),
      tags: tags,
      areas: List<String>.from(project.areas),
    );
  }

  void _startProjectSelection(Project project) {
    setState(() {
      if (!_selectionMode) _selectedProjectIds.clear();
      _selectionMode = true;
      _selectedProjectIds.add(project.id);
    });
  }

  Future<void> _showProjectMenu(
    BuildContext context,
    Project project,
    ProjectsProvider provider,
  ) {
    final projectColor = Color(project.colorValue);
    return showItemContextMenu(
      context: context,
      title: project.title,
      subtitle: project.description,
      icon: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: projectColor.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(project.emoji, style: const TextStyle(fontSize: 20)),
      ),
      isFavorite: project.isFavorite,
      onEdit: () => _openProject(project),
      onDuplicate: () => _duplicateProject(context, project, provider),
      onToggleFavorite: () => provider.toggleFavorite(project.id),
      onSharePdf: () => SingleItemPdfExporter.shareProjectPdf(
        project,
        tagNames: _projectTagNames(context),
      ),
      onDelete: () => _deleteProject(context, project, provider),
    );
  }

  Widget _buildProjectsBoard(
    BuildContext context,
    ProjectsProvider provider,
    List<Project> filtered,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    if (filtered.isEmpty) {
      final empty = _emptyState(context, provider.projects);
      return RefreshIndicator(
        onRefresh: provider.loadProjects,
        edgeOffset: topInset,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            topInset + 6,
            16,
            100 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SizedBox(
              height: 300,
              child: AppSearchEmptyState(
                icon: _searchInput.isNotEmpty || _activeFilterCount() > 0
                    ? Icons.search_off_rounded
                    : Icons.folder_outlined,
                title: empty.title,
                message: empty.message,
                actionLabel: empty.actionLabel,
                actionIcon: empty.actionIcon,
                onAction: empty.onAction,
              ),
            ),
          ],
        ),
      );
    }
    final columns = <({ProjectStatus status, List<Project> projects})>[
      for (final status in ProjectStatus.values)
        if (_statusFilter == null || _statusFilter == status)
          (
            status: status,
            projects: filtered
                .where((project) => project.status == status)
                .toList(),
          ),
    ];
    return RefreshIndicator(
      onRefresh: () => provider.loadProjects(),
      edgeOffset: topInset,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(
          16,
          topInset + 4,
          16,
          100 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final column in columns)
            SizedBox(
              key: ValueKey('project-board-column-${column.status.name}'),
              width: 300,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CollectionSectionHeader(
                      title: column.status.label(context),
                      count: column.projects.length,
                      color: projectStatusColor(column.status, colors),
                      icon: column.status.icon,
                    ),
                    Expanded(
                      child: column.projects.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  l10n.projectsFilterEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              children: [
                                for (final project in column.projects)
                                  _projectCard(context, project, provider),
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

  Widget _projectCard(
    BuildContext context,
    Project project,
    ProjectsProvider provider,
  ) {
    return ProjectCard(
      project: project,
      isSelected: _selectedProjectIds.contains(project.id),
      onSelect: _selectionMode ? (v) => _toggleSelection(project.id) : null,
      onTap: () =>
          Navigator.pushNamed(context, '/project', arguments: project.id),
      onLongPress: () {
        setState(() {
          if (!_selectionMode) {
            _selectedProjectIds.clear();
            _selectionMode = true;
          }
          _selectedProjectIds.add(project.id);
        });
      },
      onMore: _selectionMode
          ? null
          : () => _showProjectMenu(context, project, provider),
      onEdit: _selectionMode
          ? null
          : () =>
                Navigator.pushNamed(context, '/project', arguments: project.id),
      onDuplicate: _selectionMode
          ? null
          : () => _duplicateProject(context, project, provider),
      onToggleFavorite: _selectionMode
          ? null
          : () => provider.toggleFavorite(project.id),
      onSharePdf: _selectionMode
          ? null
          : () => SingleItemPdfExporter.shareProjectPdf(
              project,
              tagNames: _projectTagNames(context),
            ),
      onDelete: _selectionMode
          ? null
          : () => _deleteProject(context, project, provider),
    );
  }

  void _toggleSelection(String projectId) {
    setState(() {
      if (_selectedProjectIds.contains(projectId)) {
        _selectedProjectIds.remove(projectId);
        if (_selectedProjectIds.isEmpty) _selectionMode = false;
      } else {
        _selectedProjectIds.add(projectId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedProjectIds.clear();
    });
  }

  void _toggleSelectAll(List<Project> filtered) {
    setState(() {
      final all =
          filtered.isNotEmpty &&
          filtered.every((project) => _selectedProjectIds.contains(project.id));
      if (all) {
        _selectedProjectIds.removeAll(filtered.map((project) => project.id));
        if (_selectedProjectIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedProjectIds.addAll(filtered.map((project) => project.id));
      }
    });
  }

  Future<void> _deleteSelected(
    ProjectsProvider provider,
    List<String> ids,
  ) async {
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final deleted = await provider.batchDelete(ids);
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      '${ids.length} ${l10n.projectsDeleted}',
      actionLabel: l10n.undo,
      onAction: () {
        for (final id in ids) {
          provider.restoreProject(id);
        }
      },
    );
  }

  Future<void> _deleteProject(
    BuildContext context,
    Project project,
    ProjectsProvider provider,
  ) async {
    final confirm = await showDeleteConfirmation(
      context,
      itemName: project.title,
    );
    if (confirm == true) {
      final pid = project.id;
      final deleted = await provider.deleteProject(pid);
      if (deleted && context.mounted) {
        showSuccessNotification(
          AppLocalizations.of(context).projectDeleted,
          actionLabel: AppLocalizations.of(context).undo,
          onAction: () => provider.restoreProject(pid),
        );
      }
    }
  }
}

class _CarouselArrow extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _CarouselArrow({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tooltip = icon == Icons.chevron_left_rounded
        ? MaterialLocalizations.of(context).previousPageTooltip
        : MaterialLocalizations.of(context).nextPageTooltip;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: AnimatedOpacity(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          opacity: enabled ? 1 : 0.28,
          child: Material(
            color: colors.card.withValues(alpha: 0.82),
            shape: const CircleBorder(),
            child: InkWell(
              onTap: enabled ? onTap : null,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(icon, size: 22, color: colors.textSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
