// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/project.dart';
import '../providers/projects_provider.dart';

Future<String?> showProjectPickerModal(
  BuildContext context, {
  String? selectedProjectId,
  bool allowAll = false,
}) {
  final projects = List.of(context.read<ProjectsProvider>().projects);
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: BrainColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ProjectPickerSheet(
      projects: projects,
      selectedProjectId: selectedProjectId,
      allowAll: allowAll,
    ),
  );
}

class _ProjectPickerSheet extends StatefulWidget {
  final List<Project> projects;
  final String? selectedProjectId;
  final bool allowAll;

  const _ProjectPickerSheet({
    required this.projects,
    required this.selectedProjectId,
    required this.allowAll,
  });

  @override
  State<_ProjectPickerSheet> createState() => _ProjectPickerSheetState();
}

class _ProjectPickerSheetState extends State<_ProjectPickerSheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final query = _searchController.text.toLowerCase();
    final filtered = query.isEmpty
        ? widget.projects
        : widget.projects
              .where((p) => p.title.toLowerCase().contains(query))
              .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.selectProject,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                selectAllOnFocus: false,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.searchProjectHint,
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: colors.textTertiary,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.clear,
                          icon: Icon(
                            Icons.clear,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: filtered.isEmpty && query.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            l10n.noResults,
                            style: TextStyle(
                              color: colors.textTertiary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          if (widget.allowAll)
                            _ProjectTile(
                              label: l10n.allProjects,
                              icon: Icons.folder,
                              iconColor: colors.blue,
                              isSelected: widget.selectedProjectId == null,
                              onTap: () => Navigator.pop(context, null),
                            ),
                          ...filtered.map(
                            (p) => _ProjectTile(
                              label: p.title,
                              emoji: p.emoji,
                              isSelected: widget.selectedProjectId == p.id,
                              onTap: () => Navigator.pop(context, p.id),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  final String label;
  final String? emoji;
  final IconData? icon;
  final Color? iconColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _ProjectTile({
    required this.label,
    this.emoji,
    this.icon,
    this.iconColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      color: isSelected
          ? colors.accent.withValues(alpha: 0.1)
          : colors.surface,
      child: ListTile(
        dense: true,
        leading: emoji != null
            ? Text(emoji!, style: const TextStyle(fontSize: 20))
            : Icon(
                icon ?? Icons.folder,
                size: 20,
                color: iconColor == null
                    ? colors.textSecondary
                    : colors.readableText(iconColor!),
              ),
        title: Text(
          label,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 14,
          ),
        ),
        trailing: isSelected
            ? Icon(Icons.check_circle, color: colors.accentText, size: 20)
            : null,
        onTap: onTap,
      ),
    );
  }
}
