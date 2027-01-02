// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/gym_entry.dart';
import '../../providers/gym_provider.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/search_text.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/app_text_form_field.dart';
import '../../widgets/charts/chart_scale.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/favorite_icon_button.dart';
import '../../widgets/search_field.dart';
import '../../widgets/app_chrome.dart';

enum _GymView { training, progress }

class GymScreen extends StatefulWidget {
  const GymScreen({super.key});

  @override
  State<GymScreen> createState() => _GymScreenState();
}

class _GymScreenState extends State<GymScreen> {
  final _searchController = TextEditingController();
  _GymView _view = _GymView.training;
  GymActivity? _activityFilter;
  bool _onlyFavorites = false;
  String _query = '';
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    AppNavigation.registerCreationAction(
      'gym',
      label: (l10n) => l10n.gymAdd,
      action: () => _openForm(context, context.read<GymProvider>()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<GymProvider>();
      if (!provider.isLoaded) provider.loadEntries();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('gym');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Consumer<GymProvider>(
      builder: (context, provider, _) {
        final selectable = _filtered(provider.entries);
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              selectable.isNotEmpty &&
              selectable.every((entry) => _selectedIds.contains(entry.id)),
          onSelectAll: () => _toggleSelectAll(selectable),
          actions: [
            SelectionAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              color: colors.red,
              onPressed: () => _deleteSelected(provider),
            ),
          ],
          child: SafeArea(
            child: CollectionTopLayout(
              tipScreenId: 'gym',
              header: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(context, provider),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: CollectionSegmentedSelector<_GymView>(
                      segments: [
                        ButtonSegment(
                          value: _GymView.training,
                          icon: const Icon(
                            Icons.fitness_center_rounded,
                            size: 16,
                          ),
                          label: Text(l10n.gymTraining),
                        ),
                        ButtonSegment(
                          value: _GymView.progress,
                          icon: const Icon(Icons.insights_rounded, size: 16),
                          label: Text(l10n.gymProgress),
                        ),
                      ],
                      selected: {_view},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _view = selection.first;
                          if (_view == _GymView.progress) {
                            _selectionMode = false;
                            _selectedIds.clear();
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
              builder: (context, topInset) => _view == _GymView.training
                  ? _buildTraining(context, provider, topInset)
                  : _buildProgress(context, provider, topInset),
            ),
          ),
        );
      },
    );
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _enterSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<GymEntry> entries) {
    setState(() {
      final all =
          entries.isNotEmpty &&
          entries.every((entry) => _selectedIds.contains(entry.id));
      if (all) {
        _selectedIds.removeAll(entries.map((entry) => entry.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(entries.map((entry) => entry.id));
      }
    });
  }

  Future<void> _deleteSelected(GymProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.entries
        .where((entry) => _selectedIds.contains(entry.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(
      selected.map((entry) => entry.id),
    );
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.gymDeleted);
  }

  Widget _buildHeader(BuildContext context, GymProvider provider) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchGymHint,
      onChanged: (value) => setState(() => _query = value),
      onCleared: () => setState(() => _query = ''),
      actions: [
        CollectionToolbarButton(
          icon: Icons.filter_alt_outlined,
          label: l10n.filter,
          isActive: _activeFilterCount() > 0,
          badgeCount: _activeFilterCount(),
          onTap: _showFilters,
        ),
        if (provider.entries.isNotEmpty)
          CollectionToolbarButton(
            icon: Icons.replay_rounded,
            label: l10n.gymRepeatLast,
            isActive: false,
            onTap: () => _openForm(
              context,
              provider,
              template: provider.mostRecentEntry,
            ),
          ),
      ],
      activeFilters: _buildFilterChips(context),
      onClearFilters: _clearFilters,
      clearLabel: l10n.clear,
    );
  }

  List<GymEntry> _filtered(List<GymEntry> entries) {
    final query = normalizeSearchText(_query);
    return entries.where((entry) {
      if (_activityFilter != null && entry.activity != _activityFilter) {
        return false;
      }
      if (_onlyFavorites && !entry.isFavorite) return false;
      if (query.isEmpty) return true;
      return normalizeSearchText(entry.title).contains(query) ||
          normalizeSearchText(entry.notes).contains(query) ||
          entry.exercises.any(
            (exercise) => normalizeSearchText(exercise.name).contains(query),
          );
    }).toList();
  }

  int _activeFilterCount() {
    var count = 0;
    if (_query.trim().isNotEmpty) count++;
    if (_activityFilter != null) count++;
    if (_onlyFavorites) count++;
    return count;
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _activityFilter = null;
      _onlyFavorites = false;
    });
  }

  Future<void> _showFilters() async {
    var activity = _activityFilter;
    var onlyFavorites = _onlyFavorites;
    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        final l10n = AppLocalizations.of(context);
        final colors = BrainColors.of(context);
        final options = <(GymActivity?, String)>[
          (null, l10n.gymAllActivities),
          (GymActivity.strength, l10n.gymActivityStrength),
          (GymActivity.cardio, l10n.gymActivityCardio),
          (GymActivity.mobility, l10n.gymActivityMobility),
          (GymActivity.other, l10n.gymActivityOther),
        ];
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.star_outline_rounded,
              title: l10n.extraFilters,
              child: CollectionFilterSwitch(
                title: l10n.favoritesOnly,
                value: onlyFavorites,
                onChanged: (value) =>
                    setModalState(() => onlyFavorites = value),
              ),
            ),
            CollectionFilterSection(
              icon: Icons.fitness_center_rounded,
              title: l10n.type,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => activity = null),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final option in options)
                    CollectionFilterOptionChip(
                      label: option.$2,
                      color: colors.blue,
                      selected: activity == option.$1,
                      onTap: () => setModalState(() => activity = option.$1),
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
      _activityFilter = activity;
      _onlyFavorites = onlyFavorites;
    });
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_activityFilter != null) {
      chips.add(
        CollectionActiveFilterChip(
          label: '${l10n.type}: ${_activityLabel(_activityFilter!, l10n)}',
          onRemove: () => setState(() => _activityFilter = null),
        ),
      );
    }
    if (_onlyFavorites) {
      chips.add(
        CollectionActiveFilterChip(
          label: l10n.favoritesOnly,
          onRemove: () => setState(() => _onlyFavorites = false),
        ),
      );
    }
    if (_query.trim().isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '"${_query.trim()}"',
          onRemove: () {
            _searchController.clear();
            setState(() => _query = '');
          },
        ),
      );
    }
    return chips;
  }

  String _activityLabel(GymActivity activity, AppLocalizations l10n) {
    return switch (activity) {
      GymActivity.strength => l10n.gymActivityStrength,
      GymActivity.cardio => l10n.gymActivityCardio,
      GymActivity.mobility => l10n.gymActivityMobility,
      GymActivity.other => l10n.gymActivityOther,
    };
  }

  Widget _buildTraining(
    BuildContext context,
    GymProvider provider,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadEntries(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final entries = _filtered(provider.entries);
    if (entries.isEmpty) {
      if (_activeFilterCount() > 0) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: AppSearchEmptyState(
            icon: Icons.search_off_rounded,
            title: l10n.noResults,
            message: l10n.financeNoResultsMsg,
            actionLabel: l10n.clearFilters,
            onAction: _clearFilters,
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: AppSearchEmptyState(
          icon: Icons.fitness_center_rounded,
          title: l10n.gymEmptyTitle,
          message: l10n.gymEmptyMessage,
          actionLabel: l10n.gymAdd,
          onAction: () => _openForm(context, provider),
        ),
      );
    }
    return PaginatedListView<GymEntry>(
      items: entries,
      onRefresh: () => provider.loadEntries(),
      topInset: topInset,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
      itemBuilder: (context, entry) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SelectableCard(
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(entry.id),
          onLongPress: () => _enterSelection(entry.id),
          onSelect: () => _toggleSelection(entry.id),
          child: _WorkoutCard(
            entry: entry,
            isFavorite: entry.isFavorite,
            onToggleFavorite: () => provider.toggleFavorite(entry.id),
            onTap: () => _openForm(context, provider, entry: entry),
            onDelete: () => _delete(context, provider, entry),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress(
    BuildContext context,
    GymProvider provider,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    if (!provider.isLoaded) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final counts = provider.lastSevenDayCounts;
    final highest = counts.fold<int>(0, math.max);
    final scale = ChartScale.forMax(highest.toDouble(), integers: true);
    final totalSessions = counts.fold<int>(0, (sum, value) => sum + value);
    final totalMinutes = provider.entries.fold<int>(
      0,
      (sum, entry) => sum + entry.durationMinutes,
    );
    final top = provider.topExercisesByVolume.take(5).toList();
    final records = provider.topPersonalRecords.take(5).toList();
    final now = DateTime.now();
    // Scale the tile box with the text so a two-line label cannot overflow it.
    final kpiHeight =
        72.0 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 80),
      children: [
        SizedBox(
          height: kpiHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _GymKpiTile(
                  value: provider.entries.length.toString(),
                  label: l10n.gymTotalSessions,
                  color: colors.blue,
                  icon: Icons.fitness_center_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _GymKpiTile(
                  value: totalMinutes.toString(),
                  label: l10n.gymTotalMinutes,
                  color: colors.green,
                  icon: Icons.timer_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _GymKpiTile(
                  value: provider.totalVolume.toStringAsFixed(0),
                  label: l10n.gymVolume,
                  color: colors.orange,
                  icon: Icons.trending_up_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _GymKpiTile(
                  value: provider.currentStreak.toString(),
                  label: l10n.gymStreak,
                  color: colors.accent,
                  icon: Icons.local_fire_department_rounded,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.gymLast7Days,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                label: '${l10n.gymLast7Days}: $totalSessions',
                child: SizedBox(
                  height: 150,
                  child: highest == 0
                      ? Center(
                          child: Text(
                            l10n.noData,
                            style: TextStyle(color: colors.textTertiary),
                          ),
                        )
                      : BarChart(
                          BarChartData(
                            maxY: scale.maxY,
                            alignment: BarChartAlignment.spaceAround,
                            barTouchData: BarTouchData(
                              touchTooltipData: BarTouchTooltipData(
                                tooltipRoundedRadius: 10,
                                tooltipPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                tooltipMargin: 8,
                                fitInsideHorizontally: true,
                                fitInsideVertically: true,
                                tooltipBorder: BorderSide(
                                  color: colors.border.withValues(alpha: 0.6),
                                ),
                                getTooltipColor: (_) => colors.cardElevated,
                                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                  final index = group.x.toInt();
                                  final day = DateTime(
                                    now.year,
                                    now.month,
                                    now.day,
                                  ).subtract(Duration(days: 6 - index));
                                  return BarTooltipItem(
                                    '${DateFormat.MMMEd(l10n.localeName).format(day)}\n'
                                    '${counts[index]}',
                                    TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  );
                                },
                              ),
                            ),
                            gridData: FlGridData(
                              horizontalInterval: scale.interval,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: colors.border.withValues(alpha: 0.3),
                                strokeWidth: 1,
                                dashArray: const [4, 4],
                              ),
                              drawVerticalLine: false,
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 26,
                                  interval: scale.interval,
                                  getTitlesWidget: (value, meta) {
                                    if (value <= 0 || value > scale.maxY) {
                                      return const SizedBox.shrink();
                                    }
                                    return SideTitleWidget(
                                      axisSide: AxisSide.left,
                                      space: 6,
                                      child: Text(
                                        value.toInt().toString(),
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: colors.textTertiary,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 24,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) {
                                    final index = value.toInt();
                                    if (index < 0 || index >= 7) {
                                      return const SizedBox.shrink();
                                    }
                                    final day = DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                    ).subtract(Duration(days: 6 - index));
                                    final isToday = index == 6;
                                    return SideTitleWidget(
                                      axisSide: AxisSide.bottom,
                                      space: 6,
                                      child: Text(
                                        DateFormat.E(
                                          l10n.localeName,
                                        ).format(day),
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: isToday
                                              ? colors.textPrimary
                                              : colors.textTertiary,
                                          fontWeight: isToday
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            barGroups: [
                              for (var index = 0; index < 7; index++)
                                BarChartGroupData(
                                  x: index,
                                  barRods: [
                                    BarChartRodData(
                                      toY: counts[index].toDouble(),
                                      width: 12,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(4),
                                      ),
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          colors.blue.withValues(alpha: 0.5),
                                          colors.blue,
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.gymPersonalRecords,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (records.isEmpty)
                Text(
                  l10n.gymNoRecords,
                  style: TextStyle(color: colors.textTertiary),
                )
              else
                for (final record in records)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          '${record.value.toStringAsFixed(1)} kg',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.gymTopExercises,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (top.isEmpty)
                Text(
                  l10n.gymNoExercises,
                  style: TextStyle(color: colors.textTertiary),
                )
              else
                for (final exercise in top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            exercise.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: top.first.value == 0
                                  ? 0
                                  : exercise.value / top.first.value,
                              minHeight: 7,
                              backgroundColor: colors.surfaceVariant,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colors.blue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          exercise.value.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openForm(
    BuildContext context,
    GymProvider provider, {
    GymEntry? entry,
    GymEntry? template,
  }) async {
    HapticHelper.selection();
    final result = await GymFormSheet.show(
      context,
      entry: entry,
      template: template,
      recentExercises: provider.recentExercises,
    );
    if (result == null || !context.mounted) return;
    if (entry == null) {
      await provider.addEntry(
        title: result.title,
        activity: result.activity,
        date: result.date,
        durationMinutes: result.durationMinutes,
        intensity: result.intensity,
        exercises: result.exercises,
        notes: result.notes,
      );
    } else {
      await provider.updateEntry(
        entry.copyWith(
          title: result.title,
          activity: result.activity,
          date: result.date,
          durationMinutes: result.durationMinutes,
          intensity: result.intensity,
          exercises: result.exercises,
          notes: result.notes,
        ),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    GymProvider provider,
    GymEntry entry,
  ) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    HapticHelper.medium();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(l10n.gymDeleteTitle),
        content: Text(l10n.gymDeleteMessage(entry.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final deleted = await provider.deleteEntry(entry.id);
    if (deleted && context.mounted) {
      showSuccessNotification(l10n.gymDeleted);
    }
  }
}

class _WorkoutCard extends StatelessWidget {
  final GymEntry entry;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _WorkoutCard({
    required this.entry,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final (icon, color, label) = switch (entry.activity) {
      GymActivity.strength => (
        Icons.fitness_center_rounded,
        colors.blue,
        l10n.gymActivityStrength,
      ),
      GymActivity.cardio => (
        Icons.directions_run_rounded,
        colors.red,
        l10n.gymActivityCardio,
      ),
      GymActivity.mobility => (
        Icons.self_improvement_rounded,
        colors.green,
        l10n.gymActivityMobility,
      ),
      GymActivity.other => (
        Icons.sports_gymnastics_rounded,
        colors.orange,
        l10n.gymActivityOther,
      ),
    };
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
            border: Border.all(color: color.withValues(alpha: 0.18)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          FormatPrefs.formatDate(entry.date),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$label · ${entry.durationMinutes} ${l10n.gymMinutes} · ${entry.exercises.length} ${l10n.gymExercises.toLowerCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        for (var index = 0; index < 5; index++)
                          Icon(
                            index < entry.intensity
                                ? Icons.bolt_rounded
                                : Icons.bolt_outlined,
                            size: 12,
                            color: index < entry.intensity
                                ? colors.orange
                                : colors.textTertiary.withValues(alpha: 0.4),
                          ),
                        if (entry.totalVolume > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${entry.totalVolume.toStringAsFixed(0)} kg',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (entry.notes.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        entry.notes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              FavoriteIconButton(
                isFavorite: isFavorite,
                onPressed: onToggleFavorite,
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: l10n.delete,
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: colors.textTertiary,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GymFormResult {
  final String title;
  final GymActivity activity;
  final DateTime date;
  final int durationMinutes;
  final int intensity;
  final List<GymExercise> exercises;
  final String notes;

  const GymFormResult({
    required this.title,
    required this.activity,
    required this.date,
    required this.durationMinutes,
    required this.intensity,
    required this.exercises,
    required this.notes,
  });
}

class _ExerciseDraft {
  final TextEditingController name;
  final TextEditingController sets;
  final TextEditingController reps;
  final TextEditingController weight;

  _ExerciseDraft({
    String name = '',
    int sets = 3,
    int reps = 10,
    double weight = 0,
  }) : name = TextEditingController(text: name),
       sets = TextEditingController(text: '$sets'),
       reps = TextEditingController(text: '$reps'),
       weight = TextEditingController(
         text: weight == 0 ? '' : weight.toStringAsFixed(1),
       );

  factory _ExerciseDraft.fromExercise(GymExercise exercise) => _ExerciseDraft(
    name: exercise.name,
    sets: exercise.sets,
    reps: exercise.reps,
    weight: exercise.weightKg,
  );

  GymExercise? toExercise() {
    final exerciseName = name.text.trim();
    if (exerciseName.isEmpty) return null;
    return GymExercise(
      name: exerciseName,
      sets: int.tryParse(sets.text.trim()) ?? 3,
      reps: int.tryParse(reps.text.trim()) ?? 10,
      weightKg: FormatPrefs.parseFiniteDouble(weight.text) ?? 0,
    );
  }

  void dispose() {
    name.dispose();
    sets.dispose();
    reps.dispose();
    weight.dispose();
  }
}

class GymFormSheet extends StatefulWidget {
  final GymEntry? entry;
  final GymEntry? template;
  final List<GymExercise> recentExercises;

  const GymFormSheet({
    super.key,
    this.entry,
    this.template,
    this.recentExercises = const [],
  });

  static Future<GymFormResult?> show(
    BuildContext context, {
    GymEntry? entry,
    GymEntry? template,
    List<GymExercise> recentExercises = const [],
  }) {
    return showModalBottomSheet<GymFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => GymFormSheet(
        entry: entry,
        template: template,
        recentExercises: recentExercises,
      ),
    );
  }

  @override
  State<GymFormSheet> createState() => _GymFormSheetState();
}

class _GymFormSheetState extends State<GymFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _durationController;
  late final TextEditingController _notesController;
  final List<_ExerciseDraft> _exercises = [];
  late GymActivity _activity;
  late DateTime _date;
  late int _intensity;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    final template = widget.template;
    final source = entry ?? template;
    _titleController = TextEditingController(text: source?.title ?? '');
    _durationController = TextEditingController(
      text: '${source?.durationMinutes ?? 60}',
    );
    _notesController = TextEditingController(text: source?.notes ?? '');
    _activity = source?.activity ?? GymActivity.strength;
    _date = entry?.date ?? DateTime.now();
    _intensity = source?.intensity ?? 3;
    if (source != null) {
      for (final exercise in source.exercises) {
        _exercises.add(_ExerciseDraft.fromExercise(exercise));
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    for (final exercise in _exercises) {
      exercise.dispose();
    }
    super.dispose();
  }

  void _addExercise() {
    setState(() => _exercises.add(_ExerciseDraft()));
  }

  void _addRecentExercise(GymExercise exercise) {
    setState(() => _exercises.add(_ExerciseDraft.fromExercise(exercise)));
  }

  void _removeExercise(int index) {
    final removed = _exercises.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final duration = int.tryParse(_durationController.text.trim()) ?? 60;
    Navigator.pop(
      context,
      GymFormResult(
        title: _titleController.text.trim(),
        activity: _activity,
        date: _date,
        durationMinutes: duration < 1 ? 1 : duration,
        intensity: _intensity,
        exercises: [for (final draft in _exercises) ?draft.toExercise()],
        notes: _notesController.text.trim(),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final labels = {
      GymActivity.strength: l10n.gymActivityStrength,
      GymActivity.cardio: l10n.gymActivityCardio,
      GymActivity.mobility: l10n.gymActivityMobility,
      GymActivity.other: l10n.gymActivityOther,
    };
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
                      color: colors.blue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.fitness_center_rounded,
                      size: 20,
                      color: colors.blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.entry == null ? l10n.gymAdd : l10n.edit,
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
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AppTextFormField(
                controller: _titleController,
                autofocus: widget.entry == null,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.gymSessionTitle,
                  isDense: true,
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? l10n.titleRequired : null,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in labels.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: _activity == entry.key,
                      onSelected: (_) => setState(() => _activity = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: AppTextFormField(
                      controller: _durationController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: l10n.gymDuration,
                        isDense: true,
                      ),
                      validator: (value) {
                        final minutes = int.tryParse((value ?? '').trim());
                        return minutes == null || minutes < 1
                            ? l10n.gymDurationInvalid
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: l10n.gymDate,
                          isDense: true,
                        ),
                        child: Text(FormatPrefs.formatDate(_date)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                l10n.gymIntensity,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var value = 1; value <= 5; value++) ...[
                    if (value > 1) const SizedBox(width: 6),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _intensity = value),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _intensity == value
                                ? colors.orange.withValues(alpha: 0.16)
                                : colors.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _intensity == value
                                  ? colors.orange.withValues(alpha: 0.45)
                                  : colors.border,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$value',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _intensity == value
                                    ? colors.orange
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.gymExercises,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addExercise,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(l10n.gymAddExercise),
                  ),
                ],
              ),
              if (widget.recentExercises.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.gymRecentExercises,
                  style: TextStyle(fontSize: 11, color: colors.textTertiary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final exercise in widget.recentExercises)
                      ActionChip(
                        label: Text(exercise.name),
                        onPressed: () => _addRecentExercise(exercise),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              for (var index = 0; index < _exercises.length; index++)
                _buildExerciseRow(index, l10n, colors),
              const SizedBox(height: 14),
              TextFormField(
                selectAllOnFocus: false,
                controller: _notesController,
                minLines: 2,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.notes,
                  alignLabelWithHint: true,
                  isDense: true,
                ),
              ),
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
                        backgroundColor: colors.blue,
                        foregroundColor: BrainColors.readableOn(colors.blue),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
      ),
    );
  }

  Widget _buildExerciseRow(
    int index,
    AppLocalizations l10n,
    BrainColors colors,
  ) {
    final draft = _exercises[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  selectAllOnFocus: false,
                  controller: draft.name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.gymExerciseName,
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _removeExercise(index),
                tooltip: l10n.delete,
                icon: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  selectAllOnFocus: false,
                  controller: draft.sets,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: l10n.gymSets,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  selectAllOnFocus: false,
                  controller: draft.reps,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: l10n.gymReps,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  selectAllOnFocus: false,
                  controller: draft.weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.gymWeightKg,
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One KPI in the compact progress header. The old 2×2 cards spent ~180 px on
/// four numbers; this row keeps them all visible in one line of tiles.
class _GymKpiTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final IconData icon;

  const _GymKpiTile({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: colors.readableText(color),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              height: 1.15,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
