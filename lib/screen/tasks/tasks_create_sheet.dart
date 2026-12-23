// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/format_prefs.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/keyboard_aware_padding.dart';
import '../../models/task.dart';
import '../../models/recurrence_rule.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/app_pickers.dart';

Color _priorityColor(int index, BrainColors colors) {
  switch (index) {
    case 0:
      return colors.priorityNone;
    case 1:
      return colors.priorityLow;
    case 2:
      return colors.priorityMedium;
    default:
      return colors.priorityHigh;
  }
}

Future<void> showTaskCreateSheet(
  BuildContext context,
  TaskStatus status,
  TasksProvider provider, {
  DateTime? initialDueDate,
  String? projectId,
  List<String> linkedGoalIds = const [],
}) async {
  // The sheet rebuilds `l10n` from its own (mounted) context below; a copy
  // taken here from the caller's context would go stale with it.
  final titleCtl = TextEditingController();
  var priority = TaskPriority.medium;
  var dueDate = initialDueDate ?? DateTime.now().add(const Duration(days: 1));
  // A date-only default keeps its all-day meaning; an explicit time from the
  // combined picker must not be mistaken for midnight/date-only.
  var dueHasTime = !Task.isDateOnlyValue(dueDate);
  RecurrenceFrequency? recurrence;
  final initialDue = dueDate;
  var titleListenerAdded = false;
  var lastDirty = false;
  var lastCanSave = false;
  var isSaving = false;
  var saved = false;
  final colors = BrainColors.of(context);

  await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => DisposeOnUnmount(
      onDispose: titleCtl.dispose,
      child: KeyboardAwarePadding(
        child: StatefulBuilder(
          builder: (context, setModalState) {
            final l10n = AppLocalizations.of(context);
            final colors = BrainColors.of(context);
            bool isDirty() =>
                titleCtl.text.isNotEmpty ||
                priority != TaskPriority.medium ||
                dueDate != initialDue ||
                recurrence != null;
            if (!titleListenerAdded) {
              titleListenerAdded = true;
              titleCtl.addListener(() {
                final dirty = isDirty();
                final canSave = titleCtl.text.trim().isNotEmpty;
                // Rebuild on every keystroke while dirty: lastDirty can go stale
                // when a chip/date change reverts the form to clean.
                if (dirty || lastDirty || canSave != lastCanSave) {
                  lastDirty = dirty;
                  lastCanSave = canSave;
                  setModalState(() {});
                }
              });
            }
            Future<bool> confirmDiscard() async {
              if (!isDirty()) return true;
              final result = await showDialog<bool>(
                context: context,
                builder: (dctx) => AlertDialog(
                  backgroundColor: colors.card,
                  title: Text(l10n.discardTitle),
                  content: Text(l10n.discardContent),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dctx, false),
                      child: Text(l10n.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dctx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.red,
                        foregroundColor: BrainColors.readableOn(colors.red),
                      ),
                      child: Text(l10n.discard),
                    ),
                  ],
                ),
              );
              return result ?? false;
            }

            return PopScope(
              canPop: saved || !isDirty(),
              onPopInvokedWithResult: (didPop, _) async {
                if (didPop) return;
                if (await confirmDiscard() && ctx.mounted) {
                  Navigator.pop(ctx);
                }
              },
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(left: 20, right: 20, top: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 24,
                            decoration: BoxDecoration(
                              color: status.color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              AppLocalizations.of(
                                context,
                              ).newTaskWithStatus(status.label(context)),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: l10n.close,
                            icon: Icon(
                              Icons.close,
                              color: colors.textSecondary,
                            ),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    if (await confirmDiscard() && ctx.mounted) {
                                      Navigator.pop(ctx);
                                    }
                                  },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.done,
                        controller: titleCtl,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: l10n.createTask,
                          filled: true,
                          fillColor: colors.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: TaskPriority.values.map((p) {
                          final selected = priority == p;
                          final color = _priorityColor(p.index, colors);
                          return ChoiceChip(
                            label: Text(p.label(context)),
                            selected: selected,
                            selectedColor: color.withValues(alpha: 0.15),
                            backgroundColor: colors.card,
                            labelStyle: TextStyle(
                              color: selected ? color : colors.textSecondary,
                              fontSize: 11,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? color.withValues(alpha: 0.4)
                                  : colors.border,
                            ),
                            onSelected: (_) =>
                                setModalState(() => priority = p),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.repeat_rounded,
                            size: 14,
                            color: colors.textTertiary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.repeatLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final option in <RecurrenceFrequency?>[
                            null,
                            ...RecurrenceFrequency.values,
                          ])
                            ChoiceChip(
                              label: Text(switch (option) {
                                null => l10n.noRepeat,
                                RecurrenceFrequency.daily =>
                                  l10n.recurrenceDaily,
                                RecurrenceFrequency.weekly =>
                                  l10n.recurrenceWeekly,
                                RecurrenceFrequency.monthly =>
                                  l10n.recurrenceMonthly,
                                RecurrenceFrequency.yearly =>
                                  l10n.recurrenceYearly,
                              }, style: TextStyle(fontSize: 11)),
                              selected: recurrence == option,
                              selectedColor: colors.accent.withValues(
                                alpha: 0.15,
                              ),
                              backgroundColor: colors.card,
                              labelStyle: TextStyle(
                                color: recurrence == option
                                    ? colors.accentText
                                    : colors.textSecondary,
                                fontWeight: recurrence == option
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                              side: BorderSide(
                                color: recurrence == option
                                    ? colors.accent.withValues(alpha: 0.4)
                                    : colors.border,
                              ),
                              onSelected: (_) =>
                                  setModalState(() => recurrence = option),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 14,
                            color: colors.textTertiary,
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () async {
                              final picked = await showAppDateTimePicker(
                                context: context,
                                initialDate: dueDate,
                                firstDate: DateTime.now().subtract(
                                  const Duration(days: 30),
                                ),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  dueDate = picked;
                                  dueHasTime = true;
                                });
                              }
                            },
                            child: Text(
                              dueHasTime
                                  ? FormatPrefs.formatDateTime(dueDate)
                                  : FormatPrefs.formatDate(dueDate),
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Spacer(),
                          FilledButton(
                            onPressed: titleCtl.text.trim().isEmpty || isSaving
                                ? null
                                : () async {
                                    final title = titleCtl.text.trim();
                                    if (title.isEmpty || isSaving) return;
                                    setModalState(() => isSaving = true);
                                    final result = await provider.addTask(
                                      title: title,
                                      priority: priority,
                                      status: status,
                                      dueDate: dueDate,
                                      dateOnlyDueOverride: !dueHasTime,
                                      projectId: projectId,
                                      linkedGoalIds: linkedGoalIds,
                                      recurrence: recurrence == null
                                          ? null
                                          : RecurrenceRule(
                                              frequency: recurrence!,
                                            ),
                                    );
                                    if (!ctx.mounted) return;
                                    if (result.isFailure) {
                                      setModalState(() => isSaving = false);
                                      return;
                                    }
                                    saved = true;
                                    Navigator.pop(ctx, true);
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.accent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(l10n.createTask),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
