// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/theme.dart';
import '../../models/goal.dart';
import '../../models/note.dart';
import '../../models/project.dart';
import '../../models/project_template.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../providers/goals_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../screen/tasks/tasks_create_sheet.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../services/project_template_service.dart';
import '../../utils/format_prefs.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/project_rules.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/entity_gone_view.dart';
import '../../widgets/expandable_detail_section.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/note_card.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/relation_field.dart';
import '../../widgets/task_card.dart';
import '../../widgets/keyboard_aware_padding.dart';
import '../../widgets/contextual_relations_panel.dart';
import '../../widgets/note_editor/modals/tag_manager_picker_modal.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/save_status_badge.dart';
import '../../widgets/search_field.dart';
import '../../utils/app_pickers.dart';

class _ProjectFormSnapshot {
  final String title;
  final String desc;
  final String objective;
  final String emoji;
  final int colorValue;
  final ProjectStatus status;
  final TaskPriority priority;
  final DateTime startDate;
  final DateTime? deadline;
  final List<String> goalIds;
  final List<String> taskIds;
  final List<String> noteIds;
  final List<String> tags;
  final List<String> areas;
  final String? templateId;

  const _ProjectFormSnapshot({
    required this.title,
    required this.desc,
    required this.objective,
    required this.emoji,
    required this.colorValue,
    required this.status,
    required this.priority,
    required this.startDate,
    required this.deadline,
    required this.goalIds,
    required this.taskIds,
    required this.noteIds,
    required this.tags,
    required this.areas,
    required this.templateId,
  });

  static bool _listEq<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (other is! _ProjectFormSnapshot) return false;
    return other.title == title &&
        other.desc == desc &&
        other.objective == objective &&
        other.emoji == emoji &&
        other.colorValue == colorValue &&
        other.status == status &&
        other.priority == priority &&
        other.startDate == startDate &&
        other.deadline == deadline &&
        _listEq(other.goalIds, goalIds) &&
        _listEq(other.taskIds, taskIds) &&
        _listEq(other.noteIds, noteIds) &&
        _listEq(other.tags, tags) &&
        _listEq(other.areas, areas) &&
        other.templateId == templateId;
  }

  @override
  int get hashCode => Object.hash(
    title,
    desc,
    objective,
    emoji,
    colorValue,
    status,
    priority,
    startDate,
    deadline,
    Object.hashAll(goalIds),
    Object.hashAll(taskIds),
    Object.hashAll(noteIds),
    Object.hashAll(tags),
    Object.hashAll(areas),
    templateId,
  );
}

class ProjectDetailScreen extends StatefulWidget {
  final String? projectId;

  const ProjectDetailScreen({super.key, this.projectId});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen>
    with SingleTickerProviderStateMixin {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _objectiveController = TextEditingController();

  String _emoji = '📁';
  int _colorValue = 0xFF3B82F6;
  ProjectStatus _status = ProjectStatus.active;
  TaskPriority _priority = TaskPriority.medium;
  DateTime _startDate = dateOnly(DateTime.now());
  DateTime? _deadline;
  List<String> _goalIds = [];
  List<String> _taskIds = [];
  List<String> _noteIds = [];
  List<String> _tagIds = [];
  List<String> _areas = [];
  bool _isEditing = false;
  bool _showForm = false;
  bool _isSaving = false;
  bool _saveError = false;
  String? _deadlineError;
  String? _createdProjectId;
  ProjectTemplate? _selectedTemplate;
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();
  final GlobalKey _deadlineFieldKey = GlobalKey();

  _ProjectFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  bool get _formVisible => _showForm || !_isEditing;

  _ProjectFormSnapshot get _currentSnapshot => _ProjectFormSnapshot(
    title: _titleController.text,
    desc: _descController.text,
    objective: _objectiveController.text,
    emoji: _emoji,
    colorValue: _colorValue,
    status: _status,
    priority: _priority,
    startDate: _startDate,
    deadline: _deadline,
    goalIds: List.of(_goalIds),
    taskIds: List.of(_taskIds),
    noteIds: List.of(_noteIds),
    tags: List.of(_tagIds),
    areas: List.of(_areas),
    templateId: _selectedTemplate?.id,
  );

  bool get _hasUnsavedChanges =>
      _formVisible &&
      _initialSnapshot != null &&
      _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {
        if (_saveError) _saveError = false;
        _deadlineError = null;
      });
    }
  }

  void _updateForm(VoidCallback update) {
    setState(() {
      update();
      if (_saveError) _saveError = false;
      _deadlineError = null;
    });
  }

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    for (final c in [_titleController, _descController, _objectiveController]) {
      c.addListener(_onFieldChanged);
    }
    _isEditing = widget.projectId != null;

    if (_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadProject();
      });
    } else {
      _showForm = true;
      _initialSnapshot = _currentSnapshot;
    }
  }

  void _loadProject() {
    final project = context.read<ProjectsProvider>().getProjectById(
      widget.projectId!,
    );
    if (project == null) return;
    setState(() {
      _titleController.text = project.title;
      _descController.text = project.description;
      _objectiveController.text = project.objective;
      _emoji = project.emoji;
      _colorValue = project.colorValue;
      _status = project.status;
      _priority = project.priority;
      _startDate = dateOnly(project.startDate);
      _deadline = project.deadline == null ? null : dateOnly(project.deadline!);
      _goalIds = List<String>.from(project.goalIds);
      _taskIds = List<String>.from(project.taskIds);
      _noteIds = List<String>.from(project.noteIds);
      _tagIds = List<String>.from(project.tags);
      _areas = List<String>.from(project.areas);
      _saveError = false;
      _deadlineError = null;
      _titleError = null;
      _createdProjectId = null;
      _initialSnapshot = _currentSnapshot;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _objectiveController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    final description = _descController.text.trim();
    final objective = _objectiveController.text.trim();
    final startDate = dateOnly(_startDate);
    final deadline = _deadline == null ? null : dateOnly(_deadline!);
    if (title.isEmpty) {
      setState(() {
        _titleError = l10n.titleRequired;
        _saveError = true;
      });
      revealValidationError(_titleFieldKey);
      return;
    }
    if (!isProjectDeadlineValid(startDate, deadline)) {
      setState(() {
        _deadlineError = l10n.deadlineBeforeStartError;
        _saveError = true;
      });
      revealValidationError(_deadlineFieldKey);
      return;
    }

    final provider = context.read<ProjectsProvider>();
    final tasksProvider = context.read<TasksProvider>();
    final notesProvider = context.read<NotesProvider>();
    final goalsProvider = context.read<GoalsProvider>();
    final tagsProvider = context.read<TagsProvider>();
    final storage = context.read<IStorageService>();
    final creatingNew = !_isEditing && _createdProjectId == null;
    setState(() {
      _isSaving = true;
      _saveError = false;
      _deadlineError = null;
      _titleError = null;
    });

    try {
      final existingId = _isEditing ? widget.projectId : _createdProjectId;
      if (existingId != null) {
        final existing = provider.getProjectById(existingId);
        if (existing == null) {
          if (mounted) {
            setState(() => _saveError = true);
            showErrorDialog(l10n.notificationErrorProjectUpdate);
          }
          return;
        }
        final updated = await provider.updateProject(
          existing.copyWith(
            title: title,
            description: description,
            objective: objective,
            emoji: _emoji,
            colorValue: _colorValue,
            status: _status,
            priority: _priority,
            startDate: startDate,
            deadline: deadline,
            clearDeadline: deadline == null,
            goalIds: List<String>.from(_goalIds),
            taskIds: List<String>.from(_taskIds),
            noteIds: List<String>.from(_noteIds),
            tags: List<String>.from(_tagIds),
            areas: List<String>.from(_areas),
          ),
        );
        if (!updated) {
          if (mounted) setState(() => _saveError = true);
          return;
        }
        final synced = await _syncItemsWithProject(
          existingId,
          projects: provider,
          tasks: tasksProvider,
          notes: notesProvider,
          goals: goalsProvider,
        );
        if (!synced) {
          if (mounted) {
            setState(() => _saveError = true);
            showErrorDialog(l10n.projectLinksSyncError);
          }
          return;
        }
      } else if (_selectedTemplate != null) {
        final project =
            await ProjectTemplateService(
              storage: storage,
              projects: provider,
              tasks: tasksProvider,
              tagsProvider: tagsProvider,
            ).createProject(
              template: _selectedTemplate!,
              l10n: l10n,
              title: title,
              description: description,
              objective: objective,
              emoji: _emoji,
              colorValue: _colorValue,
              status: _status,
              priority: _priority,
              startDate: startDate,
              deadline: deadline,
              goalIds: List<String>.from(_goalIds),
              linkedTaskIds: List<String>.from(_taskIds),
              noteIds: List<String>.from(_noteIds),
              tags: List<String>.from(_tagIds),
            );
        _createdProjectId = project.id;
        _goalIds = List<String>.from(project.goalIds);
        _taskIds = List<String>.from(project.taskIds);
        _noteIds = List<String>.from(project.noteIds);
        _tagIds = List<String>.from(project.tags);
        _areas = List<String>.from(project.areas);
        _startDate = dateOnly(project.startDate);
        _deadline = project.deadline == null
            ? null
            : dateOnly(project.deadline!);
        _initialSnapshot = _currentSnapshot;
        final synced = await _syncItemsWithProject(
          project.id,
          projects: provider,
          tasks: tasksProvider,
          notes: notesProvider,
          goals: goalsProvider,
        );
        if (!synced) {
          if (mounted) {
            setState(() => _saveError = true);
            showErrorDialog(l10n.projectLinksSyncError);
          }
          return;
        }
        if (mounted) {
          Navigator.pop(context);
          showSuccessNotification(
            l10n.notificationProjectCreated(project.title),
          );
        }
        return;
      } else {
        final result = await provider.addProject(
          title: title,
          description: description,
          objective: objective,
          emoji: _emoji,
          colorValue: _colorValue,
          status: _status,
          priority: _priority,
          startDate: startDate,
          deadline: deadline,
          goalIds: List<String>.from(_goalIds),
          taskIds: List<String>.from(_taskIds),
          noteIds: List<String>.from(_noteIds),
          tags: List<String>.from(_tagIds),
          areas: List<String>.from(_areas),
        );
        if (result.isFailure) {
          if (mounted) setState(() => _saveError = true);
          return;
        }
        final created = result.unwrap();
        _createdProjectId = created.id;
        _initialSnapshot = _currentSnapshot;
        final synced = await _syncItemsWithProject(
          created.id,
          projects: provider,
          tasks: tasksProvider,
          notes: notesProvider,
          goals: goalsProvider,
        );
        if (!synced) {
          if (mounted) {
            setState(() => _saveError = true);
            showErrorDialog(l10n.projectLinksSyncError);
          }
          return;
        }
      }

      if (mounted) {
        _initialSnapshot = _currentSnapshot;
        Navigator.pop(context);
      }
    } catch (error, stack) {
      AppLogger().error(
        'Project save failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
      if (mounted) {
        setState(() => _saveError = true);
        showErrorDialog(
          creatingNew
              ? l10n.notificationErrorProjectCreate
              : l10n.notificationErrorProjectUpdate,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// The project tabs show the tasks, notes and goals that point at the
  /// project (or are named in its reverse id lists), so picked items have to
  /// carry the project too. Returns false if any relation sync fails so the
  /// form stays open with an explicit error; a retry reconciles only what is
  /// still pending.
  Future<bool> _syncItemsWithProject(
    String projectId, {
    required ProjectsProvider projects,
    required TasksProvider tasks,
    required NotesProvider notes,
    required GoalsProvider goals,
  }) async {
    final project = projects.getProjectById(projectId);
    if (project == null) return false;
    final taskIds = project.taskIds.toSet();
    final noteIds = project.noteIds.toSet();
    final goalIds = project.goalIds.toSet();
    final taskUpdates = <Task>[];
    final noteUpdates = <Note>[];
    final goalUpdates = <Goal>[];
    final linkedTaskIds = <String>[];
    final unlinkedTaskIds = <String>[];
    final linkedNoteIds = <String>[];
    final unlinkedNoteIds = <String>[];

    for (final task in tasks.tasks) {
      final shouldLink = taskIds.contains(task.id);
      final isLinked = task.projectId == projectId;
      if (shouldLink == isLinked) continue;
      taskUpdates.add(
        shouldLink
            ? task.copyWith(projectId: projectId)
            : task.copyWith(clearProjectId: true),
      );
      (shouldLink ? linkedTaskIds : unlinkedTaskIds).add(task.id);
    }
    for (final note in notes.notes) {
      final shouldLink = noteIds.contains(note.id);
      final isLinked = note.projectId == projectId;
      if (shouldLink == isLinked) continue;
      noteUpdates.add(
        shouldLink
            ? note.copyWith(projectId: projectId)
            : note.copyWith(clearProjectId: true),
      );
      (shouldLink ? linkedNoteIds : unlinkedNoteIds).add(note.id);
    }
    for (final goal in goals.goals) {
      final shouldLink = goalIds.contains(goal.id);
      final isLinked = goal.projectIds.contains(projectId);
      if (shouldLink == isLinked) continue;
      final projectIds = List<String>.from(goal.projectIds);
      if (shouldLink) {
        projectIds.add(projectId);
      } else {
        projectIds.remove(projectId);
      }
      goalUpdates.add(goal.copyWith(projectIds: projectIds));
    }

    if (taskUpdates.isNotEmpty && !await tasks.updateTasks(taskUpdates)) {
      return false;
    }
    if (noteUpdates.isNotEmpty && !await notes.updateNotes(noteUpdates)) {
      return false;
    }
    if (goalUpdates.isNotEmpty && !await goals.updateGoals(goalUpdates)) {
      return false;
    }
    return projects.applyItemLinkChanges(
      projectId: projectId,
      linkedTaskIds: linkedTaskIds,
      unlinkedTaskIds: unlinkedTaskIds,
      linkedNoteIds: linkedNoteIds,
      unlinkedNoteIds: unlinkedNoteIds,
    );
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
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final project = _isEditing
        ? context.select<ProjectsProvider, Project?>(
            (p) => p.getProjectById(widget.projectId!),
          )
        : null;

    // Lookups are synchronous: once loaded, null means the project is gone,
    // not that it is still arriving.
    if (project == null && _isEditing) {
      final projectsProv = context.read<ProjectsProvider>();
      if (!projectsProv.isLoaded) {
        if (projectsProv.loadFailed) {
          return LoadErrorScreen(onRetry: () => projectsProv.loadProjects());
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

    return PopScope(
      canPop: !_hasUnsavedChanges && !_isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _isSaving) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(body: SafeArea(child: _buildBody(project))),
    );
  }

  Widget _buildBody(Project? project) {
    if (_showForm || !_isEditing) {
      return _buildFormView(project);
    }
    return _buildDetailView(project!);
  }

  Widget _buildDetailView(Project project) {
    final tasksProvider = context.watch<TasksProvider>();
    final notesProvider = context.watch<NotesProvider>();
    final projectTasks = linkedTasksForProject(project, tasksProvider.tasks);
    final projectNotes = linkedNotesForProject(project, notesProvider.notes);
    final completedTasks = projectTasks
        .where((t) => t.status == TaskStatus.completed)
        .length;
    final progress = projectProgress(
      project,
      completedTasks: completedTasks,
      totalTasks: projectTasks.length,
    );

    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        _HeaderSliver(
          project: project,
          progress: progress,
          onEdit: () => setState(() => _showForm = true),
          onDelete: () => _deleteProject(project),
          onToggleFavorite: () =>
              context.read<ProjectsProvider>().toggleFavorite(project.id),
          onStatusChanged: (status) {
            if (status == project.status) return;
            context.read<ProjectsProvider>().updateProject(
              project.copyWith(status: status),
            );
          },
        ),
        SliverToBoxAdapter(child: _QuickActions(project: project)),
        SliverToBoxAdapter(
          child: _ProjectMeta(
            project: project,
            progress: progress,
            totalTasks: projectTasks.length,
            completedTasks: completedTasks,
            notesCount: projectNotes.length,
          ),
        ),
        SliverToBoxAdapter(child: const SizedBox(height: 8)),
        SliverPersistentHeader(
          pinned: true,
          delegate: _TabBarDelegate(
            tabController: _tabController,
            tasksCount: projectTasks.length,
            notesCount: projectNotes.length,
          ),
        ),
      ],
      body: TabBarView(
        controller: _tabController,
        children: [
          _ProjectInfoTab(projectId: project.id),
          _ProjectTasksTab(projectId: project.id),
          _ProjectNotesTab(projectId: project.id),
        ],
      ),
    );
  }

  Widget _buildFormView(Project? project) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leadingWidth: _showForm && _isEditing ? 48 : null,
        title: Text(
          _isEditing
              ? AppLocalizations.of(context).editProject
              : AppLocalizations.of(context).createProject,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        leading: (_showForm && _isEditing)
            ? IconButton(
                tooltip: AppLocalizations.of(context).close,
                icon: const Icon(Icons.close),
                onPressed: () async {
                  if (!await _onWillPop()) return;
                  if (!context.mounted) return;
                  _loadProject();
                  setState(() => _showForm = false);
                },
              )
            : null,
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.delete_outline, color: colors.red),
              tooltip: AppLocalizations.of(context).delete,
              onPressed: () => _deleteProject(project!),
            ),
          TextButton(
            onPressed: _isSaving ? null : _save,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 48),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    AppLocalizations.of(context).save,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: SaveStatusBadge(
                      isSaving: _isSaving,
                      hasChanges: _hasUnsavedChanges,
                      hasError: _saveError,
                      isUnchanged: !_isEditing && _createdProjectId == null,
                      savedLabel: l10n.diarySaved,
                      unsavedLabel: l10n.diaryUnsaved,
                      savingLabel: l10n.saving,
                      unchangedLabel: l10n.saveStatusUnchanged,
                      errorLabel: l10n.saveStatusError,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _showEmojiPicker,
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Color(_colorValue).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: Text(
                              _emoji,
                              style: const TextStyle(fontSize: 28),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: KeyedSubtree(
                          key: _titleFieldKey,
                          child: TextField(
                            selectAllOnFocus: false,
                            textInputAction: TextInputAction.next,
                            controller: _titleController,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: validationErrorDecoration(
                              context,
                              InputDecoration(
                                hintText: AppLocalizations.of(context).project,
                                border: InputBorder.none,
                                filled: false,
                              ),
                              _titleError,
                            ),
                            onChanged: (_) {
                              if (_titleError != null) {
                                setState(() => _titleError = null);
                              }
                            },
                            autofocus: !_isEditing,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _descController,
                    style: TextStyle(fontSize: 14, color: colors.textSecondary),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).description,
                      border: InputBorder.none,
                      filled: false,
                    ),
                    maxLines: null,
                  ),
                  if (!_isEditing) ...[
                    const SizedBox(height: 12),
                    _buildProjectTemplateSection(l10n, colors),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _objectiveController,
                    decoration: InputDecoration(
                      labelText: l10n.objective,
                      prefixIcon: const Icon(Icons.track_changes),
                      isDense: true,
                    ),
                    minLines: 1,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).color,
                    style: TextStyle(fontSize: 13, color: colors.textTertiary),
                  ),
                  const SizedBox(height: 8),
                  ColorChoicePicker(
                    values: BrainTheme.projectColors,
                    selectedValue: _colorValue,
                    size: 32,
                    title: AppLocalizations.of(context).goalChooseColor,
                    onChanged: (color) =>
                        _updateForm(() => _colorValue = color),
                  ),
                  const SizedBox(height: 18),
                  _ProjectMetaGrid(
                    status: _status,
                    priority: _priority,
                    startDate: _startDate,
                    deadline: _deadline,
                    deadlineError: _deadlineError,
                    deadlineFieldKey: _deadlineFieldKey,
                    currentProjectId: _isEditing
                        ? widget.projectId
                        : _createdProjectId,
                    goalIds: _goalIds,
                    taskIds: _taskIds,
                    noteIds: _noteIds,
                    tagIds: _tagIds,
                    areas: _areas,
                    onStatusChanged: (value) =>
                        _updateForm(() => _status = value),
                    onPriorityChanged: (value) =>
                        _updateForm(() => _priority = value),
                    onStartDateChanged: (value) =>
                        _updateForm(() => _startDate = dateOnly(value)),
                    onDeadlineChanged: (value) => _updateForm(
                      () => _deadline = value == null ? null : dateOnly(value),
                    ),
                    onGoalIdsChanged: (value) =>
                        _updateForm(() => _goalIds = value),
                    onTaskIdsChanged: (value) =>
                        _updateForm(() => _taskIds = value),
                    onNoteIdsChanged: (value) =>
                        _updateForm(() => _noteIds = value),
                    onTagIdsChanged: (value) =>
                        _updateForm(() => _tagIds = value),
                    onAreasChanged: (value) =>
                        _updateForm(() => _areas = value),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
            if (_isSaving) ...[
              const Positioned.fill(
                child: ModalBarrier(
                  dismissible: false,
                  color: Color(0x55000000),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(l10n.saving),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showProjectTemplatePicker() async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<ProjectTemplate>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final colors = BrainColors.of(sheetContext);
        final l10n = AppLocalizations.of(sheetContext);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          builder: (context, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text(
                  l10n.projectTemplateSheetTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: builtInProjectTemplates.length,
                  itemBuilder: (context, index) {
                    final template = builtInProjectTemplates[index];
                    final milestoneCount = template.tasks
                        .where((task) => task.isMilestone)
                        .length;
                    return Card(
                      color: colors.card,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(template),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    template.emoji,
                                    style: const TextStyle(fontSize: 24),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      template.localizedName(l10n),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                template.localizedObjective(l10n),
                                style: TextStyle(color: colors.textSecondary),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.projectTemplateSummary(
                                  template.tasks.length,
                                  milestoneCount,
                                ),
                                style: TextStyle(
                                  color: colors.textTertiary,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                children: [
                                  Chip(
                                    label: Text(
                                      _templateTagLabel(
                                        context,
                                        template,
                                        l10n,
                                      ),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ...template.tasks.map(
                                (task) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        task.isMilestone
                                            ? Icons.flag_outlined
                                            : Icons.check_circle_outline,
                                        size: 15,
                                        color: task.isMilestone
                                            ? colors.orange
                                            : colors.textTertiary,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          task.localizedTitle(l10n),
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      if (task.isMilestone)
                                        Text(
                                          l10n.taskMilestone,
                                          style: TextStyle(
                                            color: colors.textPrimary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (selected != null && mounted) await _applyProjectTemplate(selected);
  }

  String _templateTagLabel(
    BuildContext context,
    ProjectTemplate template,
    AppLocalizations l10n,
  ) {
    final tag = context.watch<TagsProvider>().getById(template.tagId);
    return tag?.name ?? template.localizedTagName(l10n);
  }

  Future<void> _applyProjectTemplate(ProjectTemplate template) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final hasContent =
        _titleController.text.trim().isNotEmpty ||
        _descController.text.trim().isNotEmpty ||
        _objectiveController.text.trim().isNotEmpty;
    if (hasContent) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.card,
          title: Text(l10n.applyTemplateConfirmTitle),
          content: Text(l10n.applyTemplateConfirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.apply),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    _titleController.text = template.localizedName(l10n);
    _descController.clear();
    _objectiveController.text = template.localizedObjective(l10n);
    final nextTags = {..._tagIds, template.tagId}.toList();
    setState(() {
      _selectedTemplate = template;
      _emoji = template.emoji;
      _colorValue = template.colorValue;
      _tagIds = nextTags;
      _saveError = false;
      _deadlineError = null;
    });
  }

  Widget _buildProjectTemplateSection(
    AppLocalizations l10n,
    BrainColors colors,
  ) {
    final template = _selectedTemplate;
    if (template == null) {
      return Card(
        color: colors.card,
        child: ListTile(
          leading: Icon(Icons.auto_awesome_outlined, color: colors.accent),
          title: Text(l10n.projectTemplateSectionTitle),
          trailing: TextButton.icon(
            onPressed: _showProjectTemplatePicker,
            icon: const Icon(Icons.arrow_forward, size: 18),
            label: Text(l10n.projectTemplateBrowse),
          ),
        ),
      );
    }

    final milestoneCount = template.tasks
        .where((task) => task.isMilestone)
        .length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.projectTemplateSectionTitle,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.projectTemplateChange,
                onPressed: _showProjectTemplatePicker,
                icon: const Icon(Icons.swap_horiz),
              ),
            ],
          ),
          Text(
            template.localizedName(l10n),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              Chip(
                label: Text(_templateTagLabel(context, template, l10n)),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.projectTemplateSummary(template.tasks.length, milestoneCount),
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.projectTemplateTasks,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          ...template.tasks.map(
            (task) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    task.isMilestone
                        ? Icons.flag_outlined
                        : Icons.check_circle_outline,
                    size: 17,
                    color: task.isMilestone
                        ? colors.orange
                        : colors.textTertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(task.localizedTitle(l10n))),
                  if (task.isMilestone)
                    Text(
                      l10n.taskMilestone,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _selectedTemplate = null),
              child: Text(l10n.projectTemplateRemove),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteProject(Project project) async {
    final projects = context.read<ProjectsProvider>();
    final confirm = await showDeleteConfirmation(
      context,
      itemName: project.title,
    );
    if (confirm == true) {
      final pid = project.id;
      final deleted = await projects.deleteProject(pid);
      if (deleted && mounted) {
        final l10n = AppLocalizations.of(context);
        final provider = projects;
        Navigator.pop(context);
        showSuccessNotification(
          l10n.projectDeleted,
          actionLabel: l10n.undo,
          onAction: () => provider.restoreProject(pid),
        );
      }
    }
  }

  void _showEmojiPicker() {
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).emoji,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: BrainTheme.projectEmojis.map((emoji) {
                  return GestureDetector(
                    onTap: () {
                      _updateForm(() => _emoji = emoji);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: emoji == _emoji
                              ? colors.accent
                              : colors.border,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── HEADER SLIVER ───────────────────────────────────────────────────────

class _HeaderSliver extends StatelessWidget {
  final Project project;
  final double progress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleFavorite;
  final ValueChanged<ProjectStatus> onStatusChanged;

  const _HeaderSliver({
    required this.project,
    required this.progress,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleFavorite,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final projColor = Color(project.colorValue);

    final colors = BrainColors.of(context);
    final expandedHeight = (MediaQuery.sizeOf(context).height * 0.25)
        .clamp(190.0, 245.0)
        .toDouble();

    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: false,
      floating: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        tooltip: l10n.goBack,
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.arrow_back, color: colors.onAccent, size: 20),
        ),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        IconButton(
          tooltip: project.isFavorite
              ? l10n.removeFromFavorites
              : l10n.addToFavorites,
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(
              project.isFavorite
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: project.isFavorite
                  ? colors.priorityMedium
                  : colors.onAccent,
              size: 18,
            ),
          ),
          onPressed: onToggleFavorite,
        ),
        IconButton(
          tooltip: l10n.edit,
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.edit_outlined, color: colors.onAccent, size: 18),
          ),
          onPressed: onEdit,
        ),
        IconButton(
          tooltip: l10n.delete,
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.delete_outline, color: colors.onAccent, size: 18),
          ),
          onPressed: onDelete,
        ),
        const SizedBox(width: 4),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                projColor,
                projColor.withValues(alpha: 0.6),
                colors.scaffoldBackground,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                right: -40,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Positioned(
                bottom: 40,
                left: -30,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.03),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.45),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  project.emoji,
                                  style: const TextStyle(fontSize: 32),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    project.title,
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: colors.onAccent,
                                      letterSpacing: -0.5,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _HeaderBadge(
                                        label: project.status.label(context),
                                        color: projectStatusColor(
                                          project.status,
                                          colors,
                                        ),
                                        icon: project.status.icon,
                                      ),
                                      _HeaderBadge(
                                        label: project.priority.label(context),
                                        color: projectPriorityColor(
                                          project.priority,
                                          colors,
                                        ),
                                        icon: Icons.flag_outlined,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (project.objective.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(
                                Icons.track_changes,
                                size: 14,
                                color: colors.onAccent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  project.objective,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.onAccent,
                                    height: 1.3,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _HeaderBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.readableText(color),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── QUICK ACTIONS ──────────────────────────────────────────────────────

class _QuickActions extends StatelessWidget {
  final Project project;

  const _QuickActions({required this.project});

  Future<void> _changeStatus(BuildContext context, ProjectStatus status) async {
    if (status == project.status) return;
    final provider = context.read<ProjectsProvider>();
    await provider.updateProject(project.copyWith(status: status));
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    // One clear action matrix per state: completed only offers Reopen (no
    // duplicate Activate); abandoned is never silently converted to paused.
    final actions =
        <({IconData icon, String label, Color color, VoidCallback onTap})>[];
    switch (project.status) {
      case ProjectStatus.active:
        actions.add((
          icon: Icons.check_circle_outline,
          label: l10n.complete,
          color: colors.green,
          onTap: () => _changeStatus(context, ProjectStatus.completed),
        ));
        actions.add((
          icon: Icons.pause_circle_outline,
          label: l10n.projectPause,
          color: colors.orange,
          onTap: () => _changeStatus(context, ProjectStatus.paused),
        ));
      case ProjectStatus.paused:
        actions.add((
          icon: Icons.check_circle_outline,
          label: l10n.complete,
          color: colors.green,
          onTap: () => _changeStatus(context, ProjectStatus.completed),
        ));
        actions.add((
          icon: Icons.play_circle_outline,
          label: l10n.projectResume,
          color: colors.blue,
          onTap: () => _changeStatus(context, ProjectStatus.active),
        ));
      case ProjectStatus.completed:
        actions.add((
          icon: Icons.undo_rounded,
          label: l10n.projectReopen,
          color: colors.blue,
          onTap: () => _changeStatus(context, ProjectStatus.active),
        ));
      case ProjectStatus.abandoned:
        actions.add((
          icon: Icons.replay_rounded,
          label: l10n.projectReopen,
          color: colors.blue,
          onTap: () => _changeStatus(context, ProjectStatus.active),
        ));
    }
    actions.add((
      icon: Icons.add_task_rounded,
      label: l10n.createTask,
      color: colors.accent,
      onTap: () => showTaskCreateSheet(
        context,
        TaskStatus.pending,
        context.read<TasksProvider>(),
        projectId: project.id,
      ),
    ));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            _QuickActionButton(
              icon: actions[i].icon,
              label: actions[i].label,
              color: actions[i].color,
              onTap: actions[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final foreground = colors.readableText(color);
    final radius = BorderRadius.circular(BrainRadius.scale(16));
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: Tooltip(
          message: label,
          child: Material(
            color: color.withValues(alpha: 0.11),
            borderRadius: radius,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: color.withValues(alpha: 0.24),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 21, color: foreground),
                    const SizedBox(height: 5),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── PROJECT META ───────────────────────────────────────────────────────

class _ProjectMeta extends StatelessWidget {
  final Project project;
  final double progress;
  final int totalTasks;
  final int completedTasks;
  final int notesCount;

  const _ProjectMeta({
    required this.project,
    required this.progress,
    required this.totalTasks,
    required this.completedTasks,
    required this.notesCount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              _MetaCard(
                icon: Icons.task_alt,
                value: '$totalTasks',
                label: AppLocalizations.of(context).totalTasks,
                color: colors.accent,
              ),
              const SizedBox(width: 10),
              _MetaCard(
                icon: Icons.check_circle,
                value: '$completedTasks',
                label: AppLocalizations.of(context).completedTasks,
                color: colors.green,
              ),
              const SizedBox(width: 10),
              _MetaCard(
                icon: Icons.note_outlined,
                value: '$notesCount',
                label: AppLocalizations.of(context).notes,
                color: colors.blue,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Color(project.colorValue).withValues(alpha: 0.24),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    Color(project.colorValue).withValues(alpha: 0.12),
                    colors.card,
                  ),
                  colors.card,
                ],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).projectsProgress,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(progress * 100).toInt()}% ${AppLocalizations.of(context).statusCompleted}',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Semantics(
                        label:
                            '${AppLocalizations.of(context).projectsProgress} ${(progress * 100).round()}%',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 10,
                            backgroundColor: colors.border,
                            valueColor: AlwaysStoppedAnimation(
                              Color(project.colorValue),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 60,
                  height: 60,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 60,
                        height: 60,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 5,
                          backgroundColor: colors.border,
                          valueColor: AlwaysStoppedAnimation(
                            Color(project.colorValue),
                          ),
                        ),
                      ),
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(project.colorValue),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _DetailMeta(
                icon: Icons.play_circle_outline_rounded,
                label: AppLocalizations.of(context).startDate,
                value: DateFormat(
                  FormatPrefs.longDate(),
                  AppLocalizations.of(context).localeName,
                ).format(project.startDate),
              ),
              const SizedBox(width: 10),
              _DetailMeta(
                icon: Icons.event_outlined,
                label: project.deadline != null
                    ? AppLocalizations.of(context).dueDate
                    : AppLocalizations.of(context).noDueDate,
                value: project.deadline != null
                    ? DateFormat(
                        FormatPrefs.longDate(),
                        AppLocalizations.of(context).localeName,
                      ).format(project.deadline!)
                    : '—',
                valueColor:
                    project.deadline != null &&
                        (project.status == ProjectStatus.active ||
                            project.status == ProjectStatus.paused) &&
                        dateOnly(
                          project.deadline!,
                        ).isBefore(dateOnly(DateTime.now()))
                    ? colors.red
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _MetaCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border.withValues(alpha: 0.8)),
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: colors.readableText(color)),
            ),
            const SizedBox(height: 7),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
                letterSpacing: -0.5,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailMeta extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailMeta({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colors.textTertiary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 11, color: colors.textTertiary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: valueColor != null
                          ? colors.readableText(valueColor!)
                          : colors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── TAB BAR DELEGATE ───────────────────────────────────────────────────

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabController tabController;
  final int tasksCount;
  final int notesCount;

  _TabBarDelegate({
    required this.tabController,
    required this.tasksCount,
    required this.notesCount,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final colors = BrainColors.of(context);
    return Container(
      height: 56,
      color: colors.scaffoldBackground,
      child: TabBar(
        controller: tabController,
        labelColor: colors.accentText,
        unselectedLabelColor: colors.textTertiary,
        indicatorColor: colors.accent,
        indicatorSize: TabBarIndicatorSize.label,
        indicatorWeight: 3,
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        tabs: [
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline, size: 16),
                  const SizedBox(width: 6),
                  Text(AppLocalizations.of(context).details),
                ],
              ),
            ),
          ),
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.task_alt, size: 16),
                  const SizedBox(width: 6),
                  Text(AppLocalizations.of(context).tasks),
                  if (tasksCount > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$tasksCount',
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
          ),
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.note_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text(AppLocalizations.of(context).notes),
                  if (notesCount > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$notesCount',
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
          ),
        ],
      ),
    );
  }

  @override
  double get maxExtent => 56;
  @override
  double get minExtent => 56;

  @override
  bool shouldRebuild(_TabBarDelegate oldDelegate) {
    return tasksCount != oldDelegate.tasksCount ||
        notesCount != oldDelegate.notesCount;
  }
}

// ─── INFO TAB ───────────────────────────────────────────────────────────

class _ProjectInfoTab extends StatelessWidget {
  final String projectId;

  const _ProjectInfoTab({required this.projectId});

  String _formatDate(BuildContext context, DateTime date) => DateFormat(
    FormatPrefs.longDate(padded: false),
    AppLocalizations.of(context).localeName,
  ).format(date);

  @override
  Widget build(BuildContext context) {
    return Consumer4<
      ProjectsProvider,
      TasksProvider,
      NotesProvider,
      TagsProvider
    >(
      builder: (context, projects, tasks, notes, tags, _) {
        final project = projects.getProjectById(projectId);
        if (project == null) return const SizedBox.shrink();
        final colors = BrainColors.of(context);
        final l10n = AppLocalizations.of(context);
        final projectTasks = linkedTasksForProject(project, tasks.tasks);
        final projectNotes = linkedNotesForProject(
          project,
          notes.notes,
        ).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        final completed = projectTasks
            .where((t) => t.status == TaskStatus.completed)
            .length;
        final progress = projectProgress(
          project,
          completedTasks: completed,
          totalTasks: projectTasks.length,
        );
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final overdueTasks = projectTasks.where((t) => t.isOverdueAt(now)).length;
        final inProgressTasks = projectTasks
            .where((t) => t.status == TaskStatus.inProgress)
            .length;
        final selectedTags = project.tags
            .map(tags.getById)
            .whereType<Tag>()
            .toList();
        final projectColor = Color(project.colorValue);
        final deadline = project.deadline;
        final deadlineDay = deadline == null
            ? null
            : DateTime(deadline.year, deadline.month, deadline.day);
        final daysLeft = deadlineDay?.difference(today).inDays;
        final deadlineColor = daysLeft != null && daysLeft < 0 &&
                project.status != ProjectStatus.completed
            ? colors.red
            : null;
        final description = project.description.trim();
        final objective = project.objective.trim();

        return RefreshIndicator(
          onRefresh: () => Future.wait([
            projects.loadProjects(),
            tasks.loadTasks(),
            notes.loadNotes(),
            context.read<GoalsProvider>().loadGoals(),
          ]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              100 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              ContextualRelationsPanel(
                entityType: ContextualRelationEntity.project,
                entityId: projectId,
                margin: const EdgeInsets.only(bottom: 12),
              ),
              if (description.isNotEmpty || objective.isNotEmpty)
                ExpandableDetailSection(
                  key: const ValueKey('project-section-summary'),
                  title: l10n.detailSummary,
                  icon: Icons.segment_rounded,
                  accentColor: projectColor,
                  subtitle: objective.isNotEmpty ? objective : description,
                  children: [
                    if (objective.isNotEmpty) ...[
                      Text(
                        l10n.objective,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        objective,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                    if (objective.isNotEmpty && description.isNotEmpty)
                      const SizedBox(height: 12),
                    if (description.isNotEmpty) ...[
                      Text(
                        l10n.description,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ExpandableDetailSection(
                key: const ValueKey('project-section-planning'),
                title: l10n.detailPlanning,
                icon: Icons.event_note_rounded,
                accentColor: colors.cyan,
                subtitle: deadline == null
                    ? l10n.projectPlanned
                    : '${l10n.projectDeadline}: ${_formatDate(context, deadline)}',
                children: [
                  _infoRow(
                    Icons.play_circle_outline_rounded,
                    l10n.startDate,
                    _formatDate(context, project.startDate),
                    colors,
                  ),
                  const SizedBox(height: 8),
                  _infoRow(
                    Icons.event_rounded,
                    l10n.projectDeadline,
                    deadline == null
                        ? '\u2014'
                        : _formatDate(context, deadline),
                    colors,
                    valueColor: deadlineColor,
                  ),
                  if (daysLeft != null) ...[
                    const SizedBox(height: 8),
                    _infoRow(
                      Icons.hourglass_bottom_rounded,
                      l10n.detailDaysLeft,
                      '$daysLeft',
                      colors,
                      valueColor: deadlineColor,
                    ),
                  ],
                  const SizedBox(height: 8),
                  _infoRow(
                    Icons.calendar_today_outlined,
                    l10n.itemCreated,
                    _formatDate(context, project.createdAt),
                    colors,
                  ),
                  const SizedBox(height: 8),
                  _infoRow(
                    Icons.update_rounded,
                    l10n.itemUpdated,
                    _formatDate(context, project.updatedAt),
                    colors,
                  ),
                ],
              ),
              if (selectedTags.isNotEmpty || project.areas.isNotEmpty)
                ExpandableDetailSection(
                  key: const ValueKey('project-section-tags'),
                  title: l10n.tags,
                  icon: Icons.sell_outlined,
                  accentColor: colors.pink,
                  subtitle: selectedTags.isEmpty
                      ? null
                      : selectedTags.map((tag) => tag.name).join(' · '),
                  children: [
                    if (selectedTags.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in selectedTags)
                            DetailPill(
                              label: tag.name,
                              color: tag.color,
                              icon: Icons.sell_outlined,
                            ),
                        ],
                      ),
                    if (project.areas.isNotEmpty) ...[
                      if (selectedTags.isNotEmpty) const SizedBox(height: 12),
                      Text(
                        l10n.projectAreas,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final area in project.areas)
                            Chip(
                              label: Text(area),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ExpandableDetailSection(
                key: const ValueKey('project-section-stats'),
                title: l10n.statistics,
                icon: Icons.analytics_outlined,
                accentColor: colors.accent,
                subtitle: '${(progress * 100).round()}% · ${projectTasks.length} '
                    '${l10n.projectTasksLabel.toLowerCase()}',
                children: [
                  Row(
                    children: [
                      _StatTile(
                        icon: Icons.pending_outlined,
                        value: '${projectTasks.length - completed}',
                        label: l10n.notCompletedTasks,
                        color: colors.orange,
                      ),
                      const SizedBox(width: 8),
                      _StatTile(
                        icon: Icons.play_circle_outline,
                        value: '$inProgressTasks',
                        label: l10n.statusInProgress,
                        color: colors.blue,
                      ),
                      const SizedBox(width: 8),
                      _StatTile(
                        icon: Icons.warning_amber_rounded,
                        value: '$overdueTasks',
                        label: l10n.overdue,
                        color: colors.red,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _StatTile(
                        icon: Icons.check_circle_outline,
                        value: '$completed',
                        label: l10n.completedTasks,
                        color: colors.green,
                      ),
                      const SizedBox(width: 8),
                      _StatTile(
                        icon: Icons.notes_outlined,
                        value: '${projectNotes.length}',
                        label: l10n.notes,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 8),
                      _StatTile(
                        icon: Icons.percent_rounded,
                        value: '${(progress * 100).round()}%',
                        label: l10n.projectsProgress,
                        color: colors.purple,
                      ),
                    ],
                  ),
                  if (projectTasks.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: colors.border,
                        valueColor: AlwaysStoppedAnimation(projectColor),
                      ),
                    ),
                  ],
                ],
              ),
              if (projectTasks.isNotEmpty)
                ExpandableDetailSection(
                  key: const ValueKey('project-section-task-status'),
                  title: l10n.tasksByStatus,
                  icon: Icons.schedule_outlined,
                  accentColor: colors.blue,
                  children: [
                    _taskStatusRow(
                      l10n.pendingTasks,
                      projectTasks
                          .where((t) => t.status == TaskStatus.pending)
                          .length,
                      projectTasks.length,
                      colors.textTertiary,
                      colors,
                    ),
                    const SizedBox(height: 10),
                    _taskStatusRow(
                      l10n.statusInProgress,
                      inProgressTasks,
                      projectTasks.length,
                      colors.blue,
                      colors,
                    ),
                    const SizedBox(height: 10),
                    _taskStatusRow(
                      l10n.completedTasks,
                      completed,
                      projectTasks.length,
                      colors.green,
                      colors,
                    ),
                    const SizedBox(height: 10),
                    _taskStatusRow(
                      l10n.statusCancelled,
                      projectTasks
                          .where((t) => t.status == TaskStatus.cancelled)
                          .length,
                      projectTasks.length,
                      colors.red,
                      colors,
                    ),
                  ],
                ),
              if (projectNotes.isNotEmpty)
                ExpandableDetailSection(
                  key: const ValueKey('project-section-notes'),
                  title: l10n.recentNotes,
                  icon: Icons.notes_outlined,
                  accentColor: colors.accent,
                  subtitle: '${projectNotes.length}',
                  children: [
                    ...projectNotes
                        .take(3)
                        .map(
                          (note) => Semantics(
                            button: true,
                            label: '${l10n.note}: ${note.title}',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/note-detail',
                                arguments: note.id,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: colors.surface,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Center(
                                        child: Text(
                                          note.emoji,
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            note.title,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              color: colors.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            _formatDate(context, note.updatedAt),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: colors.textTertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: colors.textTertiary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoRow(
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
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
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

  Widget _taskStatusRow(
    String label,
    int count,
    int total,
    Color color,
    BrainColors colors,
  ) {
    final pct = total > 0 ? count / total : 0.0;
    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 30,
          child: Text(
            '$count',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.readableText(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: colors.textTertiary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ─── TASKS TAB ──────────────────────────────────────────────────────────

class _ProjectTasksTab extends StatefulWidget {
  final String projectId;

  const _ProjectTasksTab({required this.projectId});

  @override
  State<_ProjectTasksTab> createState() => _ProjectTasksTabState();
}

enum _ProjectTaskFilter { all, pending, inProgress, completed, cancelled }

enum _ProjectTaskSort { dueDate, priority, title, recent }

class _ProjectTasksTabState extends State<_ProjectTasksTab> {
  final _searchController = TextEditingController();
  String _query = '';
  _ProjectTaskFilter _filter = _ProjectTaskFilter.all;
  _ProjectTaskSort _sort = _ProjectTaskSort.dueDate;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _filterLabel(AppLocalizations l10n, _ProjectTaskFilter filter) {
    return switch (filter) {
      _ProjectTaskFilter.all => l10n.all,
      _ProjectTaskFilter.pending => l10n.statusPending,
      _ProjectTaskFilter.inProgress => l10n.statusInProgress,
      _ProjectTaskFilter.completed => l10n.statusCompleted,
      _ProjectTaskFilter.cancelled => l10n.statusCancelled,
    };
  }

  String _sortLabel(AppLocalizations l10n, _ProjectTaskSort sort) {
    return switch (sort) {
      _ProjectTaskSort.dueDate => l10n.sortDueDate,
      _ProjectTaskSort.priority => l10n.sortPriority,
      _ProjectTaskSort.title => l10n.sortTitle,
      _ProjectTaskSort.recent => l10n.sortRecent,
    };
  }

  List<Task> _visibleTasks(List<Task> tasks) {
    final query = _query.trim().toLowerCase();
    final filtered = tasks.where((task) {
      final statusOk = switch (_filter) {
        _ProjectTaskFilter.all => true,
        _ProjectTaskFilter.pending => task.status == TaskStatus.pending,
        _ProjectTaskFilter.inProgress => task.status == TaskStatus.inProgress,
        _ProjectTaskFilter.completed => task.status == TaskStatus.completed,
        _ProjectTaskFilter.cancelled => task.status == TaskStatus.cancelled,
      };
      if (!statusOk) return false;
      if (query.isEmpty) return true;
      return '${task.title} ${task.description}'.toLowerCase().contains(query);
    }).toList();
    filtered.sort((a, b) {
      switch (_sort) {
        case _ProjectTaskSort.dueDate:
          final ad = a.dueDate;
          final bd = b.dueDate;
          if (ad == null && bd == null) {
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          }
          if (ad == null) return 1;
          if (bd == null) return -1;
          return ad.compareTo(bd);
        case _ProjectTaskSort.priority:
          return b.priority.index.compareTo(a.priority.index);
        case _ProjectTaskSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case _ProjectTaskSort.recent:
          return b.updatedAt.compareTo(a.updatedAt);
      }
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ProjectsProvider, TasksProvider>(
      builder: (context, projects, provider, _) {
        final project = projects.getProjectById(widget.projectId);
        if (project == null) return const SizedBox.shrink();
        final tasks = linkedTasksForProject(project, provider.tasks);
        final colors = BrainColors.of(context);
        final l10n = AppLocalizations.of(context);
        if (tasks.isEmpty) {
          return _ScrollableEmptyState(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('📋', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(
                  l10n.noTasks,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: colors.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.emptyStateDescription,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: colors.textTertiary),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const ValueKey('project-tasks-empty-create'),
                  onPressed: () => showTaskCreateSheet(
                    context,
                    TaskStatus.pending,
                    provider,
                    projectId: widget.projectId,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.createTask),
                ),
              ],
            ),
          );
        }
        final visible = _visibleTasks(tasks);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: AppSearchField(
                controller: _searchController,
                hintText: l10n.searchTasks,
                onChanged: (value) => setState(() => _query = value),
                onCleared: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    DetailComboChip<_ProjectTaskFilter>(
                      icon: Icons.filter_alt_outlined,
                      label: l10n.status,
                      value: _filterLabel(l10n, _filter),
                      color: Color(project.colorValue),
                      options: [
                        for (final filter in _ProjectTaskFilter.values)
                          DetailComboOption(
                            value: filter,
                            label: _filterLabel(l10n, filter),
                          ),
                      ],
                      onSelected: (filter) => setState(() => _filter = filter),
                    ),
                    const SizedBox(width: 8),
                    DetailComboChip<_ProjectTaskSort>(
                      icon: Icons.sort_rounded,
                      label: l10n.sortBy,
                      value: _sortLabel(l10n, _sort),
                      color: colors.blue,
                      options: [
                        for (final sort in _ProjectTaskSort.values)
                          DetailComboOption(
                            value: sort,
                            label: _sortLabel(l10n, sort),
                          ),
                      ],
                      onSelected: (sort) => setState(() => _sort = sort),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 36),
                        Icon(
                          Icons.search_off_rounded,
                          size: 34,
                          color: colors.textTertiary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            l10n.noResults,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    )
                  : PaginatedListView<Task>(
                      items: visible,
                      onRefresh: provider.loadTasks,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      itemBuilder: (context, task) => TaskCard(
                        task: task,
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/task',
                          arguments: task.id,
                        ),
                        onToggle: () => provider.toggleTaskStatus(task.id),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

// ─── NOTES TAB ──────────────────────────────────────────────────────────

class _ProjectNotesTab extends StatefulWidget {
  final String projectId;

  const _ProjectNotesTab({required this.projectId});

  @override
  State<_ProjectNotesTab> createState() => _ProjectNotesTabState();
}

enum _ProjectNoteSort { recent, title }

class _ProjectNotesTabState extends State<_ProjectNotesTab> {
  final _searchController = TextEditingController();
  String _query = '';
  _ProjectNoteSort _sort = _ProjectNoteSort.recent;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _sortLabel(AppLocalizations l10n, _ProjectNoteSort sort) {
    return switch (sort) {
      _ProjectNoteSort.recent => l10n.sortRecent,
      _ProjectNoteSort.title => l10n.sortTitle,
    };
  }

  List<Note> _visibleNotes(List<Note> notes) {
    final query = _query.trim().toLowerCase();
    final filtered = notes.where((note) {
      if (query.isEmpty) return true;
      return '${note.title} ${note.content}'.toLowerCase().contains(query);
    }).toList();
    filtered.sort((a, b) {
      switch (_sort) {
        case _ProjectNoteSort.recent:
          return b.updatedAt.compareTo(a.updatedAt);
        case _ProjectNoteSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ProjectsProvider, NotesProvider>(
      builder: (context, projects, provider, _) {
        final project = projects.getProjectById(widget.projectId);
        if (project == null) return const SizedBox.shrink();
        final notes = linkedNotesForProject(project, provider.notes);
        final colors = BrainColors.of(context);
        final l10n = AppLocalizations.of(context);
        if (notes.isEmpty) {
          return _ScrollableEmptyState(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('📝', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(
                  l10n.emptyNotes,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: colors.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.emptyStateDescription,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: colors.textTertiary),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const ValueKey('project-notes-empty-create'),
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/note',
                    arguments: {'projectId': widget.projectId},
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.createNote),
                ),
              ],
            ),
          );
        }
        final visible = _visibleNotes(notes);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: AppSearchField(
                controller: _searchController,
                hintText: l10n.searchInNotes,
                onChanged: (value) => setState(() => _query = value),
                onCleared: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: DetailComboChip<_ProjectNoteSort>(
                  icon: Icons.sort_rounded,
                  label: l10n.sortBy,
                  value: _sortLabel(l10n, _sort),
                  color: colors.accent,
                  options: [
                    for (final sort in _ProjectNoteSort.values)
                      DetailComboOption(
                        value: sort,
                        label: _sortLabel(l10n, sort),
                      ),
                  ],
                  onSelected: (sort) => setState(() => _sort = sort),
                ),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 36),
                        Icon(
                          Icons.search_off_rounded,
                          size: 34,
                          color: colors.textTertiary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            l10n.noResults,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    )
                  : PaginatedListView<Note>(
                      items: visible,
                      onRefresh: provider.loadNotes,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      itemBuilder: (context, note) => NoteCard(
                        note: note,
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/note',
                          arguments: note.id,
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Empty tab content that can scroll when the remaining viewport is short
/// (small phones, open keyboard, expanded detail header) and keeps its CTA
/// reachable inside SafeArea.
class _ScrollableEmptyState extends StatelessWidget {
  final Widget child;

  const _ScrollableEmptyState({required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 0.0;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── FORM META GRID ─────────────────────────────────────────────────────

class _ProjectMetaGrid extends StatelessWidget {
  final ProjectStatus status;
  final TaskPriority priority;
  final DateTime startDate;
  final DateTime? deadline;
  final String? deadlineError;
  final GlobalKey? deadlineFieldKey;
  final String? currentProjectId;
  final List<String> goalIds;
  final List<String> taskIds;
  final List<String> noteIds;
  final List<String> tagIds;
  final List<String> areas;
  final ValueChanged<ProjectStatus> onStatusChanged;
  final ValueChanged<TaskPriority> onPriorityChanged;
  final ValueChanged<DateTime> onStartDateChanged;
  final ValueChanged<DateTime?> onDeadlineChanged;
  final ValueChanged<List<String>> onGoalIdsChanged;
  final ValueChanged<List<String>> onTaskIdsChanged;
  final ValueChanged<List<String>> onNoteIdsChanged;
  final ValueChanged<List<String>> onTagIdsChanged;
  final ValueChanged<List<String>> onAreasChanged;

  const _ProjectMetaGrid({
    required this.status,
    required this.priority,
    required this.startDate,
    required this.deadline,
    required this.deadlineError,
    this.deadlineFieldKey,
    required this.currentProjectId,
    required this.goalIds,
    required this.taskIds,
    required this.noteIds,
    required this.tagIds,
    required this.areas,
    required this.onStatusChanged,
    required this.onPriorityChanged,
    required this.onStartDateChanged,
    required this.onDeadlineChanged,
    required this.onGoalIdsChanged,
    required this.onTaskIdsChanged,
    required this.onNoteIdsChanged,
    required this.onTagIdsChanged,
    required this.onAreasChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final statusField = _MetaField(
      label: l10n.status,
      child: DropdownButton<ProjectStatus>(
        value: status,
        isExpanded: true,
        dropdownColor: colors.card,
        underline: const SizedBox.shrink(),
        items: ProjectStatus.values
            .map(
              (s) => DropdownMenuItem(
                value: s,
                child: Row(
                  children: [
                    Icon(
                      s.icon,
                      size: 16,
                      color: projectStatusColor(s, colors),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.label(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
        onChanged: (value) => onStatusChanged(value!),
      ),
    );
    final priorityField = _MetaField(
      label: l10n.sortPriority,
      child: DropdownButton<TaskPriority>(
        value: priority,
        isExpanded: true,
        dropdownColor: colors.card,
        underline: const SizedBox.shrink(),
        items: TaskPriority.values
            .map(
              (p) => DropdownMenuItem(
                value: p,
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: projectPriorityColor(p, colors),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.label(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
        onChanged: (value) => onPriorityChanged(value!),
      ),
    );
    final startField = _DateField(
      label: l10n.startDate,
      date: startDate,
      onChanged: (value) {
        if (value != null) onStartDateChanged(value);
      },
    );
    final deadlineField = _DateField(
      key: deadlineFieldKey,
      label: l10n.dueDate,
      date: deadline,
      nullable: true,
      errorText: deadlineError,
      onChanged: onDeadlineChanged,
    );
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 380
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    statusField,
                    const SizedBox(height: 12),
                    priorityField,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: statusField),
                    const SizedBox(width: 12),
                    Expanded(child: priorityField),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 380
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    startField,
                    const SizedBox(height: 12),
                    deadlineField,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: startField),
                    const SizedBox(width: 12),
                    Expanded(child: deadlineField),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        Consumer<TagsProvider>(
          builder: (context, tagsProvider, _) {
            final l10n = AppLocalizations.of(context);
            final selectedTags = tagIds
                .map(tagsProvider.getById)
                .whereType<Tag>()
                .toList();
            return RelationField(
              icon: Icons.sell_outlined,
              label: l10n.tags,
              value: selectedTags.isEmpty
                  ? l10n.noTags
                  : selectedTags.map((tag) => tag.name).join(', '),
              isSet: selectedTags.isNotEmpty,
              accent: colors.accent,
              onTap: () async {
                FocusScope.of(context).unfocus();
                final selected = await showTagManagerPickerModal(
                  context,
                  tagIds.toSet(),
                  type: TagType.project,
                );
                if (context.mounted) onTagIdsChanged(selected.toList());
              },
            );
          },
        ),
        const SizedBox(height: 12),
        RelationField(
          icon: Icons.workspaces_outline,
          label: AppLocalizations.of(context).projectAreas,
          value: areas.isEmpty
              ? AppLocalizations.of(context).noAreas
              : areas.join(', '),
          isSet: areas.isNotEmpty,
          accent: colors.orange,
          onTap: () {
            FocusScope.of(context).unfocus();
            unawaited(_editAreas(context, areas, onAreasChanged));
          },
        ),
        const SizedBox(height: 12),
        Consumer<GoalsProvider>(
          builder: (context, goals, _) {
            final selectedGoals = goals.goals
                .where((g) => goalIds.contains(g.id))
                .toList();
            return RelationField(
              icon: Icons.track_changes_outlined,
              label: AppLocalizations.of(context).goals,
              value: selectedGoals.isEmpty
                  ? AppLocalizations.of(context).noGoals
                  : selectedGoals.map((goal) => goal.title).join(', '),
              isSet: selectedGoals.isNotEmpty,
              accent: selectedGoals.isNotEmpty
                  ? Color(selectedGoals.first.colorValue)
                  : colors.accent,
              onTap: () {
                FocusScope.of(context).unfocus();
                _showGoalPicker(
                  context,
                  goals.goals,
                  goalIds,
                  onGoalIdsChanged,
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),
        Consumer<TasksProvider>(
          builder: (context, tasks, _) {
            final selectedTasks = tasks.tasks
                .where((t) => taskIds.contains(t.id))
                .toList();
            return RelationField(
              icon: Icons.task_alt_rounded,
              label: AppLocalizations.of(context).tasks,
              value: selectedTasks.isEmpty
                  ? AppLocalizations.of(context).selectTasks
                  : selectedTasks.map((task) => task.title).join(', '),
              isSet: selectedTasks.isNotEmpty,
              accent: colors.blue,
              onTap: () {
                FocusScope.of(context).unfocus();
                _showTaskPicker(
                  context,
                  tasks.tasks,
                  taskIds,
                  onTaskIdsChanged,
                  currentProjectId: currentProjectId,
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),
        Consumer<NotesProvider>(
          builder: (context, notes, _) {
            final selectedNotes = notes.notes
                .where((n) => noteIds.contains(n.id))
                .toList();
            return RelationField(
              icon: Icons.note_outlined,
              label: AppLocalizations.of(context).notes,
              value: selectedNotes.isEmpty
                  ? AppLocalizations.of(context).selectNotes
                  : selectedNotes.map((note) => note.title).join(', '),
              isSet: selectedNotes.isNotEmpty,
              accent: colors.orange,
              onTap: () {
                FocusScope.of(context).unfocus();
                _showNotePicker(
                  context,
                  notes.notes,
                  noteIds,
                  onNoteIdsChanged,
                  currentProjectId: currentProjectId,
                );
              },
            );
          },
        ),
        Consumer2<TasksProvider, NotesProvider>(
          builder: (context, tasks, notes, _) {
            final movesTasks = tasks.tasks.any(
              (task) =>
                  taskIds.contains(task.id) &&
                  task.projectId != null &&
                  task.projectId != currentProjectId,
            );
            final movesNotes = notes.notes.any(
              (note) =>
                  noteIds.contains(note.id) &&
                  note.projectId != null &&
                  note.projectId != currentProjectId,
            );
            if (!movesTasks && !movesNotes) return const SizedBox.shrink();
            final l10n = AppLocalizations.of(context);
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: colors.orange,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.projectReassignWarning,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.readableText(colors.orange),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  static Future<void> _editAreas(
    BuildContext context,
    List<String> current,
    ValueChanged<List<String>> onDone,
  ) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AreasEditorDialog(initialAreas: current),
    );
    if (result != null && context.mounted) onDone(result);
  }

  static void _showGoalPicker(
    BuildContext context,
    List<Goal> allGoals,
    List<String> currentIds,
    ValueChanged<List<String>> onDone,
  ) {
    _showSelectionPicker(
      context: context,
      currentIds: currentIds,
      onDone: onDone,
      searchHint: AppLocalizations.of(context).searchInGoals,
      emptyLabel: AppLocalizations.of(context).noGoals,
      items: [
        for (final goal in allGoals)
          _SelectionItem(
            id: goal.id,
            title: goal.title,
            subtitle: goal.horizon.label(context),
            selectedColor: Color(goal.colorValue),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Color(goal.colorValue).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(
                  Icons.track_changes_outlined,
                  size: 18,
                  color: Color(goal.colorValue),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static void _showTaskPicker(
    BuildContext context,
    List<Task> allTasks,
    List<String> currentIds,
    ValueChanged<List<String>> onDone, {
    String? currentProjectId,
  }) {
    final colors = BrainColors.of(context);
    _showSelectionPicker(
      context: context,
      currentIds: currentIds,
      currentProjectId: currentProjectId,
      onDone: onDone,
      searchHint: AppLocalizations.of(context).searchTasks,
      emptyLabel: AppLocalizations.of(context).noTasks,
      items: [
        for (final task in allTasks)
          _SelectionItem(
            id: task.id,
            linkedProjectId: task.projectId,
            title: task.title,
            subtitle: task.status == TaskStatus.completed
                ? AppLocalizations.of(context).statusCompleted
                : AppLocalizations.of(context).statusPending,
            selectedColor: colors.accent,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(
                  task.status == TaskStatus.completed
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
                  size: 18,
                  color: task.status == TaskStatus.completed
                      ? colors.green
                      : colors.textTertiary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static void _showNotePicker(
    BuildContext context,
    List<Note> allNotes,
    List<String> currentIds,
    ValueChanged<List<String>> onDone, {
    String? currentProjectId,
  }) {
    final colors = BrainColors.of(context);
    _showSelectionPicker(
      context: context,
      currentIds: currentIds,
      currentProjectId: currentProjectId,
      onDone: onDone,
      searchHint: AppLocalizations.of(context).searchInNotes,
      emptyLabel: AppLocalizations.of(context).emptyNotes,
      items: [
        for (final note in allNotes)
          _SelectionItem(
            id: note.id,
            linkedProjectId: note.projectId,
            title: note.title,
            subtitle: note.notebook,
            selectedColor: colors.accent,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.blue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(note.emoji, style: const TextStyle(fontSize: 18)),
              ),
            ),
          ),
      ],
    );
  }

  static void _showSelectionPicker({
    required BuildContext context,
    required List<_SelectionItem> items,
    required List<String> currentIds,
    String? currentProjectId,
    required ValueChanged<List<String>> onDone,
    required String searchHint,
    required String emptyLabel,
  }) {
    FocusScope.of(context).unfocus();
    final searchController = TextEditingController();
    var searchQuery = '';
    final selectedIds = currentIds.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DisposeOnUnmount(
          onDispose: searchController.dispose,
          child: KeyboardAwarePadding(
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final colors = BrainColors.of(context);
              final filtered = searchQuery.isEmpty
                  ? items
                  : items.where((item) {
                      final q = searchQuery.toLowerCase();
                      return item.title.toLowerCase().contains(q);
                    }).toList();

              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: colors.textTertiary.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        controller: searchController,
                        onChanged: (v) => setModalState(() => searchQuery = v),
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: searchHint,
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  tooltip: AppLocalizations.of(
                                    context,
                                  ).clearSearch,
                                  onPressed: () {
                                    searchController.clear();
                                    setModalState(() => searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          filled: true,
                          fillColor: colors.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            emptyLabel,
                            style: TextStyle(color: colors.textTertiary),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              final isSelected = selectedIds.contains(item.id);
                              final linkedProjectId = item.linkedProjectId;
                              final movedFromTitle =
                                  linkedProjectId != null &&
                                      linkedProjectId != currentProjectId
                                  ? context
                                            .read<ProjectsProvider>()
                                            .getProjectById(linkedProjectId)
                                            ?.title ??
                                        AppLocalizations.of(context).project
                                  : null;
                              return ListTile(
                                leading: item.leading,
                                title: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.subtitle.isNotEmpty)
                                      Text(
                                        item.subtitle,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: colors.textTertiary,
                                        ),
                                      ),
                                    if (movedFromTitle != null)
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).reassignedFromProject(movedFromTitle),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: colors.readableText(
                                            colors.orange,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: isSelected
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        size: 22,
                                        color: colors.readableText(
                                          item.selectedColor,
                                        ),
                                      )
                                    : Icon(
                                        Icons.circle_outlined,
                                        size: 22,
                                        color: colors.textTertiary,
                                      ),
                                onTap: () {
                                  setModalState(() {
                                    if (isSelected) {
                                      selectedIds.remove(item.id);
                                    } else {
                                      selectedIds.add(item.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(AppLocalizations.of(context).cancel),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                onDone(selectedIds);
                                Navigator.pop(context);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.accent,
                                foregroundColor: colors.onAccent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(AppLocalizations.of(context).save),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              );
            },
          ),
          ),
        );
      },
    );
  }
}

class _MetaField extends StatelessWidget {
  final String label;
  final Widget child;

  const _MetaField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: child,
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime? date;
  final bool nullable;
  final String? errorText;
  final ValueChanged<DateTime?> onChanged;

  const _DateField({
    super.key,
    required this.label,
    required this.date,
    required this.onChanged,
    this.nullable = false,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetaField(
          label: label,
          child: Container(
            decoration: errorText == null
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: BrainColors.validationError,
                      width: 1.6,
                    ),
                  ),
            child: InkWell(
              onTap: () async {
                // Projects only represent a day; do not persist a hidden hour.
                final selected = await showAppDatePicker(
                  context: context,
                  initialDate: date ?? DateTime.now(),
                  firstDate: DateTime.now().subtract(
                    const Duration(days: 365 * 2),
                  ),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                );
                if (selected != null) onChanged(dateOnly(selected));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        date != null
                            ? DateFormat(
                                FormatPrefs.longDate(),
                                AppLocalizations.of(context).localeName,
                              ).format(date!)
                            : AppLocalizations.of(context).noDueDate,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (nullable && date != null)
                      Semantics(
                        button: true,
                        label: AppLocalizations.of(context).clear,
                        child: GestureDetector(
                          onTap: () => onChanged(null),
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.close, size: 16),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: fieldErrorText(context, errorText)!,
          ),
      ],
    );
  }
}

class _SelectionItem {
  const _SelectionItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.selectedColor,
    required this.leading,
    this.linkedProjectId,
  });

  final String id;
  final String? linkedProjectId;
  final String title;
  final String subtitle;
  final Color selectedColor;
  final Widget leading;
}

class _AreasEditorDialog extends StatefulWidget {
  final List<String> initialAreas;

  const _AreasEditorDialog({required this.initialAreas});

  @override
  State<_AreasEditorDialog> createState() => _AreasEditorDialogState();
}

class _AreasEditorDialogState extends State<_AreasEditorDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialAreas.join(', '));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final seen = <String>{};
    final areas = <String>[];
    for (final part in _controller.text.split(RegExp(r'[,\n]'))) {
      final value = part.trim();
      if (value.isEmpty) continue;
      if (seen.add(value.toLowerCase())) areas.add(value);
    }
    Navigator.pop(context, areas);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: colors.card,
      title: Text(l10n.projectAreas),
      content: TextField(
        selectAllOnFocus: false,
        controller: _controller,
        decoration: InputDecoration(
          hintText: l10n.projectAreasHint,
          helperText: l10n.projectAreasHint,
        ),
        maxLines: null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
