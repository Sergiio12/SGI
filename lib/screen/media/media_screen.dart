// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/media_item.dart';
import '../../providers/media_provider.dart';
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
import 'media_detail_screen.dart';
import 'media_form_sheet.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_chrome.dart';

enum _MediaSort { recent, title, rating, releaseDate }

class MediaScreen extends StatefulWidget {
  const MediaScreen({super.key});

  @override
  State<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends State<MediaScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  Set<MediaStatus> _selectedStatuses = {};
  Set<MediaType> _selectedTypes = {};
  Set<String> _selectedGenres = {};
  Set<int> _selectedRatings = {};
  bool _onlyFavorites = false;
  _MediaSort _sort = _MediaSort.recent;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    AppNavigation.registerCreationAction(
      'media',
      label: (l10n) => l10n.addMediaItem,
      action: () => _addItem(context),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<MediaProvider>().loadItems(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('media');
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

  void _toggleSelectAll(List<MediaItem> items) {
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

  Future<void> _markSelectedCompleted(MediaProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final selected = provider.items
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    var allSaved = true;
    for (final item in selected) {
      if (!await provider.updateItem(
        item.copyWith(status: MediaStatus.completed),
      )) {
        allSaved = false;
      }
    }
    if (!mounted || !allSaved) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.mediaStatusCompleted);
  }

  Future<void> _deleteSelected(MediaProvider provider) async {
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
      l10n.mediaDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final item in selected) {
          provider.restoreItem(item);
        }
      },
    );
  }

  List<MediaItem> _filtered(List<MediaItem> items) {
    final query = _query.trim().toLowerCase();
    final filtered = items.where((item) {
      if (query.isNotEmpty &&
          !item.title.toLowerCase().contains(query) &&
          !item.genres.any((genre) => genre.toLowerCase().contains(query))) {
        return false;
      }
      if (_selectedStatuses.isNotEmpty &&
          !_selectedStatuses.contains(item.status)) {
        return false;
      }
      if (_selectedTypes.isNotEmpty &&
          !_selectedTypes.contains(item.mediaType)) {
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

  int _compare(MediaItem a, MediaItem b) {
    switch (_sort) {
      case _MediaSort.recent:
        return b.createdAt.compareTo(a.createdAt);
      case _MediaSort.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _MediaSort.rating:
        final byRating = (b.personalRating ?? 0).compareTo(
          a.personalRating ?? 0,
        );
        if (byRating != 0) return byRating;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _MediaSort.releaseDate:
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
    if (_selectedTypes.isNotEmpty) count++;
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
      _selectedTypes = {};
      _selectedGenres = {};
      _selectedRatings = {};
      _onlyFavorites = false;
      _sort = _MediaSort.recent;
    });
  }

  Future<void> _showFilters(MediaProvider provider) async {
    final genres = provider.items.expand((item) => item.genres).toSet().toList()
      ..sort();
    final selectedStatuses = _selectedStatuses.toSet();
    final selectedTypes = _selectedTypes.toSet();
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
                  for (final status in MediaStatus.values)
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
            CollectionFilterSection(
              icon: Icons.live_tv_rounded,
              title: l10n.type,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => selectedTypes.clear()),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final type in MediaType.values)
                    CollectionFilterOptionChip(
                      label: type == MediaType.movie ? l10n.movie : l10n.series,
                      color: type == MediaType.movie
                          ? colors.blue
                          : colors.purple,
                      selected: selectedTypes.contains(type),
                      onTap: () => setModalState(() {
                        if (!selectedTypes.remove(type)) {
                          selectedTypes.add(type);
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
                    selected: sort == _MediaSort.recent,
                    onTap: () => setModalState(() => sort = _MediaSort.recent),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: sort == _MediaSort.title,
                    onTap: () => setModalState(() => sort = _MediaSort.title),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.myRating,
                    color: colors.accent,
                    selected: sort == _MediaSort.rating,
                    onTap: () => setModalState(() => sort = _MediaSort.rating),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.diaryViewYear,
                    color: colors.accent,
                    selected: sort == _MediaSort.releaseDate,
                    onTap: () =>
                        setModalState(() => sort = _MediaSort.releaseDate),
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
      _selectedTypes = selectedTypes;
      _selectedGenres = selectedGenres;
      _selectedRatings = selectedRatings;
      _onlyFavorites = onlyFavorites;
      _sort = sort;
    });
  }

  String _statusLabel(MediaStatus status, AppLocalizations l10n) {
    return switch (status) {
      MediaStatus.watching => l10n.mediaStatusWatching,
      MediaStatus.completed => l10n.mediaStatusCompleted,
      MediaStatus.planToWatch => l10n.mediaStatusPlanned,
      MediaStatus.onHold => l10n.statusPaused,
      MediaStatus.dropped => l10n.mediaStatusDropped,
    };
  }

  Color _statusColor(MediaStatus status, BrainColors colors) {
    return switch (status) {
      MediaStatus.watching => colors.accent,
      MediaStatus.completed => colors.green,
      MediaStatus.planToWatch => colors.blue,
      MediaStatus.onHold => colors.orange,
      MediaStatus.dropped => colors.red,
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
    if (_selectedTypes.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.type}: ${_selectedTypes.map((type) => type == MediaType.movie ? l10n.movie : l10n.series).join(', ')}',
          onRemove: () => setState(() => _selectedTypes = {}),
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
    return Consumer<MediaProvider>(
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
              label: AppLocalizations.of(context).mediaStatusCompleted,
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
              tipScreenId: 'media',
              header: _buildHeader(context, provider),
              builder: (context, topInset) =>
                  _buildList(context, selectable, provider, topInset),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, MediaProvider provider) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchMediaHint,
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
    List<MediaItem> items,
    MediaProvider provider,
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
          icon: Icons.movie_outlined,
          title: l10n.noContent,
          message: l10n.emptyMediaSubtitle,
          actionLabel: l10n.addMediaItem,
          actionIcon: Icons.add_rounded,
          onAction: () => _addItem(context),
        ),
      );
    }

    return PaginatedGridView<MediaItem>(
      items: items,
      topInset: topInset,
      onRefresh: () => provider.loadItems(),
      itemBuilder: (context, item) {
        final type = item.mediaType == MediaType.movie
            ? l10n.movie
            : l10n.series;
        final subtitle = [
          type,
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
            imageUrl: (item.posterUrl?.isNotEmpty ?? false)
                ? item.posterUrl
                : item.backdropUrl,
            badge: _statusLabel(item.status, l10n),
            badgeColor: _statusColor(item.status, colors),
            subtitle: subtitle,
            externalRating: item.externalRating,
            stars: item.personalRating,
            fallbackIcon: Icons.movie_outlined,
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
    final result = await MediaFormSheet.show(context);
    if (result != null && context.mounted) {
      context.read<MediaProvider>().addItem(
        title: result.title,
        mediaType: result.mediaType,
        externalId: result.pageId,
        imdbId: result.imdbId,
        posterUrl: result.posterUrl,
        backdropUrl: result.backdropUrl,
        overview: result.overview,
        releaseDate: result.releaseDate,
        genres: result.genres,
        externalRating: result.rating,
        personalRating: result.personalRating,
        status: result.status,
        notes: result.notes,
        seasonCount: result.seasonCount,
        episodeCount: result.episodeCount,
      );
    }
  }

  void _openDetail(BuildContext context, MediaItem item) {
    HapticHelper.selection();
    Navigator.push(
      context,
      appChromeRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<MediaProvider>(),
          child: MediaDetailScreen(item: item),
        ),
      ),
    );
  }

  void _deleteItem(
    BuildContext context,
    MediaProvider provider,
    MediaItem item,
  ) {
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
                AppLocalizations.of(context).mediaDeleted,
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
