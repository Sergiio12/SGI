// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/project.dart';

import '../utils/logging.dart';
import 'relation_field.dart';

class TaskProjectSelector extends StatelessWidget {
  final List<Project> projects;
  final String? selectedProjectId;
  final String searchQuery;
  final ValueChanged<String?> onSelected;
  final ValueChanged<String> onSearchChanged;

  /// Falls back to the localized default when the caller passes none.
  final String? emptyLabel;
  final String? searchHint;
  final String? label;
  final bool dense;

  const TaskProjectSelector({
    super.key,
    required this.projects,
    required this.selectedProjectId,
    required this.searchQuery,
    required this.onSelected,
    required this.onSearchChanged,
    this.emptyLabel,
    this.searchHint,
    this.label,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final emptyLabelText = emptyLabel ?? l10n.allProjects;
    Project? selectedProject;
    if (selectedProjectId != null) {
      try {
        selectedProject = projects.firstWhere((p) => p.id == selectedProjectId);
      } catch (e, st) { logError('task_project_selector.dart - operation failed', e, st); }
    }

    return RelationField(
      icon: Icons.folder_outlined,
      label: label ?? l10n.project,
      value: selectedProject != null
          ? '${selectedProject.emoji} ${selectedProject.title}'
          : emptyLabelText,
      isSet: selectedProject != null,
      dense: dense,
      accent: selectedProject != null
          ? Color(selectedProject.colorValue)
          : colors.blue,
      onTap: () => _showProjectPicker(context, emptyLabelText),
    );
  }

  void _showProjectPicker(BuildContext context, String emptyLabelText) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    String localQuery = searchQuery;
      showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setS) {
            final colors = BrainColors.of(context);
            final filtered = localQuery.isEmpty
                ? projects
                : projects
                    .where((p) => p.title
                        .toLowerCase()
                        .contains(localQuery.toLowerCase()))
                    .toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.selectProject,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.close,
                            icon: Icon(Icons.close,
                                color: colors.textSecondary),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        selectAllOnFocus: false,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        onChanged: (v) => setS(() {
                          localQuery = v;
                          onSearchChanged(v);
                        }),
                        decoration: InputDecoration(
                          hintText: searchHint ?? l10n.searchInProjects,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          filled: true,
                          fillColor: colors.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: filtered.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return ListTile(
                                minVerticalPadding: 6,
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: colors.accent
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(Icons.folder_off_outlined,
                                      size: 20, color: colors.accent),
                                ),
                                title: Text(
                                  emptyLabelText,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: selectedProjectId == null
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                trailing: selectedProjectId == null
                                    ? Icon(Icons.check_circle_rounded,
                                        size: 22, color: colors.green)
                                    : null,
                                onTap: () {
                                  onSelected(null);
                                  Navigator.pop(ctx);
                                },
                              );
                            }

                            final project = filtered[index - 1];
                            final isSelected = project.id == selectedProjectId;

                            return ListTile(
                              minVerticalPadding: 6,
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Color(project.colorValue)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Center(
                                  child: Text(project.emoji,
                                      style: const TextStyle(fontSize: 20)),
                                ),
                              ),
                              title: Text(
                                project.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                AppLocalizations.of(context)
                                    .tasksCount(project.taskIds.length),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: colors.textTertiary,
                                ),
                              ),
                              trailing: isSelected
                                  ? Icon(Icons.check_circle_rounded,
                                      size: 22, color: colors.green)
                                  : null,
                              onTap: () {
                                onSelected(project.id);
                                Navigator.pop(ctx);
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
          },
        );
      },
    );
  }
}
