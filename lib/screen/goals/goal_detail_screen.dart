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
import '../../models/project.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../screen/tasks/tasks_create_sheet.dart';
import '../../utils/format_prefs.dart';
import '../../utils/goal_schedule.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/localization.dart';
import '../../utils/status_helpers.dart';
import '../../providers/goals_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../widgets/expandable_detail_section.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/keyboard_aware_padding.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/note_editor/modals/tag_manager_picker_modal.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/contextual_relations_panel.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/relation_field.dart';
import '../../widgets/save_status_badge.dart';
import '../../widgets/search_field.dart';

class _GoalFormSnapshot {
  final String title;
  final String desc;
  final String metric;
  final String target;
  final String current;
  final GoalHorizon horizon;
  final int colorValue;
  final List<String> projectIds;
  final List<String> tagIds;

  const _GoalFormSnapshot({
    required this.title,
    required this.desc,
    required this.metric,
    required this.target,
    required this.current,
    required this.horizon,
    required this.colorValue,
    required this.projectIds,
    required this.tagIds,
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
    if (other is! _GoalFormSnapshot) return false;
    return other.title == title &&
        other.desc == desc &&
        other.metric == metric &&
        other.target == target &&
        other.current == current &&
        other.horizon == horizon &&
        other.colorValue == colorValue &&
        _listEq(other.projectIds, projectIds) &&
        _listEq(other.tagIds, tagIds);
  }

  @override
  int get hashCode => Object.hash(
    title,
    desc,
    metric,
    target,
    current,
    horizon,
    colorValue,
    Object.hashAll(projectIds),
    Object.hashAll(tagIds),
  );
}

class GoalDetailScreen extends StatefulWidget {
  final String? goalId;

  const GoalDetailScreen({super.key, this.goalId});

  @override
  State<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends State<GoalDetailScreen>
    with SingleTickerProviderStateMixin {
  bool _isEditing = false;
  late TabController _tabController;

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _metricController;
  late TextEditingController _targetController;
  late TextEditingController _currentController;
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();

  GoalHorizon _horizon = GoalHorizon.quarterly;
  int _colorValue = 0xFF9D4EDD;
  List<String> _projectIds = [];
  List<String> _tagIds = [];

  _GoalFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  _GoalFormSnapshot get _currentSnapshot => _GoalFormSnapshot(
    title: _titleController.text,
    desc: _descriptionController.text,
    metric: _metricController.text,
    target: _targetController.text,
    current: _currentController.text,
    horizon: _horizon,
    colorValue: _colorValue,
    projectIds: List.of(_projectIds),
    tagIds: List.of(_tagIds),
  );

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  bool get _isNew => widget.goalId == null;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _metricController = TextEditingController(
      text: currentLocalizations().progress,
    );
    _targetController = TextEditingController(text: '100');
    _currentController = TextEditingController(text: '0');
    for (final c in [
      _titleController,
      _descriptionController,
      _metricController,
      _targetController,
      _currentController,
    ]) {
      c.addListener(_onFieldChanged);
    }

    if (!_isNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadGoal();
      });
    } else {
      _isEditing = true;
      _initialSnapshot = _currentSnapshot;
    }
  }

  void _loadGoal() {
    final goal = context.read<GoalsProvider>().getGoalById(widget.goalId!);
    if (goal == null) return;
    setState(() {
      _titleController.text = goal.title;
      _descriptionController.text = goal.description;
      _metricController.text = goal.metricLabel;
      _targetController.text = FormatPrefs.formatNumber(goal.targetValue);
      _currentController.text = FormatPrefs.formatNumber(goal.currentValue);
      _horizon = goal.horizon;
      _colorValue = goal.colorValue;
      _projectIds = List.from(goal.projectIds);
      _tagIds = List.from(goal.tags);
      _initialSnapshot = _currentSnapshot;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _metricController.dispose();
    _targetController.dispose();
    _currentController.dispose();
    super.dispose();
  }

  double get _progress {
    final target = _readDouble(_targetController.text, 100);
    final current = _readDouble(_currentController.text, 0);
    if (target <= 0) return 0;
    return (current / target).clamp(0, 1);
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty) {
      setState(() => _titleError = AppLocalizations.of(context).goalNeedsName);
      revealValidationError(_titleFieldKey);
      return;
    }

    final goalsProvider = context.read<GoalsProvider>();
    final projectsProvider = context.read<ProjectsProvider>();
    final target = _readDouble(_targetController.text, 100);
    final current = _readDouble(_currentController.text, 0);
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final metric = _metricController.text.trim().isEmpty
        ? currentLocalizations().progress
        : _metricController.text.trim();

    late final String savedGoalId;
    if (_isNew) {
      final result = await goalsProvider.addGoal(
        title: title,
        description: description,
        horizon: _horizon,
        projectIds: _projectIds,
        metricLabel: metric,
        targetValue: target,
        currentValue: current,
        colorValue: _colorValue,
        tags: _tagIds,
      );
      if (result.isFailure) return;
      final goal = result.unwrap();
      savedGoalId = goal.id;
    } else {
      final goal = goalsProvider.getGoalById(widget.goalId!);
      if (goal == null) return;
      savedGoalId = goal.id;
      final updated = await goalsProvider.updateGoal(
        goal.copyWith(
          title: title,
          description: description,
          horizon: _horizon,
          projectIds: _projectIds,
          metricLabel: metric,
          targetValue: target,
          currentValue: current,
          colorValue: _colorValue,
          tags: _tagIds,
        ),
      );
      if (!updated) return;
    }

    for (final project in projectsProvider.projects) {
      final shouldBeLinked = _projectIds.contains(project.id);
      final isCurrentlyLinked = project.goalIds.contains(savedGoalId);
      if (shouldBeLinked && !isCurrentlyLinked) {
        final updatedGoalIds = List<String>.from(project.goalIds)
          ..add(savedGoalId);
        await projectsProvider.updateProject(
          project.copyWith(goalIds: updatedGoalIds),
        );
      } else if (!shouldBeLinked && isCurrentlyLinked) {
        final updatedGoalIds = List<String>.from(project.goalIds)
          ..remove(savedGoalId);
        await projectsProvider.updateProject(
          project.copyWith(goalIds: updatedGoalIds),
        );
      }
    }

    if (mounted) {
      _initialSnapshot = _currentSnapshot;
      Navigator.pop(context);
    }
  }

  Future<void> _showTagPicker() async {
    final selected = await showTagManagerPickerModal(
      context,
      _tagIds.toSet(),
      type: TagType.goal,
    );
    if (!mounted) return;
    setState(() => _tagIds = selected.toList());
  }

  Future<void> _delete() async {
    final goals = context.read<GoalsProvider>();
    final confirm = await showDeleteConfirmation(context);
    if (confirm == true) {
      final gid = widget.goalId!;
      final deleted = await goals.deleteGoal(gid);
      if (deleted && mounted) {
        final l10n = AppLocalizations.of(context);
        final provider = goals;
        Navigator.pop(context);
        showSuccessNotification(
          l10n.goalDeleted,
          actionLabel: l10n.undo,
          onAction: () => provider.restoreGoal(gid),
        );
      }
    }
  }

  Future<void> _duplicateGoal(Goal goal) async {
    final result = await context.read<GoalsProvider>().duplicateGoal(goal.id);
    if (!mounted) return;
    if (result.isSuccess) {
      HapticHelper.light();
      final l10n = AppLocalizations.of(context);
      showSuccessNotification(l10n.goalDuplicated);
      await Navigator.pushReplacementNamed(
        context,
        '/goal',
        arguments: result.unwrap().id,
      );
    } else {
      showErrorDialog(AppLocalizations.of(context).errorOccurred);
    }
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
    final color = Color(_colorValue);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: _isEditing ? _buildFormView(color) : _buildDetailView(color),
        ),
        bottomNavigationBar: _isEditing ? null : _buildViewBottomBar(),
      ),
    );
  }

  Widget _buildDetailView(Color color) {
    final colors = BrainColors.of(context);
    return Consumer2<GoalsProvider, ProjectsProvider>(
      builder: (context, goalsProvider, projectsProvider, _) {
        if (!goalsProvider.isLoaded) {
          if (goalsProvider.loadFailed) {
            return Center(
              child: LoadErrorView(
                compact: true,
                onRetry: () => goalsProvider.loadGoals(),
              ),
            );
          }
          return const Center(child: CircularProgressIndicator());
        }
        final goal = goalsProvider.getGoalById(widget.goalId!);
        if (goal == null) {
          // The goal can disappear while its detail screen is open (deleted
          // from the list, restored from the trash...). Say what happened and
          // offer the way back instead of a bare "no data".
          final l10n = AppLocalizations.of(context);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.flag_outlined,
                    size: 48,
                    color: colors.textTertiary.withValues(alpha: 0.3),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.entityGoneTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.entityGoneBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: colors.textTertiary),
                  ),
                  const SizedBox(height: 20),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(l10n.goBack),
                  ),
                ],
              ),
            ),
          );
        }

        final linkedProjects = projectsProvider.getProjectsByGoal(goal.id);

        return CustomScrollView(
          slivers: [
            _HeaderSliver(
              goal: goal,
              color: color,
              onEdit: () => setState(() => _isEditing = true),
              onDelete: _delete,
              onToggleFavorite: () => context
                  .read<GoalsProvider>()
                  .toggleFavorite(goal.id),
              onDuplicate: () => _duplicateGoal(goal),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProgressCard(goal, color),
                    const SizedBox(height: 16),
                    _buildQuickActions(goal, color),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.border.withValues(alpha: 0.8),
                        ),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        labelColor: colors.readableText(color),
                        unselectedLabelColor: colors.textSecondary,
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        indicator: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        labelStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        tabs: [
                          Tab(text: AppLocalizations.of(context).details),
                          Tab(text: AppLocalizations.of(context).projects),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverFillRemaining(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _InfoTab(goal: goal, color: color),
                  _ProjectsTab(projects: linkedProjects, color: color),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressCard(Goal goal, Color color) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final schedule = GoalSchedule.current(goal.horizon);
    final behind = schedule.isBehind(goal.progress);
    final paceColor = behind ? colors.red : colors.green;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.26)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(color.withValues(alpha: 0.15), colors.card),
            colors.card,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.metricLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${_compact(goal.currentValue)} / ${_compact(goal.targetValue)}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                        letterSpacing: -1,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 86,
                      height: 86,
                      child: CircularProgressIndicator(
                        value: goal.progress,
                        strokeWidth: 7,
                        backgroundColor: colors.border,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    Text(
                      '${(goal.progress * 100).round()}%',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: colors.readableText(color),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: goal.progress,
              minHeight: 7,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.event_available_outlined,
                size: 14,
                color: colors.textTertiary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.goalPeriodEndsOn(
                    DateFormat('d MMM y', l10n.localeName).format(schedule.end),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textTertiary,
                  ),
                ),
              ),
              if (goal.progress < 1)
                Container(
                  padding: const EdgeInsets.fromLTRB(7, 3, 8, 3),
                  decoration: BoxDecoration(
                    color: paceColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        behind
                            ? Icons.trending_down_rounded
                            : Icons.trending_up_rounded,
                        size: 12,
                        color: paceColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        behind ? l10n.goalBehindSchedule : l10n.goalOnTrack,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colors.readableText(paceColor),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(Goal goal, Color color) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ActionChip(
              icon: Icons.tune_rounded,
              label: l10n.goalUpdateProgress,
              color: color,
              emphasized: true,
              onTap: () => _showProgressSheet(goal),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ActionChip(
              icon: Icons.add_task_rounded,
              label: l10n.createTask,
              color: colors.green,
              onTap: () {
                unawaited(
                  showTaskCreateSheet(
                    context,
                    TaskStatus.pending,
                    context.read<TasksProvider>(),
                    linkedGoalIds: [goal.id],
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ActionChip(
              icon: Icons.edit_outlined,
              label: l10n.editGoal,
              color: colors.blue,
              onTap: () => setState(() => _isEditing = true),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showProgressSheet(Goal goal) async {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final goalColor = Color(goal.colorValue);
    final target = goal.targetValue;
    final maxValue = target > 0 ? target : 1.0;
    var value = goal.currentValue.clamp(0.0, maxValue).toDouble();
    String? error;
    final controller = TextEditingController(
      text: FormatPrefs.formatNumber(value),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DisposeOnUnmount(
          onDispose: controller.dispose,
          child: KeyboardAwarePadding(
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                final percent = target > 0 ? (value / target * 100).round() : 0;
                void applyValue(double next) {
                  value = next.clamp(0.0, maxValue).toDouble();
                  final text = FormatPrefs.formatNumber(value);
                  if (controller.text != text) {
                    controller.value = TextEditingValue(
                      text: text,
                      selection: TextSelection.collapsed(offset: text.length),
                    );
                  }
                  error = null;
                  setSheetState(() {});
                }

                return SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.goalUpdateProgress,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.close,
                              icon: Icon(
                                Icons.close,
                                color: colors.textSecondary,
                              ),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                        Text(
                          goal.metricLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colors.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Flexible(
                              child: Text(
                                FormatPrefs.formatNumber(value),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 32,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '/ ${FormatPrefs.formatNumber(target)}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: goalColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$percent%',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: colors.readableText(goalColor),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: goalColor,
                            thumbColor: goalColor,
                            overlayColor: goalColor.withValues(alpha: 0.16),
                            inactiveTrackColor: colors.border,
                          ),
                          child: Slider(
                            value: value,
                            max: maxValue,
                            divisions: target > 0 ? 20 : null,
                            onChanged: target > 0 ? applyValue : null,
                          ),
                        ),
                        TextField(
                          selectAllOnFocus: false,
                          controller: controller,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.goalCurrent,
                            prefixIcon: const Icon(Icons.trending_up_rounded),
                            suffixText: target > 0
                                ? '/ ${FormatPrefs.formatNumber(target)}'
                                : null,
                            error: fieldErrorText(context, error),
                          ),
                          onChanged: (raw) {
                            final parsed = double.tryParse(
                              raw.trim().replaceAll(',', '.'),
                            );
                            if (parsed == null || !parsed.isFinite) return;
                            value = parsed.clamp(0.0, maxValue).toDouble();
                            error = null;
                            setSheetState(() {});
                          },
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(l10n.cancel),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton(
                                onPressed: () async {
                                  final parsed = double.tryParse(
                                    controller.text.trim().replaceAll(',', '.'),
                                  );
                                  if (parsed == null ||
                                      !parsed.isFinite ||
                                      parsed < 0) {
                                    setSheetState(
                                      () => error = l10n.invalidNumber,
                                    );
                                    return;
                                  }
                                  final saved = target > 0
                                      ? parsed.clamp(0.0, target).toDouble()
                                      : parsed;
                                  final goals = context.read<GoalsProvider>();
                                  final current = goals.getGoalById(goal.id);
                                  if (current == null) return;
                                  final updated = await goals.updateGoal(
                                    current.copyWith(currentValue: saved),
                                  );
                                  if (!updated || !ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  showSuccessNotification(
                                    l10n.goalProgressUpdated,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: goalColor,
                                  foregroundColor: BrainColors.readableOn(
                                    goalColor,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                                child: Text(l10n.save),
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildViewBottomBar() {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      decoration: BoxDecoration(
        color: colors.scaffoldBackground,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () {
              final goal = context.read<GoalsProvider>().getGoalById(
                widget.goalId!,
              );
              if (goal != null) unawaited(_showProgressSheet(goal));
            },
            icon: const Icon(Icons.trending_up_rounded, size: 18),
            label: Text(
              AppLocalizations.of(context).goalUpdateProgress,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: Color(_colorValue),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormView(Color color) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew
              ? AppLocalizations.of(context).createGoal
              : AppLocalizations.of(context).editGoal,
        ),
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(Icons.close),
          onPressed: () async {
            final navigator = Navigator.of(context);
            if (!await _onWillPop()) return;
            if (!mounted) return;
            if (_isNew) {
              _initialSnapshot = _currentSnapshot;
              navigator.pop();
            } else {
              _loadGoal();
              setState(() => _isEditing = false);
            }
          },
        ),
        actions: [
          SaveStatusBadge(
            isSaving: false,
            hasChanges: _hasUnsavedChanges,
            savedLabel: l10n.diarySaved,
            unsavedLabel: l10n.diaryUnsaved,
            savingLabel: l10n.saving,
          ),
          TextButton(
            onPressed: _save,
            child: Text(
              AppLocalizations.of(context).save,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: AppLocalizations.of(context).goalChooseColor,
                    child: GestureDetector(
                      onTap: () => _showColorPicker(),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.track_changes_rounded, color: color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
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
                            hintText: AppLocalizations.of(context).goalNameHint,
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
                        autofocus: _isNew,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                selectAllOnFocus: false,
                controller: _descriptionController,
                style: TextStyle(fontSize: 14, color: colors.textSecondary),
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).description,
                  border: InputBorder.none,
                  filled: false,
                ),
                maxLines: null,
              ),
              const SizedBox(height: 20),
              _buildSectionLabel(AppLocalizations.of(context).horizon),
              const SizedBox(height: 10),
              SegmentedButton<GoalHorizon>(
                segments: [
                  ButtonSegment(
                    value: GoalHorizon.monthly,
                    icon: const Icon(Icons.calendar_view_month),
                    label: Text(AppLocalizations.of(context).goalMonthly),
                  ),
                  ButtonSegment(
                    value: GoalHorizon.quarterly,
                    icon: const Icon(Icons.view_week_outlined),
                    label: Text(AppLocalizations.of(context).goalQuarterly),
                  ),
                  ButtonSegment(
                    value: GoalHorizon.yearly,
                    icon: const Icon(Icons.event_available_outlined),
                    label: Text(AppLocalizations.of(context).goalYearly),
                  ),
                ],
                selected: {_horizon},
                onSelectionChanged: (value) =>
                    setState(() => _horizon = value.first),
              ),
              const SizedBox(height: 20),
              _buildSectionLabel(AppLocalizations.of(context).color),
              const SizedBox(height: 10),
              ColorChoicePicker(
                values: BrainTheme.projectColors,
                selectedValue: _colorValue,
                size: 32,
                title: AppLocalizations.of(context).goalChooseColor,
                onChanged: (value) => setState(() => _colorValue = value),
              ),
              const SizedBox(height: 24),
              Consumer<TagsProvider>(
                builder: (context, tagsProvider, _) {
                  final selectedTags = _tagIds
                      .map((id) => tagsProvider.getById(id))
                      .whereType<Tag>()
                      .toList();
                  final hasTags = selectedTags.isNotEmpty;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasTags)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: selectedTags
                                .map(
                                  (tag) => RelationTagChip(
                                    label: tag.name,
                                    color: tag.color,
                                    onRemove: () =>
                                        setState(() => _tagIds.remove(tag.id)),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      RelationField(
                        key: const ValueKey('goal-tags-combo'),
                        icon: Icons.label_outline,
                        label: AppLocalizations.of(context).tags,
                        value: AppLocalizations.of(context).addTagHint,
                        isSet: hasTags,
                        accent: hasTags
                            ? selectedTags.first.color
                            : colors.blue,
                        onTap: _showTagPicker,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).goalProgressMetric,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.next,
                        controller: _metricController,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.of(context).metric,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              selectAllOnFocus: false,
                              textInputAction: TextInputAction.next,
                              controller: _currentController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(
                                  context,
                                ).goalCurrent,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              selectAllOnFocus: false,
                              textInputAction: TextInputAction.done,
                              controller: _targetController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(
                                  context,
                                ).goalTarget,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 8,
                          backgroundColor: colors.border,
                          valueColor: AlwaysStoppedAnimation(color),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${(_progress * 100).round()}%',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.readableText(color),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Consumer<ProjectsProvider>(
                builder: (context, projectsProvider, _) {
                  final allProjects = projectsProvider.projects;
                  final selectedProjects = allProjects
                      .where((p) => _projectIds.contains(p.id))
                      .toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (selectedProjects.isNotEmpty)
                        ...selectedProjects.map((project) {
                          final projectColor = Color(project.colorValue);
                          return RelationSelectedTile(
                            leading: Text(
                              project.emoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                            title: project.title,
                            subtitle: project.status.label(context),
                            accent: projectColor,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/project',
                              arguments: project.id,
                            ),
                            onRemove: () =>
                                setState(() => _projectIds.remove(project.id)),
                            removeTooltip: AppLocalizations.of(context).unlink,
                          );
                        }),
                      RelationField(
                        icon: Icons.folder_outlined,
                        label: AppLocalizations.of(context).goalLinkedProjects,
                        value: selectedProjects.isEmpty
                            ? AppLocalizations.of(context).selectProjects
                            : selectedProjects
                                  .map((project) => project.title)
                                  .join(', '),
                        isSet: selectedProjects.isNotEmpty,
                        accent: selectedProjects.isNotEmpty
                            ? Color(selectedProjects.first.colorValue)
                            : colors.blue,
                        onTap: () => _showProjectPicker(
                          allProjects,
                          selectedProjects.map((p) => p.id).toList(),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    final colors = BrainColors.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.textTertiary,
        letterSpacing: 0.3,
      ),
    );
  }

  void _showColorPicker() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.textTertiary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                l10n.goalChooseColor,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              ColorChoicePicker(
                values: BrainTheme.projectColors,
                selectedValue: _colorValue,
                size: 44,
                title: l10n.goalChooseColor,
                onChanged: (value) {
                  setState(() => _colorValue = value);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showProjectPicker(List<Project> allProjects, List<String> currentIds) {
    final colors = BrainColors.of(context);
    FocusScope.of(context).unfocus();
    final searchController = TextEditingController();
    var searchQuery = '';
    final selectedIds = currentIds.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DisposeOnUnmount(
          onDispose: searchController.dispose,
          child: KeyboardAwarePadding(
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final filtered = searchQuery.isEmpty
                  ? allProjects
                  : allProjects.where((p) {
                      final q = searchQuery.toLowerCase();
                      return p.title.toLowerCase().contains(q);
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
                        autofocus: true,
                        onChanged: (v) => setModalState(() => searchQuery = v),
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(
                            context,
                          ).searchInProjects,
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
                            AppLocalizations.of(context).noResults,
                            style: TextStyle(color: colors.textTertiary),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final project = filtered[index];
                              final isSelected = selectedIds.contains(
                                project.id,
                              );
                              final pColor = Color(project.colorValue);
                              return ListTile(
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: pColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      project.emoji,
                                      style: const TextStyle(fontSize: 18),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  project.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                trailing: isSelected
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: pColor,
                                        size: 22,
                                      )
                                    : Icon(
                                        Icons.circle_outlined,
                                        color: colors.textTertiary,
                                        size: 22,
                                      ),
                                onTap: () {
                                  setModalState(() {
                                    if (isSelected) {
                                      selectedIds.remove(project.id);
                                    } else {
                                      selectedIds.add(project.id);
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
                                setState(() => _projectIds = selectedIds);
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

  double _readDouble(String value, double fallback) {
    return FormatPrefs.parseFiniteDouble(value) ?? fallback;
  }

  String _compact(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}

class _HeaderSliver extends StatelessWidget {
  final Goal goal;
  final Color color;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDuplicate;

  const _HeaderSliver({
    required this.goal,
    required this.color,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleFavorite,
    required this.onDuplicate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SliverAppBar(
      expandedHeight: 188,
      pinned: true,
      backgroundColor: colors.scaffoldBackground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        tooltip: l10n.goBack,
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        IconButton(
          tooltip: goal.isFavorite
              ? l10n.removeFromFavorites
              : l10n.addToFavorites,
          icon: Icon(
            goal.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
            color: goal.isFavorite
                ? colors.priorityMedium
                : colors.textSecondary,
          ),
          onPressed: onToggleFavorite,
        ),
        PopupMenuButton<String>(
          key: const ValueKey('goal-more-menu'),
          tooltip: l10n.moreOptions,
          color: colors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colors.border),
          ),
          onSelected: (value) {
            if (value == 'duplicate') onDuplicate();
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
          ],
          icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
        ),
        IconButton(
          icon: Icon(Icons.edit_outlined, color: colors.textSecondary),
          tooltip: l10n.editGoal,
          onPressed: onEdit,
        ),
        IconButton(
          icon: Icon(Icons.delete_outline, color: colors.red),
          tooltip: l10n.delete,
          onPressed: onDelete,
        ),
        const SizedBox(width: 2),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: 0.30),
                color.withValues(alpha: 0.10),
                colors.scaffoldBackground,
              ],
              stops: const [0.0, 0.55, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: color.withValues(alpha: 0.42),
                            width: 1.2,
                          ),
                        ),
                        child: Icon(
                          Icons.track_changes_rounded,
                          color: colors.readableText(color),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          goal.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                            letterSpacing: -0.4,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      DetailPill(
                        label: goal.horizon.label(context),
                        color: color,
                        icon: Icons.calendar_month_rounded,
                      ),
                      DetailPill(
                        label: '${(goal.progress * 100).round()}%',
                        color: color,
                        icon: Icons.trending_up_rounded,
                      ),
                      if (goal.isFavorite)
                        DetailPill(
                          label: l10n.favorite,
                          color: colors.priorityMedium,
                          icon: Icons.star_rounded,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoTab extends StatelessWidget {
  final Goal goal;
  final Color color;

  const _InfoTab({required this.goal, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final schedule = GoalSchedule.current(goal.horizon);
    final behind = schedule.isBehind(goal.progress);
    final paceColor = behind ? colors.red : colors.green;
    final remaining = (goal.targetValue - goal.currentValue)
        .clamp(0.0, double.infinity)
        .toDouble();
    final projected = schedule.expectedProgress >= 0.05
        ? (goal.progress / schedule.expectedProgress).clamp(0.0, 1.0)
        : null;
    return RefreshIndicator(
      onRefresh: () => Future.wait([
        context.read<GoalsProvider>().loadGoals(),
        context.read<ProjectsProvider>().loadProjects(),
        context.read<TasksProvider>().loadTasks(),
        context.read<NotesProvider>().loadNotes(),
      ]),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        children: [
          ContextualRelationsPanel(
            entityType: ContextualRelationEntity.goal,
            entityId: goal.id,
            margin: const EdgeInsets.only(bottom: 12),
          ),
          ExpandableDetailSection(
            key: const ValueKey('goal-section-description'),
            title: l10n.description,
            icon: Icons.description_outlined,
            accentColor: color,
            subtitle: goal.description.trim().isEmpty
                ? null
                : goal.description.trim(),
            children: [
              Text(
                goal.description.trim().isEmpty
                    ? '\u2014'
                    : goal.description.trim(),
                style: TextStyle(
                  fontSize: 14,
                  color: colors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
          ExpandableDetailSection(
            key: const ValueKey('goal-section-details'),
            title: l10n.details,
            icon: Icons.info_outline_rounded,
            accentColor: color,
            children: [
              _InfoRow(label: l10n.metric, value: goal.metricLabel),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.goalCurrent,
                value: FormatPrefs.formatNumber(goal.currentValue),
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.goalTarget,
                value: FormatPrefs.formatNumber(goal.targetValue),
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.goalsProgress,
                value: '${(goal.progress * 100).round()}%',
                valueColor: color,
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.goalCurrentPeriod,
                value:
                    '${DateFormat('d MMM', l10n.localeName).format(schedule.start)} – '
                    '${DateFormat('d MMM y', l10n.localeName).format(schedule.end)}',
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.goalExpectedProgress(
                  (schedule.expectedProgress * 100).round(),
                ),
                value: behind ? l10n.goalBehindSchedule : l10n.goalOnTrack,
                valueColor: paceColor,
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.itemCreated,
                value: _formatDate(context, goal.createdAt),
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.itemUpdated,
                value: _formatDate(context, goal.updatedAt),
              ),
            ],
          ),
          ExpandableDetailSection(
            key: const ValueKey('goal-section-pace'),
            title: l10n.detailPace,
            icon: Icons.speed_rounded,
            accentColor: colors.cyan,
            subtitle: behind ? l10n.goalBehindSchedule : l10n.goalOnTrack,
            children: [
              _InfoRow(
                label: l10n.detailRemaining,
                value: FormatPrefs.formatNumber(remaining),
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.detailDaysLeft,
                value: '${schedule.daysRemaining}',
              ),
              Divider(height: 1, color: colors.border),
              _InfoRow(
                label: l10n.detailProjectedProgress,
                value: projected == null
                    ? '\u2014'
                    : '${(projected * 100).round()}%',
                valueColor: projected == null
                    ? null
                    : (projected >= schedule.expectedProgress
                          ? colors.green
                          : colors.red),
              ),
            ],
          ),
          ExpandableDetailSection(
            key: const ValueKey('goal-section-tags'),
            title: l10n.tags,
            icon: Icons.sell_outlined,
            accentColor: colors.pink,
            initiallyExpanded: false,
            subtitle: goal.tags.isEmpty ? l10n.noTags : null,
            children: [
              Consumer<TagsProvider>(
                builder: (context, tp, _) {
                  final tags = goal.tags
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
                    children: [
                      for (final tag in tags)
                        DetailPill(
                          label: tag.name,
                          color: tag.color,
                          icon: Icons.sell_outlined,
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(BuildContext context, DateTime date) {
    return DateFormat(
      FormatPrefs.longDate(padded: false),
      currentLocalizations().localeName,
    ).format(date);
  }
}

enum _GoalProjectFilter { all, active, paused, completed, abandoned }

enum _GoalProjectSort { recent, title, priority }

class _ProjectsTab extends StatefulWidget {
  final List<Project> projects;
  final Color color;

  const _ProjectsTab({required this.projects, required this.color});

  @override
  State<_ProjectsTab> createState() => _ProjectsTabState();
}

class _ProjectsTabState extends State<_ProjectsTab> {
  final _searchController = TextEditingController();
  String _query = '';
  _GoalProjectFilter _filter = _GoalProjectFilter.all;
  _GoalProjectSort _sort = _GoalProjectSort.recent;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _statusLabel(AppLocalizations l10n, ProjectStatus status) {
    return switch (status) {
      ProjectStatus.active => l10n.active,
      ProjectStatus.paused => l10n.goalPaused,
      ProjectStatus.completed => l10n.statusCompleted,
      ProjectStatus.abandoned => l10n.goalAbandoned,
    };
  }

  String _filterLabel(AppLocalizations l10n, _GoalProjectFilter filter) {
    return switch (filter) {
      _GoalProjectFilter.all => l10n.all,
      _GoalProjectFilter.active => l10n.active,
      _GoalProjectFilter.paused => l10n.goalPaused,
      _GoalProjectFilter.completed => l10n.statusCompleted,
      _GoalProjectFilter.abandoned => l10n.goalAbandoned,
    };
  }

  String _sortLabel(AppLocalizations l10n, _GoalProjectSort sort) {
    return switch (sort) {
      _GoalProjectSort.recent => l10n.sortRecent,
      _GoalProjectSort.title => l10n.sortTitle,
      _GoalProjectSort.priority => l10n.sortPriority,
    };
  }

  List<Project> _visibleProjects() {
    final query = _query.trim().toLowerCase();
    final filtered = widget.projects.where((project) {
      final statusOk = switch (_filter) {
        _GoalProjectFilter.all => true,
        _GoalProjectFilter.active => project.status == ProjectStatus.active,
        _GoalProjectFilter.paused => project.status == ProjectStatus.paused,
        _GoalProjectFilter.completed =>
          project.status == ProjectStatus.completed,
        _GoalProjectFilter.abandoned =>
          project.status == ProjectStatus.abandoned,
      };
      if (!statusOk) return false;
      if (query.isEmpty) return true;
      return '${project.title} ${project.description} ${project.objective}'
          .toLowerCase()
          .contains(query);
    }).toList();
    filtered.sort((a, b) {
      switch (_sort) {
        case _GoalProjectSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case _GoalProjectSort.priority:
          return b.priority.index.compareTo(a.priority.index);
        case _GoalProjectSort.recent:
          return b.updatedAt.compareTo(a.updatedAt);
      }
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (widget.projects.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.folder_open,
              size: 48,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.goalNoLinkedProjects,
              style: TextStyle(fontSize: 15, color: colors.textSecondary),
            ),
          ],
        ),
      );
    }
    final visible = _visibleProjects();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: AppSearchField(
            controller: _searchController,
            hintText: l10n.searchInProjects,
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
                DetailComboChip<_GoalProjectFilter>(
                  icon: Icons.filter_alt_outlined,
                  label: l10n.status,
                  value: _filterLabel(l10n, _filter),
                  color: widget.color,
                  options: [
                    for (final filter in _GoalProjectFilter.values)
                      DetailComboOption(
                        value: filter,
                        label: _filterLabel(l10n, filter),
                      ),
                  ],
                  onSelected: (filter) => setState(() => _filter = filter),
                ),
                const SizedBox(width: 8),
                DetailComboChip<_GoalProjectSort>(
                  icon: Icons.sort_rounded,
                  label: l10n.sortBy,
                  value: _sortLabel(l10n, _sort),
                  color: colors.cyan,
                  options: [
                    for (final sort in _GoalProjectSort.values)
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
                    const SizedBox(height: 40),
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
              : PaginatedListView<Project>(
                  items: visible,
                  onRefresh: context.read<ProjectsProvider>().loadProjects,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemBuilder: (context, project) {
                    final pColor = Color(project.colorValue);
                    final statusColor = projectStatusColor(
                      project.status,
                      colors,
                    );
                    final priorityTint = projectPriorityColor(
                      project.priority,
                      colors,
                    );
                    final description = project.description.trim().isNotEmpty
                        ? project.description.trim()
                        : project.objective.trim();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      color: colors.card,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: colors.border.withValues(alpha: 0.85),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/project',
                          arguments: project.id,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: pColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    project.emoji,
                                    style: const TextStyle(fontSize: 21),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      project.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    if (description.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.3,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 7),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 5,
                                      children: [
                                        DetailPill(
                                          label: _statusLabel(
                                            l10n,
                                            project.status,
                                          ),
                                          color: statusColor,
                                          icon: project.status.icon,
                                        ),
                                        DetailPill(
                                          label: project.priority.label(context),
                                          color: priorityTint,
                                          icon: Icons.flag_outlined,
                                        ),
                                        if (project.deadline != null)
                                          DetailPill(
                                            label: FormatPrefs.formatDate(
                                              project.deadline!,
                                            ),
                                            color: colors.textSecondary,
                                            icon: Icons.event_outlined,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: colors.textTertiary,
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
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: colors.textTertiary),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor != null
                    ? colors.readableText(valueColor!)
                    : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool emphasized;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final foreground = colors.readableText(color);
    final radius = BorderRadius.circular(BrainRadius.scale(16));
    return Material(
      color: color.withValues(alpha: emphasized ? 0.2 : 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: color.withValues(alpha: emphasized ? 0.34 : 0.22),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.max,
            children: [
              Icon(icon, size: 20, color: foreground),
              const SizedBox(height: 6),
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
    );
  }
}
