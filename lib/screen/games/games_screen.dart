// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/game_item.dart';
import '../../providers/game_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/library_poster_card.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/paginated_grid_view.dart';
import '../../widgets/search_field.dart';
import 'game_detail_screen.dart';
import 'game_form_sheet.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_chrome.dart';

enum _GameSort { recent, title, rating, releaseDate }

class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  Set<GameStatus> _selectedStatuses = {};
  Set<String> _selectedPlatforms = {};
  Set<String> _selectedGenres = {};
  Set<int> _selectedRatings = {};
  bool _onlyFavorites = false;
  _GameSort _sort = _GameSort.recent;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    AppNavigation.registerCreationAction(
      'games',
      label: (l10n) => l10n.addGameItem,
      action: () => _addItem(context),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<GameProvider>().loadItems(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('games');
    super.dispose();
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

  void _toggleSelectAll(List<GameItem> items) {
    setState(() {
      final all =
          items.isNotEmpty &&
          items.every((item) => _selectedIds.contains(item.id));
      if (all) {
        _selectedIds.removeAll(items.map((item) => item.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(items.map((item) => item.id));
      }
    });
  }

  Future<void> _markSelectedCompleted(GameProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final selected = provider.items
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    var allSaved = true;
    for (final item in selected) {
      if (!await provider.updateItem(
        item.copyWith(status: GameStatus.completed),
      )) {
        allSaved = false;
      }
    }
    if (!mounted || !allSaved) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.gameStatusCompleted);
  }

  Future<void> _deleteSelected(GameProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.items
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(selected.map((item) => item.id));
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.gamesDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final item in selected) {
          provider.restoreItem(item);
        }
      },
    );
  }

  List<GameItem> _filtered(List<GameItem> items) {
    final query = _query.trim().toLowerCase();
    final filtered = items.where((item) {
      if (query.isNotEmpty &&
          !item.title.toLowerCase().contains(query) &&
          !item.platforms.any((p) => p.toLowerCase().contains(query)) &&
          !item.genres.any((genre) => genre.toLowerCase().contains(query))) {
        return false;
      }
      if (_selectedStatuses.isNotEmpty &&
          !_selectedStatuses.contains(item.status)) {
        return false;
      }
      if (_selectedPlatforms.isNotEmpty &&
          !item.platforms.any(_selectedPlatforms.contains)) {
        return false;
      }
      if (_selectedGenres.isNotEmpty &&
          !item.genres.any(_selectedGenres.contains)) {
        return false;
      }
      if (_selectedRatings.isNotEmpty &&
          !_selectedRatings.contains(item.personalRating)) {
        return false;
      }
      return !_onlyFavorites || item.isFavorite;
    }).toList();
    filtered.sort(_compare);
    return filtered;
  }

  int _compare(GameItem a, GameItem b) {
    switch (_sort) {
      case _GameSort.recent:
        return b.createdAt.compareTo(a.createdAt);
      case _GameSort.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _GameSort.rating:
        final byRating = (b.personalRating ?? 0).compareTo(
          a.personalRating ?? 0,
        );
        if (byRating != 0) return byRating;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _GameSort.releaseDate:
        final aDate = a.releaseDate;
        final bDate = b.releaseDate;
        if (aDate == null && bDate == null) {
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        }
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        final byDate = bDate.compareTo(aDate);
        if (byDate != 0) return byDate;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  }

  int _activeFilterCount() {
    var count = 0;
    if (_query.trim().isNotEmpty) count++;
    if (_selectedStatuses.isNotEmpty) count++;
    if (_selectedPlatforms.isNotEmpty) count++;
    if (_selectedGenres.isNotEmpty) count++;
    if (_selectedRatings.isNotEmpty) count++;
    if (_onlyFavorites) count++;
    return count;
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _selectedStatuses = {};
      _selectedPlatforms = {};
      _selectedGenres = {};
      _selectedRatings = {};
      _onlyFavorites = false;
      _sort = _GameSort.recent;
    });
  }

  Future<void> _showFilters(GameProvider provider) async {
    final platforms =
        provider.items.expand((item) => item.platforms).toSet().toList()
          ..sort();
    final genres = provider.items.expand((item) => item.genres).toSet().toList()
      ..sort();
    final selectedStatuses = _selectedStatuses.toSet();
    final selectedPlatforms = _selectedPlatforms.toSet();
    final selectedGenres = _selectedGenres.toSet();
    final selectedRatings = _selectedRatings.toSet();
    var onlyFavorites = _onlyFavorites;
    var sort = _sort;

    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        final l10n = AppLocalizations.of(context);
        final colors = BrainColors.of(context);
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.task_alt_rounded,
              title: l10n.status,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => selectedStatuses.clear()),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final status in GameStatus.values)
                    CollectionFilterOptionChip(
                      label: _statusLabel(status, l10n),
                      color: _statusColor(status, colors),
                      selected: selectedStatuses.contains(status),
                      onTap: () => setModalState(() {
                        if (!selectedStatuses.remove(status)) {
                          selectedStatuses.add(status);
                        }
                      }),
                    ),
                ],
              ),
            ),
            if (platforms.isNotEmpty)
              CollectionFilterSection(
                icon: Icons.devices_other_rounded,
                title: l10n.gamePlatforms,
                actionLabel: l10n.all,
                onAction: () => setModalState(() => selectedPlatforms.clear()),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final platform in platforms)
                      CollectionFilterOptionChip(
                        label: platform,
                        color: colors.purple,
                        selected: selectedPlatforms.contains(platform),
                        onTap: () => setModalState(() {
                          if (!selectedPlatforms.remove(platform)) {
                            selectedPlatforms.add(platform);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            if (genres.isNotEmpty)
              CollectionFilterSection(
                icon: Icons.category_outlined,
                title: l10n.genres,
                actionLabel: l10n.all,
                onAction: () => setModalState(() => selectedGenres.clear()),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final genre in genres)
                      CollectionFilterOptionChip(
                        label: genre,
                        color: colors.accent,
                        selected: selectedGenres.contains(genre),
                        onTap: () => setModalState(() {
                          if (!selectedGenres.remove(genre)) {
                            selectedGenres.add(genre);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            CollectionFilterSection(
              icon: Icons.star_outline_rounded,
              title: l10n.myRating,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => selectedRatings.clear()),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (var rating = 1; rating <= 5; rating++)
                    CollectionFilterOptionChip(
                      label: '$rating',
                      icon: Icons.star_rounded,
                      color: colors.yellow,
                      selected: selectedRatings.contains(rating),
                      onTap: () => setModalState(() {
                        if (!selectedRatings.remove(rating)) {
                          selectedRatings.add(rating);
                        }
                      }),
                    ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.tune_rounded,
              title: l10n.extraFilters,
              child: CollectionFilterSwitch(
                title: l10n.favoritesOnly,
                value: onlyFavorites,
                onChanged: (value) =>
                    setModalState(() => onlyFavorites = value),
              ),
            ),
            CollectionFilterSection(
              icon: Icons.sort_rounded,
              title: l10n.sortBy,
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  CollectionFilterOptionChip(
                    label: l10n.sortRecent,
                    color: colors.accent,
                    selected: sort == _GameSort.recent,
                    onTap: () => setModalState(() => sort = _GameSort.recent),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: sort == _GameSort.title,
                    onTap: () => setModalState(() => sort = _GameSort.title),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.myRating,
                    color: colors.accent,
                    selected: sort == _GameSort.rating,
                    onTap: () => setModalState(() => sort = _GameSort.rating),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.diaryViewYear,
                    color: colors.accent,
                    selected: sort == _GameSort.releaseDate,
                    onTap: () =>
                        setModalState(() => sort = _GameSort.releaseDate),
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
      _selectedStatuses = selectedStatuses;
      _selectedPlatforms = selectedPlatforms;
      _selectedGenres = selectedGenres;
      _selectedRatings = selectedRatings;
      _onlyFavorites = onlyFavorites;
      _sort = sort;
    });
  }

  String _statusLabel(GameStatus status, AppLocalizations l10n) {
    return switch (status) {
      GameStatus.playing => l10n.gameStatusPlaying,
      GameStatus.completed => l10n.gameStatusCompleted,
      GameStatus.planToPlay => l10n.gameStatusPlanned,
      GameStatus.onHold => l10n.statusPaused,
      GameStatus.dropped => l10n.gameStatusDropped,
    };
  }

  Color _statusColor(GameStatus status, BrainColors colors) {
    return switch (status) {
      GameStatus.playing => colors.accent,
      GameStatus.completed => colors.green,
      GameStatus.planToPlay => colors.blue,
      GameStatus.onHold => colors.orange,
      GameStatus.dropped => colors.red,
    };
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_selectedStatuses.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.status}: ${_selectedStatuses.map((status) => _statusLabel(status, l10n)).join(', ')}',
          onRemove: () => setState(() => _selectedStatuses = {}),
        ),
      );
    }
    if (_selectedPlatforms.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.gamePlatforms}: ${(_selectedPlatforms.toList()..sort()).join(', ')}',
          onRemove: () => setState(() => _selectedPlatforms = {}),
        ),
      );
    }
    if (_selectedGenres.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.genres}: ${(_selectedGenres.toList()..sort()).join(', ')}',
          onRemove: () => setState(() => _selectedGenres = {}),
        ),
      );
    }
    if (_selectedRatings.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.myRating}: ${(_selectedRatings.toList()..sort()).join(', ')}',
          onRemove: () => setState(() => _selectedRatings = {}),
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

  @override
  Widget build(BuildContext context) {
    return Consumer<GameProvider>(
      builder: (context, provider, _) {
        final selectable = _filtered(provider.items);
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              selectable.isNotEmpty &&
              selectable.every((item) => _selectedIds.contains(item.id)),
          onSelectAll: () => _toggleSelectAll(selectable),
          actions: [
            SelectionAction(
              icon: Icons.check_circle_outline,
              label: AppLocalizations.of(context).gameStatusCompleted,
              color: BrainColors.of(context).green,
              onPressed: () => _markSelectedCompleted(provider),
            ),
            SelectionAction(
              icon: Icons.delete_outline,
              label: AppLocalizations.of(context).delete,
              color: BrainColors.of(context).red,
              onPressed: () => _deleteSelected(provider),
            ),
          ],
          child: SafeArea(
            child: CollectionTopLayout(
              tipScreenId: 'games',
              header: _buildHeader(context, provider),
              builder: (context, topInset) =>
                  _buildList(context, selectable, provider, topInset),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, GameProvider provider) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchGamesHint,
      onChanged: (value) => setState(() => _query = value),
      onCleared: () => setState(() => _query = ''),
      actions: [
        CollectionToolbarButton(
          icon: Icons.filter_alt_outlined,
          label: l10n.filter,
          isActive: _activeFilterCount() > 0,
          badgeCount: _activeFilterCount(),
          onTap: () => _showFilters(provider),
        ),
      ],
      activeFilters: _buildFilterChips(context),
      onClearFilters: _clearFilters,
      clearLabel: l10n.clear,
    );
  }

  Widget _buildList(
    BuildContext context,
    List<GameItem> items,
    GameProvider provider,
    double topInset,
  ) {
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
        child: const SkeletonList(itemCount: 4),
      );
    }
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    if (items.isEmpty) {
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
          icon: Icons.sports_esports_outlined,
          title: l10n.noContent,
          message: l10n.emptyGamesSubtitle,
          actionLabel: l10n.addGameItem,
          actionIcon: Icons.add_rounded,
          onAction: () => _addItem(context),
        ),
      );
    }

    return PaginatedGridView<GameItem>(
      items: items,
      topInset: topInset,
      onRefresh: () => provider.loadItems(),
      itemBuilder: (context, item) {
        final subtitle = [
          if (item.platforms.isNotEmpty) item.platforms.first,
          if (item.releaseDate != null) '${item.releaseDate!.year}',
        ].join(' · ');
        return SelectableCard(
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(item.id),
          onLongPress: () => _enterSelection(item.id),
          onSelect: () => _toggleSelection(item.id),
          borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
          child: LibraryPosterCard(
            title: item.title,
            imageUrl: item.coverUrl,
            badge: _statusLabel(item.status, l10n),
            badgeColor: _statusColor(item.status, colors),
            subtitle: subtitle.isEmpty ? null : subtitle,
            externalRating: item.externalRating,
            stars: item.personalRating,
            fallbackIcon: Icons.sports_esports_outlined,
            isFavorite: item.isFavorite,
            onToggleFavorite: () => provider.toggleFavorite(item.id),
            onTap: () => _openDetail(context, item),
            onDelete: () => _deleteItem(context, provider, item),
          ),
        );
      },
    );
  }

  void _addItem(BuildContext context) async {
    HapticHelper.selection();
    final result = await GameFormSheet.show(context);
    if (result != null && context.mounted) {
      context.read<GameProvider>().addItem(
        title: result.title,
        externalId: result.pageId,
        platforms: result.platforms,
        coverUrl: result.coverUrl,
        overview: result.overview,
        releaseDate: result.releaseDate,
        genres: result.genres,
        externalRating: result.rating,
        personalRating: result.personalRating,
        status: result.status,
        notes: result.notes,
      );
    }
  }

  void _openDetail(BuildContext context, GameItem item) {
    HapticHelper.selection();
    Navigator.push(
      context,
      appChromeRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<GameProvider>(),
          child: GameDetailScreen(item: item),
        ),
      ),
    );
  }

  void _deleteItem(BuildContext context, GameProvider provider, GameItem item) {
    final colors = BrainColors.of(context);
    HapticHelper.medium();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          AppLocalizations.of(context).delete,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).deleteConfirmTitle(item.title),
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () async {
              final deleted = await provider.deleteItem(item.id);
              if (!deleted || !ctx.mounted || !context.mounted) return;
              Navigator.pop(ctx);
              showSuccessNotification(
                AppLocalizations.of(context).gamesDeleted,
                actionLabel: AppLocalizations.of(context).undo,
                onAction: () => provider.restoreItem(item),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(context).delete),
          ),
        ],
      ),
    );
  }
}
