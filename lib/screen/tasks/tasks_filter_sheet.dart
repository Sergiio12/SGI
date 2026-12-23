// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../utils/format_prefs.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';

enum TaskSortOption { priority, dueDate, createdAt, title }

class FilterSheetResult {
  final Set<TaskPriority> selectedPriorities;
  final TaskStatus? selectedStatus;
  final DateTimeRange? dueDateRange;
  final DateTimeRange? createdDateRange;
  final bool onlyWithDescription;
  final bool onlyWithProject;
  final bool onlyFavorites;
  final TaskSortOption sortOption;
  final bool clearAll;

  const FilterSheetResult({
    required this.selectedPriorities,
    required this.selectedStatus,
    required this.dueDateRange,
    required this.createdDateRange,
    required this.onlyWithDescription,
    required this.onlyWithProject,
    required this.onlyFavorites,
    required this.sortOption,
    this.clearAll = false,
  });
}

String sortOptionLabel(TaskSortOption option, BuildContext context) {
  final l10n = AppLocalizations.of(context);
  switch (option) {
    case TaskSortOption.priority:
      return l10n.sortPriority;
    case TaskSortOption.dueDate:
      return l10n.sortDueDate;
    case TaskSortOption.createdAt:
      return l10n.sortCreatedAt;
    case TaskSortOption.title:
      return l10n.sortTitle;
  }
}

/// Whether [date] falls inside [range], comparing whole calendar days.
/// A missing range filters nothing; a missing date never matches a range.
bool matchesDateRange(DateTime? date, DateTimeRange? range) {
  if (range == null) return true;
  if (date == null) return false;
  final day = DateTime(date.year, date.month, date.day);
  return !day.isBefore(range.start) && !day.isAfter(range.end);
}

String dateRangeLabel(DateTimeRange range) =>
    '${FormatPrefs.formatDate(range.start)} – '
    '${FormatPrefs.formatDate(range.end)}';

Future<FilterSheetResult?> showTaskFilterSheet(
  BuildContext context, {
  required Set<TaskPriority> initialPriorities,
  required TaskStatus? initialStatus,
  required DateTimeRange? initialDueDateRange,
  required DateTimeRange? initialCreatedDateRange,
  required bool initialDescription,
  required bool initialProject,
  required bool initialFavorites,
  required TaskSortOption initialSort,
}) async {
  final selectedPriorities = initialPriorities.toSet();
  var selectedStatus = initialStatus;
  var dueDateRange = initialDueDateRange;
  var createdDateRange = initialCreatedDateRange;
  var onlyWithDescription = initialDescription;
  var onlyWithProject = initialProject;
  var onlyFavorites = initialFavorites;
  var sortOption = initialSort;

  final action = await showCollectionFilterSheet(
    context,
    builder: (setModalState) {
      final l10n = AppLocalizations.of(context);
      final colors = BrainColors.of(context);
      return Column(
        children: [
          CollectionFilterSection(
            icon: Icons.flag_rounded,
            title: l10n.filterPriority,
            actionLabel: l10n.all,
            onAction: () => setModalState(
              () => selectedPriorities
                ..clear()
                ..addAll(TaskPriority.values),
            ),
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final priority in TaskPriority.values)
                  CollectionFilterOptionChip(
                    label: priority.label(context),
                    color: _priorityColor(priority, colors),
                    selected: selectedPriorities.contains(priority),
                    onTap: () => setModalState(() {
                      if (!selectedPriorities.remove(priority)) {
                        selectedPriorities.add(priority);
                      }
                    }),
                  ),
              ],
            ),
          ),
          CollectionFilterSection(
            icon: Icons.task_alt_rounded,
            title: l10n.status,
            actionLabel: l10n.all,
            onAction: () => setModalState(() => selectedStatus = null),
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final status in TaskStatus.values)
                  CollectionFilterOptionChip(
                    label: status.label(context),
                    color: status.color,
                    selected: selectedStatus == status,
                    onTap: () => setModalState(
                      () => selectedStatus = selectedStatus == status
                          ? null
                          : status,
                    ),
                  ),
              ],
            ),
          ),
          CollectionFilterSection(
            icon: Icons.event_rounded,
            title: l10n.filterDueDate,
            actionLabel: l10n.all,
            onAction: () => setModalState(() => dueDateRange = null),
            child: CollectionFilterDateRange(
              range: dueDateRange,
              color: colors.blue,
              onChanged: (range) => setModalState(() => dueDateRange = range),
            ),
          ),
          CollectionFilterSection(
            icon: Icons.history_rounded,
            title: l10n.sortCreatedAt,
            actionLabel: l10n.all,
            onAction: () => setModalState(() => createdDateRange = null),
            child: CollectionFilterDateRange(
              range: createdDateRange,
              color: colors.accent,
              onChanged: (range) =>
                  setModalState(() => createdDateRange = range),
            ),
          ),
          CollectionFilterSection(
            icon: Icons.tune_rounded,
            title: l10n.extraFilters,
            child: Column(
              children: [
                CollectionFilterSwitch(
                  title: l10n.onlyWithDescription,
                  value: onlyWithDescription,
                  onChanged: (value) =>
                      setModalState(() => onlyWithDescription = value),
                ),
                CollectionFilterSwitch(
                  title: l10n.onlyWithProject,
                  value: onlyWithProject,
                  onChanged: (value) =>
                      setModalState(() => onlyWithProject = value),
                ),
                CollectionFilterSwitch(
                  title: l10n.favoritesOnly,
                  value: onlyFavorites,
                  onChanged: (value) =>
                      setModalState(() => onlyFavorites = value),
                ),
              ],
            ),
          ),
          CollectionFilterSection(
            icon: Icons.sort_rounded,
            title: l10n.sortBy,
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final option in TaskSortOption.values)
                  CollectionFilterOptionChip(
                    label: sortOptionLabel(option, context),
                    color: colors.accent,
                    selected: sortOption == option,
                    onTap: () => setModalState(() => sortOption = option),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  if (action == null) return null;
  if (action == CollectionFilterAction.clear) {
    return FilterSheetResult(
      selectedPriorities: TaskPriority.values.toSet(),
      selectedStatus: null,
      dueDateRange: null,
      createdDateRange: null,
      onlyWithDescription: false,
      onlyWithProject: false,
      onlyFavorites: false,
      sortOption: TaskSortOption.priority,
      clearAll: true,
    );
  }

  return FilterSheetResult(
    selectedPriorities: selectedPriorities,
    selectedStatus: selectedStatus,
    dueDateRange: dueDateRange,
    createdDateRange: createdDateRange,
    onlyWithDescription: onlyWithDescription,
    onlyWithProject: onlyWithProject,
    onlyFavorites: onlyFavorites,
    sortOption: sortOption,
  );
}

Color _priorityColor(TaskPriority priority, BrainColors colors) {
  switch (priority) {
    case TaskPriority.low:
      return colors.priorityLow;
    case TaskPriority.medium:
      return colors.priorityMedium;
    case TaskPriority.high:
      return colors.priorityHigh;
    case TaskPriority.urgent:
      return colors.purple;
  }
}
