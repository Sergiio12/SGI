// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/books_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/trash_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/time_ago.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/search_field.dart';
import '../../widgets/safe_area_scaffold.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/skeleton_card.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  TrashItemType? _typeFilter;
  bool _showSearch = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _searchDebounce;

  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() => _searchQuery = _searchController.text.toLowerCase());
      }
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

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  String _dateGroupLabel(TrashDateGroup group, AppLocalizations l10n) {
    switch (group) {
      case TrashDateGroup.today:
        return l10n.today;
      case TrashDateGroup.yesterday:
        return l10n.yesterday;
      case TrashDateGroup.thisWeek:
        return l10n.thisWeek;
      case TrashDateGroup.thisMonth:
        return l10n.thisMonth;
      case TrashDateGroup.older:
        return l10n.older;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Consumer<TrashProvider>(
      builder: (context, trash, _) {
        if (!trash.isLoaded) {
          // Same states as every other list in the app: a skeleton while the
          // documents are being read, and a retry when reading failed instead
          // of a spinner that never resolves.
          if (trash.loadFailed) {
            return LoadErrorScreen(
              onRetry: () => context.read<TrashProvider>().loadTrash(),
            );
          }
          return const SafeAreaScaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SkeletonList(itemHeight: 76),
            ),
          );
        }

        final filtered = trash.sortedItems(
          typeFilter: _typeFilter,
          searchQuery: _searchQuery,
        );

        final allSelected =
            filtered.isNotEmpty &&
            filtered.every((item) => _selectedIds.contains(item.id));
        return SafeAreaScaffold(
          extendBody: false,
          resizeToAvoidBottomInset: false,
          appBar: _buildAppBar(context, trash, l10n),
          body: SelectionScaffold(
            count: _selectedIds.length,
            onClear: _exitSelectionMode,
            allSelected: allSelected,
            onSelectAll: () => _toggleSelectAll(filtered),
            actions: [
              SelectionAction(
                icon: Icons.restore_outlined,
                label: l10n.restore,
                color: BrainColors.of(context).green,
                onPressed: () => _batchRestore(context, trash, filtered),
              ),
              SelectionAction(
                icon: Icons.delete_forever_outlined,
                label: l10n.delete,
                color: BrainColors.of(context).red,
                onPressed: () =>
                    _batchPermanentDelete(context, trash, filtered),
              ),
            ],
            child: Column(
              children: [
                if (trash.totalItems > 0) _StatsBar(trash: trash),
                if (trash.totalItems > 0)
                  _TypeFilterBar(
                    trash: trash,
                    selectedType: _typeFilter,
                    onChanged: (t) => setState(() => _typeFilter = t),
                  ),
                if (_showSearch)
                  _SearchBar(
                    controller: _searchController,
                    onClear: () {
                      _searchDebounce?.cancel();
                      setState(() => _searchQuery = '');
                    },
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? _buildEmptyState(context, trash, l10n)
                      : _buildList(context, trash, filtered, l10n),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _typeFilter = null;
      _searchQuery = '';
    });
  }

  void _toggleSearch() {
    if (!_showSearch) {
      setState(() => _showSearch = true);
      return;
    }
    // Closing the search bar must also drop its filter: hiding the bar while
    // the query kept filtering the list left the user with hidden results.
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {
      _searchQuery = '';
      _showSearch = false;
    });
  }

  void _toggleSelectAll(List<TrashBundle> items) {
    setState(() {
      final all =
          items.isNotEmpty &&
          items.every((item) => _selectedIds.contains(item.id));
      if (all) {
        _selectedIds.clear();
        _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(items.map((item) => item.id));
      }
    });
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    TrashProvider trash,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    return AppBar(
      title: Row(
        children: [
          Icon(Icons.delete_outline_rounded, size: 20, color: colors.red),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.trash,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (trash.totalItems > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${trash.totalItems}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (trash.totalItems > 0) ...[
          IconButton(
            icon: Icon(
              _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
              size: 20,
              color: _showSearch ? colors.accentText : colors.textSecondary,
            ),
            onPressed: _toggleSearch,
            tooltip: l10n.search,
          ),
          IconButton(
            icon: Icon(
              Icons.delete_sweep_outlined,
              size: 20,
              color: colors.red,
            ),
            tooltip: l10n.emptyTrash,
            onPressed: trash.totalItems > 0
                ? () => _confirmEmptyTrash(context, trash)
                : null,
          ),
        ],
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    TrashProvider trash,
    AppLocalizations l10n,
  ) {
    final hasActiveFilter = _typeFilter != null || _searchQuery.isNotEmpty;
    if (hasActiveFilter) {
      return AppSearchEmptyState(
        icon: Icons.search_off_rounded,
        title: _searchQuery.isNotEmpty
            ? l10n.noResultsForQuery(_searchQuery)
            : l10n.noItemsOfType,
        message: l10n.financeNoResultsMsg,
        actionLabel: l10n.clearFilters,
        onAction: _clearFilters,
      );
    }
    return AppSearchEmptyState(
      icon: Icons.delete_outline_rounded,
      title: l10n.emptyState,
      message: l10n.trashEmptySubtitle,
    );
  }

  Widget _buildList(
    BuildContext context,
    TrashProvider trash,
    List<TrashBundle> items,
    AppLocalizations l10n,
  ) {
    if (_typeFilter != null || _searchQuery.isNotEmpty) {
      return PaginatedListView<TrashBundle>(
        items: items,
        onRefresh: () => trash.reload(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemBuilder: (context, item) => _TrashItemCard(
          bundle: item,
          isSelected: _selectedIds.contains(item.id),
          selectionMode: _selectionMode,
          onTap: _selectionMode ? () => _toggleSelection(item.id) : null,
          onLongPress: _selectionMode
              ? null
              : () {
                  HapticHelper.medium();
                  setState(() {
                    _selectionMode = true;
                    _selectedIds.add(item.id);
                  });
                },
          onRestore: () => _restoreItem(context, trash, item),
          onPermanentDelete: () => _permanentDeleteItem(context, trash, item),
        ),
      );
    }

    final grouped = trash.groupedItems;
    final nonEmptyGroups = grouped.entries
        .where((e) => e.value.isNotEmpty)
        .toList();

    return PaginatedListView<MapEntry<TrashDateGroup, List<TrashBundle>>>(
      items: nonEmptyGroups,
      onRefresh: () => trash.reload(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemBuilder: (context, group) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDateGroupHeader(group.key, group.value.length, l10n, context),
          ...group.value.map(
            (item) => _TrashItemCard(
              bundle: item,
              isSelected: _selectedIds.contains(item.id),
              selectionMode: _selectionMode,
              onTap: _selectionMode ? () => _toggleSelection(item.id) : null,
              onLongPress: _selectionMode
                  ? null
                  : () {
                      HapticHelper.medium();
                      setState(() {
                        _selectionMode = true;
                        _selectedIds.add(item.id);
                      });
                    },
              onRestore: () => _restoreItem(context, trash, item),
              onPermanentDelete: () =>
                  _permanentDeleteItem(context, trash, item),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateGroupHeader(
    TrashDateGroup group,
    int count,
    AppLocalizations l10n,
    BuildContext context,
  ) {
    final colors = BrainColors.of(context);
    final icon = switch (group) {
      TrashDateGroup.today => Icons.today_rounded,
      TrashDateGroup.yesterday => Icons.history_rounded,
      TrashDateGroup.thisWeek => Icons.date_range_rounded,
      TrashDateGroup.thisMonth => Icons.calendar_month_rounded,
      TrashDateGroup.older => Icons.archive_rounded,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: colors.textTertiary),
          const SizedBox(width: 6),
          Text(
            _dateGroupLabel(group, l10n).toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: colors.textTertiary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: colors.textTertiary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _restoreBundle(BuildContext context, TrashBundle bundle) {
    switch (bundle.type) {
      case TrashItemType.task:
        return context.read<TasksProvider>().restoreTask(bundle.id);
      case TrashItemType.project:
        return context.read<ProjectsProvider>().restoreProject(bundle.id);
      case TrashItemType.note:
        return context.read<NotesProvider>().restoreNote(bundle.id);
      case TrashItemType.goal:
        return context.read<GoalsProvider>().restoreGoal(bundle.id);
      case TrashItemType.finance:
        return context.read<FinanceProvider>().restoreTransaction(
          bundle.financeTransaction!,
        );
      case TrashItemType.book:
        return context.read<BooksProvider>().restoreItem(bundle.book!);
      case TrashItemType.media:
        return context.read<MediaProvider>().restoreItem(bundle.mediaItem!);
      case TrashItemType.game:
        return context.read<GameProvider>().restoreItem(bundle.gameItem!);
      case TrashItemType.diary:
        return context.read<DiaryProvider>().restoreEntry(bundle.diaryEntry!);
    }
  }

  Future<bool> _permanentDeleteBundle(
    BuildContext context,
    TrashBundle bundle,
  ) {
    switch (bundle.type) {
      case TrashItemType.task:
        return context.read<TasksProvider>().permanentDeleteTask(bundle.id);
      case TrashItemType.project:
        return context.read<ProjectsProvider>().permanentDeleteProject(
          bundle.id,
        );
      case TrashItemType.note:
        return context.read<NotesProvider>().permanentDeleteNote(bundle.id);
      case TrashItemType.goal:
        return context.read<GoalsProvider>().permanentDeleteGoal(bundle.id);
      case TrashItemType.finance:
        return context.read<FinanceProvider>().permanentDeleteTransaction(
          bundle.id,
        );
      case TrashItemType.book:
        return context.read<BooksProvider>().permanentDeleteItem(bundle.id);
      case TrashItemType.media:
        return context.read<MediaProvider>().permanentDeleteItem(bundle.id);
      case TrashItemType.game:
        return context.read<GameProvider>().permanentDeleteItem(bundle.id);
      case TrashItemType.diary:
        return context.read<DiaryProvider>().permanentDeleteEntry(bundle.id);
    }
  }

  Future<bool> _restoreItem(
    BuildContext context,
    TrashProvider trash,
    TrashBundle bundle,
  ) async {
    final l10n = AppLocalizations.of(context);
    HapticHelper.light();
    final restored = await _restoreBundle(context, bundle);
    if (!context.mounted) return false;
    await trash.reload();
    if (!context.mounted) return restored;
    if (restored) {
      // Undo puts the item back in the trash (soft delete). It must capture
      // the provider now: the toast outlives this screen.
      final trashAgain = _trashAgainAction(context, bundle);
      showSuccessNotification(
        l10n.restoredItem(bundle.title),
        actionLabel: l10n.undo,
        onAction: () => unawaited(_trashAgain(trash, trashAgain)),
      );
    }
    return restored;
  }

  Future<bool> Function() _trashAgainAction(
    BuildContext context,
    TrashBundle bundle,
  ) {
    switch (bundle.type) {
      case TrashItemType.task:
        final provider = context.read<TasksProvider>();
        return () => provider.deleteTask(bundle.id);
      case TrashItemType.project:
        final provider = context.read<ProjectsProvider>();
        return () => provider.deleteProject(bundle.id);
      case TrashItemType.note:
        final provider = context.read<NotesProvider>();
        return () => provider.deleteNote(bundle.id);
      case TrashItemType.goal:
        final provider = context.read<GoalsProvider>();
        return () => provider.deleteGoal(bundle.id);
      case TrashItemType.finance:
        final provider = context.read<FinanceProvider>();
        return () => provider.deleteTransaction(bundle.id);
      case TrashItemType.book:
        final provider = context.read<BooksProvider>();
        return () => provider.deleteItem(bundle.id);
      case TrashItemType.media:
        final provider = context.read<MediaProvider>();
        return () => provider.deleteItem(bundle.id);
      case TrashItemType.game:
        final provider = context.read<GameProvider>();
        return () => provider.deleteItem(bundle.id);
      case TrashItemType.diary:
        final provider = context.read<DiaryProvider>();
        return () => provider.deleteEntry(bundle.id);
    }
  }

  Future<void> _trashAgain(
    TrashProvider trash,
    Future<bool> Function() deleteAgain,
  ) async {
    if (await deleteAgain()) {
      await trash.reload();
    }
  }

  Future<bool> _permanentDeleteItem(
    BuildContext context,
    TrashProvider trash,
    TrashBundle bundle,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.card,
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 22, color: colors.red),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.deletePermanently,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            l10n.permanentDeleteConfirmOne(bundle.title),
            style: TextStyle(
              fontSize: 14,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                l10n.cancel,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.red,
                foregroundColor: BrainColors.readableOn(colors.red),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                l10n.delete,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return false;

    HapticHelper.medium();
    final deleted = await _permanentDeleteBundle(context, bundle);
    if (!deleted || !context.mounted) return false;
    await trash.reload();
    if (!context.mounted) return false;
    showSuccessNotification(l10n.permanentlyDeletedItemsCount(1));
    return true;
  }

  Future<void> _batchRestore(
    BuildContext context,
    TrashProvider trash,
    List<TrashBundle> items,
  ) async {
    final l10n = AppLocalizations.of(context);
    final toRestore = items
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    final restoredItems = <TrashBundle>[];
    for (final bundle in toRestore) {
      if (await _restoreBundle(context, bundle)) {
        restoredItems.add(bundle);
      }
    }
    if (!context.mounted) return;
    _exitSelectionMode();
    await trash.reload();
    if (restoredItems.length == 1) {
      showSuccessNotification(l10n.restoredItem(restoredItems.single.title));
    } else if (restoredItems.length > 1) {
      showSuccessNotification(l10n.restoredItemsCount(restoredItems.length));
    }
  }

  Future<void> _batchPermanentDelete(
    BuildContext context,
    TrashProvider trash,
    List<TrashBundle> items,
  ) async {
    final l10n = AppLocalizations.of(context);
    final toDelete = items.where((i) => _selectedIds.contains(i.id)).toList();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.card,
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 22, color: colors.red),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.deleteItemsCount(toDelete.length),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            l10n.deleteItemsConfirm(toDelete.length),
            style: TextStyle(
              fontSize: 14,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                l10n.cancel,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.red,
                foregroundColor: BrainColors.readableOn(colors.red),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                l10n.deleteAllConfirm,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    HapticHelper.medium();
    var deletedCount = 0;
    var failedCount = 0;
    for (final bundle in toDelete) {
      if (await _permanentDeleteBundle(context, bundle)) {
        deletedCount++;
      } else {
        failedCount++;
      }
    }
    if (!context.mounted) return;
    _exitSelectionMode();
    await trash.reload();
    if (!context.mounted) return;
    if (deletedCount > 0) {
      showSuccessNotification(l10n.permanentlyDeletedItemsCount(deletedCount));
    }
    if (failedCount > 0) {
      showErrorDialog(l10n.permanentDeleteFailuresCount(failedCount));
    }
  }

  Future<void> _confirmEmptyTrash(
    BuildContext context,
    TrashProvider trash,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.card,
          title: Row(
            children: [
              Icon(Icons.delete_sweep_rounded, size: 22, color: colors.red),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.emptyTrash,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.emptyTrashCount(trash.totalItems),
                style: TextStyle(
                  fontSize: 14,
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              _EmptyTrashRow(
                icon: Icons.checklist_rounded,
                label: l10n.tasks,
                count: trash.countTasks,
                color: const Color(0xFFF59E0B),
              ),
              const SizedBox(height: 6),
              _EmptyTrashRow(
                icon: Icons.folder_open_outlined,
                label: l10n.projects,
                count: trash.countProjects,
                color: const Color(0xFF3B82F6),
              ),
              const SizedBox(height: 6),
              _EmptyTrashRow(
                icon: Icons.sticky_note_2_outlined,
                label: l10n.notes,
                count: trash.countNotes,
                color: const Color(0xFF10B981),
              ),
              const SizedBox(height: 6),
              _EmptyTrashRow(
                icon: Icons.track_changes_outlined,
                label: l10n.goals,
                count: trash.countGoals,
                color: const Color(0xFF8B5CF6),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                l10n.cancel,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.red,
                foregroundColor: BrainColors.readableOn(colors.red),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                l10n.emptyTrash,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      HapticHelper.heavy();
      await trash.emptyAll();
    }
  }
}

// ─── STATS BAR ─────────────────────────────────────────────────────

class _StatsBar extends StatelessWidget {
  final TrashProvider trash;

  const _StatsBar({required this.trash});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.red.withValues(alpha: 0.08), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.red.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.delete_outline_rounded,
            size: 16,
            color: colors.readableText(colors.red),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 2,
              children: [
                Text(
                  '${trash.totalItems} ${trash.totalItems == 1 ? l10n.trashItemSingular : l10n.trashItemPlural}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  l10n.autoDeleteHint,
                  style: TextStyle(fontSize: 10, color: colors.textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── TYPE FILTER BAR ───────────────────────────────────────────────

class _TypeFilterBar extends StatelessWidget {
  final TrashProvider trash;
  final TrashItemType? selectedType;
  final ValueChanged<TrashItemType?> onChanged;

  const _TypeFilterBar({
    required this.trash,
    required this.selectedType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip(
              context,
              l10n.allItems,
              null,
              trash.totalItems,
              colors.accent,
            ),
            const SizedBox(width: 6),
            if (trash.countTasks > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.tasks,
                  TrashItemType.task,
                  trash.countTasks,
                  const Color(0xFFF59E0B),
                ),
              ),
            if (trash.countNotes > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.notes,
                  TrashItemType.note,
                  trash.countNotes,
                  const Color(0xFF10B981),
                ),
              ),
            if (trash.countProjects > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.projects,
                  TrashItemType.project,
                  trash.countProjects,
                  const Color(0xFF3B82F6),
                ),
              ),
            if (trash.countGoals > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.goals,
                  TrashItemType.goal,
                  trash.countGoals,
                  const Color(0xFF8B5CF6),
                ),
              ),
            if (trash.countFinance > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.navFinance,
                  TrashItemType.finance,
                  trash.countFinance,
                  const Color(0xFFEF4444),
                ),
              ),
            if (trash.countBooks > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.navBooks,
                  TrashItemType.book,
                  trash.countBooks,
                  const Color(0xFF0EA5E9),
                ),
              ),
            if (trash.countMedia > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.navMedia,
                  TrashItemType.media,
                  trash.countMedia,
                  const Color(0xFFEC4899),
                ),
              ),
            if (trash.countGames > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _buildFilterChip(
                  context,
                  l10n.navGames,
                  TrashItemType.game,
                  trash.countGames,
                  const Color(0xFF8B5CF6),
                ),
              ),
            if (trash.countDiary > 0)
              _buildFilterChip(
                context,
                l10n.diary,
                TrashItemType.diary,
                trash.countDiary,
                const Color(0xFF06B6D4),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    String label,
    TrashItemType? type,
    int count,
    Color color,
  ) {
    final colors = BrainColors.of(context);
    final isSelected = selectedType == type;
    final foreground = colors.readableText(color);
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onChanged(isSelected ? null : type),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? color.withValues(alpha: 0.4)
                  : colors.border.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? foreground : colors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: (isSelected ? color : colors.textTertiary).withValues(
                    alpha: 0.15,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? foreground : colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── SEARCH BAR ─────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onClear;

  const _SearchBar({required this.controller, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: AppSearchField(
        controller: controller,
        hintText: l10n.searchTrashHint,
        autofocus: true,
        // The controller listener already debounces every edit.
        onChanged: (_) {},
        onCleared: onClear,
      ),
    );
  }
}

// ─── TRASH ITEM CARD ──────────────────────────────────────────────

class _TrashItemCard extends StatelessWidget {
  final TrashBundle bundle;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Future<bool> Function() onRestore;
  final Future<bool> Function() onPermanentDelete;

  const _TrashItemCard({
    required this.bundle,
    required this.isSelected,
    required this.selectionMode,
    this.onTap,
    this.onLongPress,
    required this.onRestore,
    required this.onPermanentDelete,
  });

  String _typeLabel(BuildContext context) {
    switch (bundle.type) {
      case TrashItemType.task:
        return AppLocalizations.of(context).task;
      case TrashItemType.project:
        return AppLocalizations.of(context).project;
      case TrashItemType.note:
        return AppLocalizations.of(context).note;
      case TrashItemType.goal:
        return AppLocalizations.of(context).goal;
      case TrashItemType.finance:
        return AppLocalizations.of(context).navFinance;
      case TrashItemType.book:
        return AppLocalizations.of(context).navBooks;
      case TrashItemType.media:
        return AppLocalizations.of(context).navMedia;
      case TrashItemType.game:
        return AppLocalizations.of(context).navGames;
      case TrashItemType.diary:
        return AppLocalizations.of(context).diary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final daysSinceDeletion = DateTime.now()
        .difference(bundle.deletedAt)
        .inDays;
    final showExpiryWarning = daysSinceDeletion >= 25;

    return Dismissible(
      key: ValueKey('trash_${bundle.id}'),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          return await onPermanentDelete();
        } else {
          HapticHelper.light();
          return onRestore();
        }
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: colors.green.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(Icons.restore_outlined, color: colors.green, size: 24),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: colors.red.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(Icons.delete_forever_outlined, color: colors.red, size: 24),
      ),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          decoration: BoxDecoration(
            color: isSelected
                ? bundle.color.withValues(alpha: 0.08)
                : colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? bundle.color.withValues(alpha: 0.3)
                  : colors.border.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              if (selectionMode) ...[
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? bundle.color : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isSelected ? bundle.color : colors.textTertiary,
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          size: 13,
                          color: BrainColors.readableOn(bundle.color),
                        )
                      : null,
                ),
              ],
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      bundle.color.withValues(alpha: 0.2),
                      bundle.color.withValues(alpha: 0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  bundle.icon,
                  size: 20,
                  color: colors.readableText(bundle.color),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bundle.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          _typeLabel(context),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.readableText(bundle.color),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            color: colors.textTertiary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            timeAgo(bundle.deletedAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (showExpiryWarning)
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: colors.red.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    daysUntilExpiry(bundle.deletedAt),
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              if (!selectionMode) ...[
                IconButton(
                  icon: Icon(
                    Icons.restore_outlined,
                    size: 18,
                    color: colors.green,
                  ),
                  tooltip: l10n.restore,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onRestore(),
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_forever_outlined,
                    size: 18,
                    color: colors.red.withValues(alpha: 0.7),
                  ),
                  tooltip: l10n.deletePermanently,
                  visualDensity: VisualDensity.compact,
                  onPressed: onPermanentDelete,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── EMPTY TRASH ROW (summary in dialog) ─────────────────────────

class _EmptyTrashRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color color;

  const _EmptyTrashRow({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: colors.textPrimary),
          ),
        ),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
