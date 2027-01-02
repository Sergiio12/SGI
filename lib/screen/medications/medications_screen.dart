// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/medication.dart';
import '../../providers/medications_provider.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/search_text.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/medication_form_fields.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/favorite_icon_button.dart';
import '../../widgets/search_field.dart';
import '../../widgets/app_chrome.dart';

enum _MedView { log, plans }

class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({super.key});

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  final _searchController = TextEditingController();
  late DateTime _selectedDay;
  String _query = '';
  _MedView _view = _MedView.log;
  Set<MedicationKind> _selectedKinds = {};
  bool _onlyFavorites = false;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    AppNavigation.registerCreationAction(
      'medications',
      label: (l10n) => _view == _MedView.plans ? l10n.medicationPlanAdd : l10n.medicationAdd,
      action: () => _openForm(context, context.read<MedicationsProvider>()),
    );
    _selectedDay = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<MedicationsProvider>();
      if (!provider.isLoaded) provider.loadItems();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('medications');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Consumer<MedicationsProvider>(
      builder: (context, provider, _) {
        final entries = _filtered(provider.entriesForDay(_selectedDay));
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              entries.isNotEmpty &&
              entries.every((entry) => _selectedIds.contains(entry.id)),
          onSelectAll: () => _toggleSelectAll(entries),
          actions: [
            SelectionAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              color: colors.red,
              onPressed: () => _deleteSelected(provider, entries),
            ),
          ],
          child: SafeArea(
            child: CollectionTopLayout(
              tipScreenId: 'medications',
              header: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(context, provider),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: CollectionSegmentedSelector<_MedView>(
                      segments: [
                        ButtonSegment(
                          value: _MedView.log,
                          icon: const Icon(Icons.event_note_rounded, size: 16),
                          label: Text(l10n.medicationLog),
                        ),
                        ButtonSegment(
                          value: _MedView.plans,
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(l10n.medicationPlans),
                        ),
                      ],
                      selected: {_view},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _view = selection.first;
                          if (_view == _MedView.plans) {
                            _selectionMode = false;
                            _selectedIds.clear();
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_view == _MedView.log) ...[
                    _buildDaySelector(context, provider),
                    _buildScheduledDoses(context, provider, _selectedDay),
                  ],
                ],
              ),
              builder: (context, topInset) => _view == _MedView.log
                  ? _buildDayList(context, provider, entries, topInset)
                  : _buildPlans(context, provider, topInset),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, MedicationsProvider provider) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchMedicationsHint,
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
      ],
      activeFilters: _buildFilterChips(context),
      onClearFilters: _clearFilters,
      clearLabel: l10n.clear,
    );
  }

  List<Medication> _filtered(List<Medication> entries) {
    final query = normalizeSearchText(_query);
    return entries.where((entry) {
      if (_selectedKinds.isNotEmpty && !_selectedKinds.contains(entry.kind)) {
        return false;
      }
      if (_onlyFavorites && !entry.isFavorite) return false;
      if (query.isEmpty) return true;
      return normalizeSearchText(entry.name).contains(query) ||
          normalizeSearchText(entry.dose).contains(query) ||
          normalizeSearchText(entry.notes).contains(query);
    }).toList();
  }

  int _activeFilterCount() {
    var count = 0;
    if (_query.trim().isNotEmpty) count++;
    if (_selectedKinds.isNotEmpty) count++;
    if (_onlyFavorites) count++;
    return count;
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _selectedKinds = {};
      _onlyFavorites = false;
    });
  }

  Future<void> _showFilters() async {
    final selectedKinds = Set<MedicationKind>.from(_selectedKinds);
    var onlyFavorites = _onlyFavorites;
    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        final l10n = AppLocalizations.of(context);
        final colors = BrainColors.of(context);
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
              icon: Icons.category_outlined,
              title: l10n.type,
              actionLabel: l10n.all,
              onAction: () => setModalState(selectedKinds.clear),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final kind in MedicationKind.values)
                    CollectionFilterOptionChip(
                      label: _kindLabel(kind, l10n),
                      color: _kindColor(kind, colors),
                      selected: selectedKinds.contains(kind),
                      onTap: () => setModalState(() {
                        if (!selectedKinds.remove(kind)) {
                          selectedKinds.add(kind);
                        }
                      }),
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
      _selectedKinds = selectedKinds;
      _onlyFavorites = onlyFavorites;
    });
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_selectedKinds.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.type}: '
              '${_selectedKinds.map((kind) => _kindLabel(kind, l10n)).join(', ')}',
          onRemove: () => setState(() => _selectedKinds = {}),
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

  String _kindLabel(MedicationKind kind, AppLocalizations l10n) {
    return switch (kind) {
      MedicationKind.medication => l10n.medicationTypeMedication,
      MedicationKind.supplement => l10n.medicationTypeSupplement,
      MedicationKind.other => l10n.medicationTypeOther,
    };
  }

  Color _kindColor(MedicationKind kind, BrainColors colors) {
    return switch (kind) {
      MedicationKind.medication => colors.green,
      MedicationKind.supplement => colors.orange,
      MedicationKind.other => colors.blue,
    };
  }

  Widget _buildDaySelector(BuildContext context, MedicationsProvider provider) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final count = provider.entriesForDay(_selectedDay).length;
    final today = _isToday(_selectedDay);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
      child: Row(
        children: [
          _DayStepButton(
            icon: Icons.chevron_left_rounded,
            tooltip: l10n.previousDay,
            onPressed: () => setState(
              () => _selectedDay = addCalendarDays(_selectedDay, -1),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => _pickDay(context),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        today
                            ? l10n.medicationToday
                            : FormatPrefs.formatDate(_selectedDay),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      l10n.medicationsIntakesCount(count),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!today)
            TextButton(
              onPressed: () {
                final now = DateTime.now();
                setState(
                  () => _selectedDay = DateTime(now.year, now.month, now.day),
                );
              },
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                l10n.medicationToday,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.accentText,
                ),
              ),
            ),
          _DayStepButton(
            icon: Icons.chevron_right_rounded,
            tooltip: l10n.nextDay,
            onPressed: () =>
                setState(() => _selectedDay = addCalendarDays(_selectedDay, 1)),
          ),
        ],
      ),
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

  void _toggleSelectAll(List<Medication> entries) {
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

  Future<void> _deleteSelected(
    MedicationsProvider provider,
    List<Medication> entries,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.items
        .where((entry) => _selectedIds.contains(entry.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(
      selected.map((entry) => entry.id),
    );
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.medicationsDeleted);
  }

  Widget _buildDayList(
    BuildContext context,
    MedicationsProvider provider,
    List<Medication> entries,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadItems(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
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
          icon: Icons.medication_outlined,
          title: l10n.medicationNoEntries,
          message: l10n.medicationsEmptyMessage,
          actionLabel: l10n.medicationAdd,
          onAction: () => _openForm(context, provider),
        ),
      );
    }
    return PaginatedListView<Medication>(
      items: entries,
      onRefresh: () => provider.loadItems(),
      topInset: topInset,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
      itemBuilder: (context, entry) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SelectableCard(
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(entry.id),
          onLongPress: () => _enterSelection(entry.id),
          onSelect: () => _toggleSelection(entry.id),
          borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
          child: _IntakeCard(
            entry: entry,
            isFavorite: entry.isFavorite,
            onToggleFavorite: () => provider.toggleFavorite(entry.id),
            onTap: () => _openForm(context, provider, item: entry),
            onDelete: () => _delete(context, provider, entry),
          ),
        ),
      ),
    );
  }

  Widget _buildScheduledDoses(
    BuildContext context,
    MedicationsProvider provider,
    DateTime day,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final doses = provider.scheduledDosesForDay(day);
    final quick = provider.recentIntakes;
    if (doses.isEmpty && quick.isEmpty) return const SizedBox.shrink();
    final taken = doses.where((dose) => dose.taken).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
          border: Border.all(color: colors.accent.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (doses.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: colors.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.medicationScheduledDoses,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '$taken/${doses.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: taken == doses.length
                          ? colors.green
                          : colors.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: doses.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final dose = doses[index];
                    return _DoseChip(
                      dose: dose,
                      onTap: () async {
                        if (dose.taken) {
                          await provider.clearDose(dose.plan, dose.time, day);
                        } else {
                          await provider.markDoseTaken(
                            dose.plan,
                            dose.time,
                            day,
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            ],
            if (quick.isNotEmpty) ...[
              if (doses.isNotEmpty) const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    l10n.medicationQuickTake,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: quick.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final item = quick[index];
                          return ActionChip(
                            avatar: Icon(
                              Icons.add_rounded,
                              size: 14,
                              color: colors.accentText,
                            ),
                            label: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            labelStyle:
                                (Theme.of(context).textTheme.labelMedium ??
                                        const TextStyle())
                                    .copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            backgroundColor: colors.surface,
                            side: BorderSide(color: colors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            onPressed: () => _quickTake(provider, item),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _quickTake(
    MedicationsProvider provider,
    Medication source,
  ) async {
    final now = DateTime.now();
    await provider.addIntake(
      name: source.name,
      kind: source.kind,
      dose: source.dose,
      method: source.method,
      takenAt: DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
        now.hour,
        now.minute,
      ),
      notes: source.notes,
    );
  }

  Widget _buildPlans(
    BuildContext context,
    MedicationsProvider provider,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadItems(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final plans = provider.plans.where((plan) {
      if (_selectedKinds.isNotEmpty && !_selectedKinds.contains(plan.kind)) {
        return false;
      }
      if (_onlyFavorites && !plan.isFavorite) return false;
      final query = normalizeSearchText(_query);
      if (query.isEmpty) return true;
      return normalizeSearchText(plan.name).contains(query) ||
          normalizeSearchText(plan.dose).contains(query) ||
          normalizeSearchText(plan.notes).contains(query);
    }).toList();
    if (plans.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: AppSearchEmptyState(
          icon: Icons.schedule_rounded,
          title: l10n.medicationPlanEmptyTitle,
          message: l10n.medicationPlanEmptyMessage,
          actionLabel: l10n.medicationPlanAdd,
          onAction: () => _openForm(context, provider),
        ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 80),
      itemCount: plans.length,
      itemBuilder: (context, index) {
        final plan = plans[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _PlanCard(
            plan: plan,
            schedule: _planSchedule(plan, l10n),
            isFavorite: plan.isFavorite,
            onToggleFavorite: () => provider.toggleFavorite(plan.id),
            onToggle: () => provider.togglePlanActive(plan),
            onTap: () => _openForm(context, provider, plan: plan),
            onDelete: () => _deletePlan(context, provider, plan),
          ),
        );
      },
    );
  }

  String _planSchedule(Medication plan, AppLocalizations l10n) {
    final days = plan.scheduleWeekdays.isEmpty
        ? l10n.medicationEveryDay
        : (plan.scheduleWeekdays.toList()..sort())
              .map(
                (day) => DateFormat.E(
                  l10n.localeName,
                ).format(DateTime(2024, 1, day)),
              )
              .join(', ');
    return '$days · ${plan.scheduleTimes.join(', ')}';
  }

  Future<bool> _confirmDelete(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: colors.card,
            title: Text(title),
            content: Text(message),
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
        ) ??
        false;
  }

  Future<void> _deletePlan(
    BuildContext context,
    MedicationsProvider provider,
    Medication plan,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirmDelete(
      context,
      title: l10n.medicationDeletePlanTitle,
      message: l10n.medicationDeletePlanMessage(plan.name),
    );
    if (!confirmed || !context.mounted) return;
    final deleted = await provider.deletePlan(plan.id);
    if (deleted && context.mounted) {
      showSuccessNotification(l10n.medicationsDeleted);
    }
  }

  Future<void> _pickDay(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(
        () => _selectedDay = DateTime(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _openForm(
    BuildContext context,
    MedicationsProvider provider, {
    Medication? item,
    Medication? plan,
  }) async {
    if (plan != null || (_view == _MedView.plans && item == null)) {
      await _openPlanForm(context, provider, plan: plan);
      return;
    }
    HapticHelper.selection();
    final result = await MedicationFormSheet.show(
      context,
      item: item,
      initialDay: _selectedDay,
    );
    if (result == null || !context.mounted) return;
    if (item == null) {
      await provider.addIntake(
        name: result.name,
        kind: result.kind,
        dose: result.dose,
        method: result.method,
        takenAt: result.takenAt,
        notes: result.notes,
      );
    } else {
      await provider.updateIntake(
        item.copyWith(
          name: result.name,
          kind: result.kind,
          dose: result.dose,
          method: result.method,
          takenAt: result.takenAt,
          notes: result.notes,
        ),
      );
    }
  }

  Future<void> _openPlanForm(
    BuildContext context,
    MedicationsProvider provider, {
    Medication? plan,
  }) async {
    HapticHelper.selection();
    final result = await MedicationPlanFormSheet.show(context, plan: plan);
    if (result == null || !context.mounted) return;
    if (plan == null) {
      await provider.addPlan(
        name: result.name,
        kind: result.kind,
        dose: result.dose,
        method: result.method,
        times: result.times,
        weekdays: result.weekdays,
        notes: result.notes,
        active: result.active,
      );
    } else {
      await provider.updatePlan(
        plan.copyWith(
          name: result.name,
          kind: result.kind,
          dose: result.dose,
          method: result.method,
          scheduleTimes: result.times,
          scheduleWeekdays: result.weekdays,
          notes: result.notes,
          planActive: result.active,
        ),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    MedicationsProvider provider,
    Medication item,
  ) async {
    final l10n = AppLocalizations.of(context);
    HapticHelper.medium();
    final confirmed = await _confirmDelete(
      context,
      title: l10n.medicationsDeleteTitle,
      message: l10n.medicationsDeleteMessage(item.name),
    );
    if (!confirmed || !context.mounted) return;
    final deleted = await provider.deleteIntake(item.id);
    if (deleted && context.mounted) {
      showSuccessNotification(l10n.medicationsDeleted);
    }
  }

  static bool _isToday(DateTime day) {
    final now = DateTime.now();
    return _sameDay(day, now);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _IntakeCard extends StatelessWidget {
  final Medication entry;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _IntakeCard({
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
    final (icon, color) = switch (entry.kind) {
      MedicationKind.medication => (Icons.medication_rounded, colors.green),
      MedicationKind.supplement => (Icons.eco_rounded, colors.orange),
      MedicationKind.other => (Icons.science_rounded, colors.blue),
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
                            entry.name,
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
                          FormatPrefs.formatTime(entry.takenAt),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.readableText(colors.green),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (entry.dose.isNotEmpty)
                          _MiniBadge(label: entry.dose, color: color),
                        _MiniBadge(
                          label: _methodLabel(l10n, entry.method),
                          color: colors.textSecondary,
                        ),
                      ],
                    ),
                    if (entry.notes.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        entry.notes,
                        maxLines: 2,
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

  static String _methodLabel(AppLocalizations l10n, MedicationMethod method) {
    return switch (method) {
      MedicationMethod.oral => l10n.medicationMethodOral,
      MedicationMethod.injection => l10n.medicationMethodInjection,
      MedicationMethod.topical => l10n.medicationMethodTopical,
      MedicationMethod.inhaled => l10n.medicationMethodInhaled,
      MedicationMethod.other => l10n.medicationMethodOther,
    };
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class MedicationFormResult {
  final String name;
  final MedicationKind kind;
  final String dose;
  final MedicationMethod method;
  final DateTime takenAt;
  final String notes;

  const MedicationFormResult({
    required this.name,
    required this.kind,
    required this.dose,
    required this.method,
    required this.takenAt,
    required this.notes,
  });
}

class MedicationFormSheet extends StatefulWidget {
  final Medication? item;
  final DateTime initialDay;

  const MedicationFormSheet({super.key, this.item, required this.initialDay});

  static Future<MedicationFormResult?> show(
    BuildContext context, {
    Medication? item,
    required DateTime initialDay,
  }) {
    return showModalBottomSheet<MedicationFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MedicationFormSheet(item: item, initialDay: initialDay),
    );
  }

  @override
  State<MedicationFormSheet> createState() => _MedicationFormSheetState();
}

class _MedicationFormSheetState extends State<MedicationFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _doseController;
  late final TextEditingController _notesController;
  late MedicationKind _kind;
  late MedicationMethod _method;
  late DateTime _takenAt;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    final now = DateTime.now();
    _nameController = TextEditingController(text: item?.name ?? '');
    _doseController = TextEditingController(text: item?.dose ?? '');
    _notesController = TextEditingController(text: item?.notes ?? '');
    _kind = item?.kind ?? MedicationKind.medication;
    _method = item?.method ?? MedicationMethod.oral;
    _takenAt =
        item?.takenAt ??
        DateTime(
          widget.initialDay.year,
          widget.initialDay.month,
          widget.initialDay.day,
          now.hour,
          now.minute,
        );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      MedicationFormResult(
        name: _nameController.text.trim(),
        kind: _kind,
        dose: _doseController.text.trim(),
        method: _method,
        takenAt: _takenAt,
        notes: _notesController.text.trim(),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _takenAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _takenAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _takenAt.hour,
        _takenAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_takenAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _takenAt = DateTime(
        _takenAt.year,
        _takenAt.month,
        _takenAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MedicationFormScaffold(
      formKey: _formKey,
      children: [
        MedicationFormHeader(
          icon: Icons.medication_rounded,
          title: widget.item == null ? l10n.medicationAdd : l10n.edit,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 16),
        MedicationNameField(
          controller: _nameController,
          label: l10n.nameLabel,
          requiredMessage: l10n.titleRequired,
          autofocus: widget.item == null,
        ),
        const SizedBox(height: 14),
        MedicationKindChips(
          selected: _kind,
          onChanged: (value) => setState(() => _kind = value),
        ),
        const SizedBox(height: 14),
        MedicationDoseField(controller: _doseController),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _PickerField(
                label: l10n.medicationDate,
                value: FormatPrefs.formatDate(_takenAt),
                icon: Icons.calendar_today_outlined,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PickerField(
                label: l10n.medicationTime,
                value: FormatPrefs.formatTime(_takenAt),
                icon: Icons.access_time_rounded,
                onTap: _pickTime,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        MedicationMethodChips(
          selected: _method,
          onChanged: (value) => setState(() => _method = value),
        ),
        const SizedBox(height: 14),
        MedicationNotesField(controller: _notesController),
        const SizedBox(height: 20),
        MedicationFormActions(
          onCancel: () => Navigator.pop(context),
          onSave: _submit,
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Medication plan;
  final String schedule;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _PlanCard({
    required this.plan,
    required this.schedule,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final color = plan.planActive ? colors.green : colors.textTertiary;
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule_rounded, size: 20, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      schedule,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      plan.planActive
                          ? l10n.medicationPlanActive
                          : l10n.medicationPlanInactive,
                      style: TextStyle(fontSize: 10.5, color: color),
                    ),
                  ],
                ),
              ),
              Switch(value: plan.planActive, onChanged: (_) => onToggle()),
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

class MedicationPlanFormResult {
  final String name;
  final MedicationKind kind;
  final String dose;
  final MedicationMethod method;
  final List<String> times;
  final List<int> weekdays;
  final String notes;
  final bool active;

  const MedicationPlanFormResult({
    required this.name,
    required this.kind,
    required this.dose,
    required this.method,
    required this.times,
    required this.weekdays,
    required this.notes,
    required this.active,
  });
}

class MedicationPlanFormSheet extends StatefulWidget {
  final Medication? plan;

  const MedicationPlanFormSheet({super.key, this.plan});

  static Future<MedicationPlanFormResult?> show(
    BuildContext context, {
    Medication? plan,
  }) {
    return showModalBottomSheet<MedicationPlanFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MedicationPlanFormSheet(plan: plan),
    );
  }

  @override
  State<MedicationPlanFormSheet> createState() =>
      _MedicationPlanFormSheetState();
}

class _MedicationPlanFormSheetState extends State<MedicationPlanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _doseController;
  late final TextEditingController _notesController;
  late MedicationKind _kind;
  late MedicationMethod _method;
  late List<String> _times;
  late Set<int> _weekdays;
  late bool _active;
  bool _timesError = false;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _nameController = TextEditingController(text: plan?.name ?? '');
    _doseController = TextEditingController(text: plan?.dose ?? '');
    _notesController = TextEditingController(text: plan?.notes ?? '');
    _kind = plan?.kind ?? MedicationKind.medication;
    _method = plan?.method ?? MedicationMethod.oral;
    _times = List<String>.from(plan?.scheduleTimes ?? const []);
    _weekdays = Set<int>.from(plan?.scheduleWeekdays ?? const []);
    _active = plan?.planActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null || !mounted) return;
    final time =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (!_times.contains(time)) _times.add(time);
      _times.sort();
      _timesError = false;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_times.isEmpty) {
      setState(() => _timesError = true);
      return;
    }
    Navigator.pop(
      context,
      MedicationPlanFormResult(
        name: _nameController.text.trim(),
        kind: _kind,
        dose: _doseController.text.trim(),
        method: _method,
        times: List<String>.from(_times),
        weekdays: _weekdays.toList()..sort(),
        notes: _notesController.text.trim(),
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return MedicationFormScaffold(
      formKey: _formKey,
      children: [
        MedicationFormHeader(
          icon: Icons.schedule_rounded,
          title: widget.plan == null ? l10n.medicationPlanAdd : l10n.edit,
          onClose: () => Navigator.pop(context),
        ),
        const SizedBox(height: 16),
        MedicationNameField(
          controller: _nameController,
          label: l10n.medicationName,
          requiredMessage: l10n.titleRequired,
          autofocus: widget.plan == null,
        ),
        const SizedBox(height: 14),
        MedicationKindChips(
          selected: _kind,
          onChanged: (value) => setState(() => _kind = value),
        ),
        const SizedBox(height: 14),
        MedicationDoseField(controller: _doseController),
        const SizedBox(height: 14),
        MedicationMethodChips(
          selected: _method,
          onChanged: (value) => setState(() => _method = value),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.medicationPlanTimes,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _addTime,
              icon: const Icon(Icons.add_alarm_rounded, size: 16),
              label: Text(l10n.medicationAddTime),
            ),
          ],
        ),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final time in _times)
              InputChip(
                label: Text(time),
                onDeleted: () => setState(() => _times.remove(time)),
              ),
          ],
        ),
        if (_timesError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 14, color: colors.red),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.medicationPlanNoTimes,
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Text(
          l10n.medicationPlanWeekdays,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: Text(l10n.medicationEveryDay),
              selected: _weekdays.isEmpty,
              onSelected: (_) => setState(() => _weekdays.clear()),
            ),
            for (var day = DateTime.monday; day <= DateTime.sunday; day++)
              FilterChip(
                label: Text(
                  DateFormat.E(l10n.localeName).format(DateTime(2024, 1, day)),
                ),
                selected: _weekdays.contains(day),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _weekdays.add(day);
                  } else {
                    _weekdays.remove(day);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            l10n.medicationPlanActive,
            style: TextStyle(fontSize: 14, color: colors.textPrimary),
          ),
          value: _active,
          onChanged: (value) => setState(() => _active = value),
        ),
        const SizedBox(height: 10),
        MedicationNotesField(controller: _notesController),
        const SizedBox(height: 20),
        MedicationFormActions(
          onCancel: () => Navigator.pop(context),
          onSave: _submit,
        ),
      ],
    );
  }
}

class _PickerField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          suffixIcon: Icon(icon, size: 18, color: colors.textTertiary),
        ),
        child: Text(value),
      ),
    );
  }
}

class _DayStepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _DayStepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      icon: Icon(icon, size: 20, color: colors.textTertiary),
    );
  }
}

/// One scheduled dose as a compact, tappable chip. The old checkbox rows grew
/// with every plan until the header took most of the day view.
class _DoseChip extends StatelessWidget {
  final ScheduledMedicationDose dose;
  final VoidCallback onTap;

  const _DoseChip({required this.dose, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final taken = dose.taken;
    final tint = taken ? colors.green : colors.accent;
    final name = dose.plan.dose.isEmpty
        ? dose.plan.name
        : '${dose.plan.name} · ${dose.plan.dose}';
    return Semantics(
      button: true,
      checked: taken,
      label: '${dose.time} $name',
      child: Material(
        color: tint.withValues(alpha: taken ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: () {
            HapticHelper.selection();
            onTap();
          },
          borderRadius: BorderRadius.circular(9),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: tint.withValues(alpha: taken ? 0.4 : 0.22),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  taken
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 15,
                  color: taken ? colors.green : colors.textTertiary,
                ),
                const SizedBox(width: 5),
                Text(
                  dose.time,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
