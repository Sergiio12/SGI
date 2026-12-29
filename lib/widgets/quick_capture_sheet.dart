// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../config/design/typography.dart';
import '../l10n/app_localizations.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../providers/projects_provider.dart';
import '../providers/tags_provider.dart';
import '../providers/tasks_provider.dart';
import '../utils/calendar_day.dart';
import '../utils/format_prefs.dart';
import '../utils/haptic_helper.dart';
import '../utils/notification_service_v2.dart';
import '../utils/quick_capture_parser.dart';
import '../utils/app_pickers.dart';

/// What the user confirmed in the quick capture sheet.
class QuickCaptureResult {
  final String title;
  final DateTime? dueDate;
  final TaskPriority priority;
  final List<String> tags;
  final String? projectId;
  final bool hasExplicitTime;

  const QuickCaptureResult({
    required this.title,
    this.dueDate,
    this.priority = TaskPriority.medium,
    this.tags = const [],
    this.projectId,
    this.hasExplicitTime = false,
  });
}

/// One-line capture that understands dates, priorities, tags and projects.
///
/// The sheet is the "capture" half of the product rule: one field, no required
/// form, and the parsed meaning visible as chips the user can correct before
/// saving. Everything the parser recognises is shown, so the shorthand never
/// becomes a hidden syntax the user has to memorise.
class QuickCaptureSheet extends StatefulWidget {
  /// Prefills the field (used by the command palette and re-capture flows).
  final String initialText;

  /// Suggested date for the task, used when the text does not name one.
  /// Calendar entry points pass the selected day here.
  final DateTime? initialDueDate;

  /// When true, a date without an explicit time expires at 23:59 of that day.
  final bool endOfDayDefault;

  const QuickCaptureSheet({
    super.key,
    this.initialText = '',
    this.initialDueDate,
    this.endOfDayDefault = false,
  });

  /// Opens the sheet and returns the confirmed draft, or null when cancelled.
  static Future<QuickCaptureResult?> show(
    BuildContext context, {
    String initialText = '',
    DateTime? initialDueDate,
    bool endOfDayDefault = false,
  }) {
    return showModalBottomSheet<QuickCaptureResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: BrainColors.of(context).card,
      builder: (_) => QuickCaptureSheet(
        initialText: initialText,
        initialDueDate: initialDueDate,
        endOfDayDefault: endOfDayDefault,
      ),
    );
  }

  /// Resolves tags and persists a confirmed quick-capture draft. Shared by the
  /// global capture button and the calendar task creation entry point.
  static Future<bool> commit(
    BuildContext context,
    QuickCaptureResult result,
  ) async {
    final tagsProvider = context.read<TagsProvider>();
    await tagsProvider.loadTags();
    final tagIds = <String>[];
    for (final name in result.tags) {
      final tag = await tagsProvider.ensureTaskTag(name);
      if (tag != null) tagIds.add(tag.id);
    }
    if (!context.mounted) return false;
    final save = await context.read<TasksProvider>().addTask(
      title: result.title,
      dueDate: result.dueDate,
      priority: result.priority,
      tags: tagIds,
      projectId: result.projectId,
      // The parser writes 09:00 when the text names a day without a time; the
      // override is what keeps it an all-day task instead of a timed one.
      dateOnlyDueOverride: result.dueDate == null
          ? null
          : !result.hasExplicitTime,
    );
    if (!context.mounted) return false;
    final l10n = AppLocalizations.of(context);
    if (save.isSuccess) {
      showSuccessNotification(l10n.taskCreated);
      return true;
    }
    showErrorDialog(l10n.errorOccurred);
    return false;
  }

  @override
  State<QuickCaptureSheet> createState() => _QuickCaptureSheetState();
}

class _QuickCaptureSheetState extends State<QuickCaptureSheet> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  QuickCaptureParseView _parsed = const QuickCaptureParseView();
  bool _dateOverridden = false;
  DateTime? _dueDateOverride;
  bool _dateHasExplicitTime = false;
  bool _priorityOverridden = false;
  TaskPriority? _priorityOverride;
  bool _projectOverridden = false;
  String? _projectIdOverride;
  final List<String> _removedTags = <String>[];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _controller.addListener(_reparse);
    _reparse();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_reparse);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _reparse() {
    final text = _controller.text;
    QuickCaptureParseView parsed;
    if (text.trim().isEmpty) {
      parsed = const QuickCaptureParseView();
    } else {
      try {
        parsed = QuickCaptureParseView.fromDraft(
          QuickCaptureParser.parse(text, dateFormat: FormatPrefs.dateFormat),
        );
      } on EmptyQuickCaptureException {
        // Only metadata was typed so far ("mañana #casa"): keep the previous
        // interpretation and let the save button stay disabled.
        parsed = const QuickCaptureParseView();
      }
    }
    if (parsed != _parsed) {
      setState(() => _parsed = parsed);
    }
  }

  TaskPriority get _effectivePriority {
    if (_priorityOverridden) return _priorityOverride ?? TaskPriority.medium;
    return _parsed.priority ?? TaskPriority.medium;
  }

  DateTime? get _effectiveDueDate {
    if (_dateOverridden) return _dueDateOverride;
    final parsed = _parsed.dueDate;
    if (parsed != null && _parsed.hasExplicitTime) return parsed;
    final due = parsed ?? widget.initialDueDate;
    if (due == null || !widget.endOfDayDefault) return due;
    return DateTime(due.year, due.month, due.day, 23, 59);
  }

  bool get _effectiveHasTime {
    if (_dateOverridden) return _dateHasExplicitTime;
    if (_parsed.dueDate != null) {
      return _parsed.hasExplicitTime || widget.endOfDayDefault;
    }
    return widget.endOfDayDefault && widget.initialDueDate != null;
  }

  String? get _effectiveProjectId {
    if (_projectOverridden) return _projectIdOverride;
    // `@name` is resolved against the stored projects; an unknown name stays
    // in the input but does not silently attach the task to another project.
    return resolveProjectIdByName(
      context.read<ProjectsProvider>().projects,
      _parsed.projectName,
    );
  }

  List<String> get _effectiveTags => _parsed.tags
      .where((tag) => !_removedTags.contains(tag.toLowerCase()))
      .toList();

  bool get _canSave =>
      _controller.text.trim().isNotEmpty && _parsed.title.isNotEmpty;

  Future<void> _pickDate() async {
    HapticHelper.light();
    final now = DateTime.now();
    final initial = _effectiveDueDate ?? now;
    final date = await showAppDateTimePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return;
    setState(() {
      _dateOverridden = true;
      _dateHasExplicitTime = true;
      _dueDateOverride = date;
    });
  }

  void _cyclePriority() {
    HapticHelper.selection();
    const order = <TaskPriority>[
      TaskPriority.low,
      TaskPriority.medium,
      TaskPriority.high,
      TaskPriority.urgent,
    ];
    final current = _effectivePriority;
    final index = order.indexOf(current);
    final next = order[(index + 1) % order.length];
    setState(() {
      _priorityOverridden = true;
      _priorityOverride = next;
    });
  }

  Future<void> _pickProject() async {
    HapticHelper.light();
    final projects = context.read<ProjectsProvider>().projects;
    final selected = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      backgroundColor: BrainColors.of(context).card,
      builder: (sheetContext) {
        final colors = BrainColors.of(sheetContext);
        final l10n = AppLocalizations.of(sheetContext);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: BrainSpacing.lg),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  BrainSpacing.xl,
                  BrainSpacing.xs,
                  BrainSpacing.xl,
                  BrainSpacing.sm,
                ),
                child: Text(
                  l10n.project,
                  style: BrainTypography.sectionTitle.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ),
              ListTile(
                leading: Icon(Icons.clear_rounded, color: colors.textTertiary),
                title: Text(l10n.clear),
                onTap: () => Navigator.pop(sheetContext, ''),
              ),
              for (final project in projects)
                ListTile(
                  leading: Text(
                    project.emoji,
                    style: const TextStyle(fontSize: 20),
                  ),
                  title: Text(project.title),
                  selected: project.id == _effectiveProjectId,
                  onTap: () => Navigator.pop(sheetContext, project.id),
                ),
            ],
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      _projectOverridden = true;
      _projectIdOverride = selected.isEmpty ? null : selected;
    });
  }

  void _save() {
    if (!_canSave) return;
    HapticHelper.medium();
    Navigator.pop(
      context,
      QuickCaptureResult(
        title: _parsed.title,
        dueDate: _effectiveDueDate,
        priority: _effectivePriority,
        tags: _effectiveTags,
        projectId: _effectiveProjectId,
        hasExplicitTime: _effectiveHasTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          BrainSpacing.xl,
          BrainSpacing.xs,
          BrainSpacing.xl,
          BrainSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(BrainSpacing.sm),
                  decoration: BoxDecoration(
                    color: colors.accentContainer,
                    borderRadius: BorderRadius.circular(BrainRadius.sm),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    color: colors.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: BrainSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.quickCapture,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.quickCaptureSyntax,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                  tooltip: l10n.cancel,
                ),
              ],
            ),
            const SizedBox(height: BrainSpacing.md),
            TextField(
              selectAllOnFocus: false,
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: TextStyle(fontSize: 16, color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.quickCaptureHint,
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  color: colors.textTertiary,
                ),
              ),
            ),
            const SizedBox(height: BrainSpacing.md),
            Wrap(
              spacing: BrainSpacing.sm,
              runSpacing: BrainSpacing.sm,
              children: [
                _CaptureChip(
                  icon: Icons.event_outlined,
                  label: _dueDateLabel(context),
                  onTap: _pickDate,
                  active: _effectiveDueDate != null,
                  onClear: _effectiveDueDate == null
                      ? null
                      : () => setState(() {
                          _dateOverridden = true;
                          _dueDateOverride = null;
                          _dateHasExplicitTime = false;
                        }),
                ),
                _CaptureChip(
                  icon: Icons.flag_outlined,
                  label: _priorityLabel(context),
                  color: _priorityColor(colors),
                  onTap: _cyclePriority,
                  active:
                      _effectivePriority != TaskPriority.medium ||
                      _priorityOverridden,
                ),
                _CaptureChip(
                  icon: Icons.folder_outlined,
                  label: _projectLabel(context),
                  onTap: _pickProject,
                  active:
                      _effectiveProjectId != null ||
                      _parsed.projectName != null,
                  onClear:
                      _effectiveProjectId == null && _parsed.projectName == null
                      ? null
                      : () => setState(() {
                          _projectOverridden = true;
                          _projectIdOverride = null;
                        }),
                ),
                for (final tag in _parsed.tags)
                  if (!_removedTags.contains(tag.toLowerCase()))
                    _CaptureChip(
                      icon: Icons.tag_rounded,
                      label: '#$tag',
                      active: true,
                      onTap: null,
                      onClear: () => setState(() {
                        _removedTags.add(tag.toLowerCase());
                      }),
                    ),
              ],
            ),
            const SizedBox(height: BrainSpacing.lg),
            Text(
              _parsed.summary(l10n),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                color: colors.textTertiary,
              ),
            ),
            const SizedBox(height: BrainSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: BrainSpacing.sm),
                FilledButton.icon(
                  onPressed: _canSave ? _save : null,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _dueDateLabel(BuildContext context) {
    final due = _effectiveDueDate;
    if (due == null) return AppLocalizations.of(context).noDueDate;
    final l10n = AppLocalizations.of(context);
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final dueStart = DateTime(due.year, due.month, due.day);
    final difference = calendarDaysBetween(todayStart, dueStart);
    final String dayLabel;
    if (difference == 0) {
      dayLabel = l10n.today;
    } else if (difference == 1) {
      dayLabel = l10n.tomorrow;
    } else {
      dayLabel = DateFormat(
        FormatPrefs.longDate(padded: false),
        l10n.localeName,
      ).format(due);
    }
    if (!_effectiveHasTime) return dayLabel;
    return '$dayLabel · '
        '${DateFormat(FormatPrefs.timePattern, l10n.localeName).format(due)}';
  }

  String _priorityLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (_effectivePriority) {
      case TaskPriority.low:
        return l10n.priorityLow;
      case TaskPriority.medium:
        return l10n.priorityMedium;
      case TaskPriority.high:
        return l10n.priorityHigh;
      case TaskPriority.urgent:
        return l10n.priorityUrgent;
    }
  }

  Color _priorityColor(BrainColors colors) {
    switch (_effectivePriority) {
      case TaskPriority.low:
        return colors.priorityLow;
      case TaskPriority.medium:
        return colors.priorityMedium;
      case TaskPriority.high:
        return colors.priorityHigh;
      case TaskPriority.urgent:
        return colors.priorityHigh;
    }
  }

  String _projectLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = _effectiveProjectId;
    if (id != null) {
      final project = context.read<ProjectsProvider>().getProjectById(id);
      if (project != null) return project.title;
    }
    final parsedName = _parsed.projectName;
    if (!_projectOverridden && parsedName != null) return '@$parsedName';
    return l10n.project;
  }
}

/// Presentation-friendly projection of [QuickCaptureDraft].
///
/// Resolving `@project` against the real projects needs a BuildContext, so the
/// parser stays pure and this view resolves the name lazily.
class QuickCaptureParseView {
  final String title;
  final DateTime? dueDate;
  final bool hasExplicitTime;
  final TaskPriority? priority;
  final List<String> tags;
  final String? projectName;

  const QuickCaptureParseView({
    this.title = '',
    this.dueDate,
    this.hasExplicitTime = false,
    this.priority,
    this.tags = const [],
    this.projectName,
  });

  factory QuickCaptureParseView.fromDraft(QuickCaptureDraft draft) {
    return QuickCaptureParseView(
      title: draft.title,
      dueDate: draft.dueDate,
      hasExplicitTime: draft.hasExplicitTime,
      priority: draft.priority,
      tags: draft.tags,
      projectName: draft.projectName,
    );
  }

  /// One line that tells the user what will be saved.
  String summary(AppLocalizations l10n) {
    if (title.isEmpty) return l10n.quickCaptureSyntax;
    final parts = <String>[title];
    if (priority != null) parts.add('· ${_priorityName(l10n)}');
    return parts.join(' ');
  }

  String _priorityName(AppLocalizations l10n) {
    switch (priority) {
      case TaskPriority.low:
        return l10n.priorityLow;
      case TaskPriority.medium:
        return l10n.priorityMedium;
      case TaskPriority.high:
        return l10n.priorityHigh;
      case TaskPriority.urgent:
        return l10n.priorityUrgent;
      case null:
        return '';
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! QuickCaptureParseView) return false;
    return title == other.title &&
        dueDate == other.dueDate &&
        hasExplicitTime == other.hasExplicitTime &&
        priority == other.priority &&
        projectName == other.projectName &&
        _sameTags(tags, other.tags);
  }

  @override
  int get hashCode => Object.hash(
    title,
    dueDate,
    hasExplicitTime,
    priority,
    projectName,
    Object.hashAll(tags),
  );

  static bool _sameTags(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Small pill used for the parsed metadata.
class _CaptureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool active;
  final Color? color;

  const _CaptureChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.onClear,
    this.active = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final tint = color ?? colors.accent;
    final foreground = active ? tint : colors.textSecondary;
    final background = active ? tint.withValues(alpha: 0.12) : colors.surface;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(BrainRadius.full),
      child: InkWell(
        borderRadius: BorderRadius.circular(BrainRadius.full),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  // A tinted icon is a signal; the label stays readable in
                  // both themes instead of using the fill colour as text.
                  color: active ? colors.textPrimary : colors.textSecondary,
                ),
              ),
              if (onClear != null) ...[
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  label: AppLocalizations.of(context).clear,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(BrainRadius.full),
                    onTap: onClear,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 13,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Resolves `@project` names against the stored projects.
///
/// Lives here (instead of in the parser) because name matching belongs to the
/// view layer: the parser never needs a provider.
String? resolveProjectIdByName(List<Project> projects, String? name) {
  if (name == null || name.trim().isEmpty) return null;
  final needle = name.trim().toLowerCase();
  for (final project in projects) {
    if (project.title.toLowerCase() == needle) return project.id;
  }
  for (final project in projects) {
    if (project.title.toLowerCase().contains(needle)) return project.id;
  }
  return null;
}
