// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import 'search_field.dart';
import '../models/goal.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../providers/goals_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/projects_provider.dart';
import '../providers/tasks_provider.dart';
import '../utils/project_rules.dart';

enum ContextualRelationEntity { task, project, goal }

class RelationshipPanelItem {
  final String id;
  final String title;
  final String? subtitle;
  final String? emoji;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const RelationshipPanelItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.emoji,
    required this.icon,
    required this.color,
    this.onTap,
  });
}

class RelationshipPanelSection {
  final String title;
  final IconData icon;
  final Color color;
  final List<RelationshipPanelItem> items;

  const RelationshipPanelSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
  });
}

/// A compact, reusable view for showing both direct relations and backlinks.
///
/// The panel itself is deliberately data-driven so it can be reused by detail
/// screens without coupling its visual language to a specific entity type.
class RelationshipPanel extends StatefulWidget {
  final String title;
  final String emptyLabel;
  final List<RelationshipPanelSection> sections;
  final bool showEmpty;
  final EdgeInsetsGeometry margin;

  const RelationshipPanel({
    super.key,
    required this.title,
    required this.emptyLabel,
    required this.sections,
    this.showEmpty = false,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  State<RelationshipPanel> createState() => _RelationshipPanelState();
}

class _RelationshipPanelState extends State<RelationshipPanel> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _expanded = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
  }

  List<RelationshipPanelSection> _filteredSections() {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return widget.sections;
    return [
      for (final section in widget.sections)
        RelationshipPanelSection(
          title: section.title,
          icon: section.icon,
          color: section.color,
          items: section.items.where((item) {
            final haystack = '${item.title} ${item.subtitle ?? ''}'
                .toLowerCase();
            return haystack.contains(query);
          }).toList(),
        ),
    ].where((section) => section.items.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sections.isEmpty && !widget.showEmpty) {
      return const SizedBox.shrink();
    }
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final totalItems = widget.sections.fold<int>(
      0,
      (sum, section) => sum + section.items.length,
    );
    final filtered = _filteredSections();
    final canSearch = totalItems >= 3;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.85)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: widget.title,
            child: InkWell(
              onTap: _toggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.hub_outlined,
                        size: 17,
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (totalItems > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$totalItems',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.accentText,
                          ),
                        ),
                      ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 21,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_expanded
                ? const SizedBox(width: double.infinity, height: 0)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (canSearch) ...[
                          AppSearchField(
                            controller: _searchController,
                            hintText: l10n.detailSearchRelations,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            onCleared: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (widget.sections.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              widget.emptyLabel,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.textTertiary,
                              ),
                            ),
                          )
                        else if (filtered.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              l10n.noResults,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.textTertiary,
                              ),
                            ),
                          )
                        else
                          ...filtered.asMap().entries.expand((entry) {
                            final section = entry.value;
                            return [
                              if (entry.key > 0)
                                Divider(height: 16, color: colors.border),
                              _RelationshipSectionView(section: section),
                            ];
                          }),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RelationshipSectionView extends StatelessWidget {
  final RelationshipPanelSection section;

  const _RelationshipSectionView({required this.section});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(section.icon, size: 15, color: section.color),
            const SizedBox(width: 6),
            Text(
              '${section.title} (${section.items.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ...section.items.map((item) => _RelationshipItemTile(item: item)),
      ],
    );
  }
}

class _RelationshipItemTile extends StatelessWidget {
  final RelationshipPanelItem item;

  const _RelationshipItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      minVerticalPadding: 8,
      leading: _buildLeading(colors),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      subtitle: item.subtitle == null || item.subtitle!.trim().isEmpty
          ? null
          : Text(
              item.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: colors.textTertiary),
            ),
      trailing: item.onTap == null
          ? null
          : Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textTertiary,
            ),
      onTap: item.onTap,
    );

    return Semantics(
      button: item.onTap != null,
      label: item.title,
      // The panel background is a DecoratedBox; ListTile ink must land on a
      // Material inside it or Flutter asserts that splashes are hidden.
      child: Material(type: MaterialType.transparency, child: tile),
    );
  }

  Widget _buildLeading(BrainColors colors) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
      ),
      alignment: Alignment.center,
      child: item.emoji != null
          ? Text(item.emoji!, style: const TextStyle(fontSize: 20))
          : Icon(item.icon, size: 20, color: item.color),
    );
  }
}

/// Builds the relation data for task, project and goal details from the same
/// provider graph. In addition to explicit IDs it checks the reverse side of
/// each relationship, so imported or older data still surfaces backlinks.
class ContextualRelationsPanel extends StatelessWidget {
  final ContextualRelationEntity entityType;
  final String entityId;
  final bool showEmpty;
  final EdgeInsetsGeometry margin;

  const ContextualRelationsPanel({
    super.key,
    required this.entityType,
    required this.entityId,
    this.showEmpty = false,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TasksProvider>();
    final projects = context.watch<ProjectsProvider>();
    final notes = context.watch<NotesProvider>();
    final goals = context.watch<GoalsProvider>();

    final sections = switch (entityType) {
      ContextualRelationEntity.task => _taskSections(
        context,
        tasks,
        projects,
        notes,
        goals,
      ),
      ContextualRelationEntity.project => _projectSections(
        context,
        tasks,
        projects,
        notes,
        goals,
      ),
      ContextualRelationEntity.goal => _goalSections(
        context,
        tasks,
        projects,
        notes,
        goals,
      ),
    };

    final l10n = AppLocalizations.of(context);
    return RelationshipPanel(
      title: l10n.linkedItems,
      emptyLabel: l10n.noLinkedItems,
      sections: sections,
      showEmpty: showEmpty,
      margin: margin,
    );
  }

  List<RelationshipPanelSection> _taskSections(
    BuildContext context,
    TasksProvider tasks,
    ProjectsProvider projects,
    NotesProvider notes,
    GoalsProvider goals,
  ) {
    final task = tasks.getTaskById(entityId);
    if (task == null) return const [];
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    final linkedProjects = _uniqueById(
      projects.projects.where(
        (project) =>
            project.id == task.projectId || project.taskIds.contains(task.id),
      ),
    );
    final linkedNotes = _uniqueById(
      notes.notes.where(
        (note) =>
            task.linkedNoteIds.contains(note.id) ||
            note.linkedTaskIds.contains(task.id),
      ),
    );
    final linkedGoals = _uniqueById(
      goals.goals.where((goal) => task.linkedGoalIds.contains(goal.id)),
    );

    return [
      if (linkedProjects.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedProjects,
          icon: Icons.folder_outlined,
          color: colors.blue,
          items: linkedProjects
              .map((project) => _projectItem(context, project))
              .toList(),
        ),
      if (linkedNotes.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedNotes,
          icon: Icons.note_outlined,
          color: colors.accent,
          items: linkedNotes.map((note) => _noteItem(context, note)).toList(),
        ),
      if (linkedGoals.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedGoals,
          icon: Icons.track_changes_outlined,
          color: colors.purple,
          items: linkedGoals.map((goal) => _goalItem(context, goal)).toList(),
        ),
    ];
  }

  List<RelationshipPanelSection> _projectSections(
    BuildContext context,
    TasksProvider tasks,
    ProjectsProvider projects,
    NotesProvider notes,
    GoalsProvider goals,
  ) {
    final project = projects.getProjectById(entityId);
    if (project == null) return const [];
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    final linkedTasks = linkedTasksForProject(project, tasks.tasks);
    final linkedNotes = linkedNotesForProject(project, notes.notes);
    final linkedGoals = linkedGoalsForProject(project, goals.goals);

    return [
      if (linkedTasks.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedTasks,
          icon: Icons.task_alt,
          color: colors.blue,
          items: linkedTasks.map((task) => _taskItem(context, task)).toList(),
        ),
      if (linkedNotes.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedNotes,
          icon: Icons.note_outlined,
          color: colors.accent,
          items: linkedNotes.map((note) => _noteItem(context, note)).toList(),
        ),
      if (linkedGoals.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedGoals,
          icon: Icons.track_changes_outlined,
          color: colors.purple,
          items: linkedGoals.map((goal) => _goalItem(context, goal)).toList(),
        ),
    ];
  }

  List<RelationshipPanelSection> _goalSections(
    BuildContext context,
    TasksProvider tasks,
    ProjectsProvider projects,
    NotesProvider notes,
    GoalsProvider goals,
  ) {
    final goal = goals.getGoalById(entityId);
    if (goal == null) return const [];
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    final linkedProjects = _uniqueById(
      projects.projects.where(
        (project) =>
            goal.projectIds.contains(project.id) ||
            project.goalIds.contains(goal.id),
      ),
    );
    final projectIds = linkedProjects.map((project) => project.id).toSet();
    final linkedTasks = _uniqueById(
      tasks.tasks.where(
        (task) =>
            task.linkedGoalIds.contains(goal.id) ||
            (task.projectId != null && projectIds.contains(task.projectId)),
      ),
    );
    final linkedNotes = _uniqueById(
      notes.notes.where(
        (note) =>
            note.linkedGoalIds.contains(goal.id) ||
            (note.projectId != null && projectIds.contains(note.projectId)),
      ),
    );

    return [
      if (linkedProjects.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedProjects,
          icon: Icons.folder_outlined,
          color: colors.blue,
          items: linkedProjects
              .map((project) => _projectItem(context, project))
              .toList(),
        ),
      if (linkedTasks.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedTasks,
          icon: Icons.task_alt,
          color: colors.accent,
          items: linkedTasks.map((task) => _taskItem(context, task)).toList(),
        ),
      if (linkedNotes.isNotEmpty)
        RelationshipPanelSection(
          title: l10n.linkedNotes,
          icon: Icons.note_outlined,
          color: colors.orange,
          items: linkedNotes.map((note) => _noteItem(context, note)).toList(),
        ),
    ];
  }

  RelationshipPanelItem _taskItem(BuildContext context, Task task) {
    final colors = BrainColors.of(context);
    return RelationshipPanelItem(
      id: task.id,
      title: task.title,
      subtitle: _firstLine(task.description),
      icon: Icons.task_alt,
      color: colors.blue,
      onTap: () => Navigator.pushNamed(context, '/task', arguments: task.id),
    );
  }

  RelationshipPanelItem _projectItem(BuildContext context, Project project) {
    return RelationshipPanelItem(
      id: project.id,
      title: project.title,
      subtitle: _firstLine(project.description),
      emoji: project.emoji,
      icon: Icons.folder_outlined,
      color: Color(project.colorValue),
      onTap: () =>
          Navigator.pushNamed(context, '/project', arguments: project.id),
    );
  }

  RelationshipPanelItem _goalItem(BuildContext context, Goal goal) {
    return RelationshipPanelItem(
      id: goal.id,
      title: goal.title,
      subtitle: goal.metricLabel,
      icon: Icons.track_changes_outlined,
      color: Color(goal.colorValue),
      onTap: () => Navigator.pushNamed(context, '/goal', arguments: goal.id),
    );
  }

  RelationshipPanelItem _noteItem(BuildContext context, Note note) {
    return RelationshipPanelItem(
      id: note.id,
      title: note.title,
      subtitle: note.notebook,
      emoji: note.emoji,
      icon: Icons.note_outlined,
      color: Color(note.colorValue),
      onTap: () =>
          Navigator.pushNamed(context, '/note-detail', arguments: note.id),
    );
  }

  List<T> _uniqueById<T extends Object>(Iterable<T> items) {
    final unique = <String, T>{};
    for (final item in items) {
      final id = switch (item) {
        Task value => value.id,
        Project value => value.id,
        Note value => value.id,
        Goal value => value.id,
        _ => '',
      };
      if (id.isNotEmpty) unique[id] = item;
    }
    return unique.values.toList();
  }

  String? _firstLine(String value) {
    final firstLine = value.trim().split('\n').first.trim();
    return firstLine.isEmpty ? null : firstLine;
  }
}
