// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/goal.dart';
import 'app_text_form_field.dart';

/// Small creation sheets used by the quick "+" menu. They return a draft
/// instead of navigating to a full editor, so the footer and sidebar stay in
/// place and the user does not lose the tab they were working in.
class QuickCreateResult {
  final String title;
  final String body;
  final GoalHorizon? horizon;

  const QuickCreateResult({
    required this.title,
    required this.body,
    this.horizon,
  });
}

Future<QuickCreateResult?> showQuickProjectSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final colors = BrainColors.of(context);
  return _showQuickCreateSheet(
    context,
    heading: l10n.createProject,
    bodyLabel: l10n.description,
    actionLabel: l10n.create,
    icon: Icons.create_new_folder_outlined,
    accent: colors.orange,
  );
}

Future<QuickCreateResult?> showQuickGoalSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final colors = BrainColors.of(context);
  return _showQuickCreateSheet(
    context,
    heading: l10n.createGoal,
    bodyLabel: l10n.description,
    actionLabel: l10n.create,
    icon: Icons.track_changes_outlined,
    accent: colors.accent,
    showHorizon: true,
  );
}

Future<QuickCreateResult?> showQuickNoteSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final colors = BrainColors.of(context);
  return _showQuickCreateSheet(
    context,
    heading: l10n.createNote,
    bodyLabel: l10n.content,
    actionLabel: l10n.create,
    icon: Icons.note_add_outlined,
    accent: colors.green,
  );
}

Future<QuickCreateResult?> showQuickDiarySheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final colors = BrainColors.of(context);
  return _showQuickCreateSheet(
    context,
    heading: l10n.diaryNewEntry,
    bodyLabel: l10n.content,
    actionLabel: l10n.create,
    icon: Icons.auto_stories_rounded,
    accent: colors.purple,
  );
}

Future<QuickCreateResult?> _showQuickCreateSheet(
  BuildContext context, {
  required String heading,
  required String bodyLabel,
  required String actionLabel,
  required IconData icon,
  required Color accent,
  bool showHorizon = false,
}) {
  return showModalBottomSheet<QuickCreateResult>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: BrainColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _QuickCreateSheet(
      key: const ValueKey('quick-create-sheet'),
      heading: heading,
      bodyLabel: bodyLabel,
      actionLabel: actionLabel,
      icon: icon,
      accent: accent,
      showHorizon: showHorizon,
    ),
  );
}

class _QuickCreateSheet extends StatefulWidget {
  final String heading;
  final String bodyLabel;
  final String actionLabel;
  final IconData icon;
  final Color accent;
  final bool showHorizon;

  const _QuickCreateSheet({
    super.key,
    required this.heading,
    required this.bodyLabel,
    required this.actionLabel,
    required this.icon,
    required this.accent,
    required this.showHorizon,
  });

  @override
  State<_QuickCreateSheet> createState() => _QuickCreateSheetState();
}

class _QuickCreateSheetState extends State<_QuickCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  GoalHorizon _horizon = GoalHorizon.quarterly;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      QuickCreateResult(
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        horizon: widget.showHorizon ? _horizon : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Form(
          key: _formKey,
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: widget.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(widget.icon, size: 20, color: widget.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.heading,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: l10n.cancel,
                    icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AppTextFormField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(color: colors.textPrimary),
                decoration: InputDecoration(
                  labelText: l10n.quickTitleLabel,
                  isDense: true,
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? l10n.titleRequired
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                selectAllOnFocus: false,
                controller: _bodyController,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(color: colors.textPrimary),
                decoration: InputDecoration(
                  labelText: widget.bodyLabel,
                  alignLabelWithHint: true,
                  isDense: true,
                ),
              ),
              if (widget.showHorizon) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.goals,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final horizon in GoalHorizon.values)
                      ChoiceChip(
                        label: Text(switch (horizon) {
                          GoalHorizon.monthly => l10n.goalMonthly,
                          GoalHorizon.quarterly => l10n.goalQuarterly,
                          GoalHorizon.yearly => l10n.goalYearly,
                        }),
                        selected: _horizon == horizon,
                        onSelected: (_) => setState(() => _horizon = horizon),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: widget.accent,
                        foregroundColor: BrainColors.readableOn(widget.accent),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(widget.actionLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
