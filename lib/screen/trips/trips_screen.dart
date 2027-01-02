// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';

import '../../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/trip.dart';
import '../../providers/trips_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/format_prefs.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/paginated_grid_view.dart';
import '../../widgets/search_field.dart';
import 'trip_detail_screen.dart';
import 'trip_form_sheet.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_chrome.dart';

enum _TripSort { recent, title, rating, startDate }

@visibleForTesting
bool tripsLocationUnavailable({
  required bool serviceEnabled,
  required LocationPermission permission,
}) =>
    !serviceEnabled ||
    (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always);

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  String _query = '';
  Set<int> _selectedRatings = {};
  DateTimeRange? _startDateRange;
  bool _onlyFavorites = false;
  _TripSort _sort = _TripSort.recent;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    AppNavigation.registerCreationAction(
      'trips',
      label: (l10n) => l10n.createTrip,
      action: () => _createTrip(context),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<TripsProvider>().loadTrips(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    AppNavigation.unregisterCreationAction('trips');
    super.dispose();
  }

  List<Trip> _filteredTrips(List<Trip> trips) {
    final query = _query.trim().toLowerCase();
    final filtered = trips.where((trip) {
      if (query.isNotEmpty &&
          !trip.title.toLowerCase().contains(query) &&
          !trip.destination.toLowerCase().contains(query) &&
          !trip.notes.toLowerCase().contains(query)) {
        return false;
      }
      if (_selectedRatings.isNotEmpty &&
          !_selectedRatings.contains(trip.rating)) {
        return false;
      }
      if (!matchesCollectionDateRange(trip.startDate, _startDateRange)) {
        return false;
      }
      return !_onlyFavorites || trip.isFavorite;
    }).toList();
    filtered.sort(_compare);
    return filtered;
  }

  int _compare(Trip a, Trip b) {
    switch (_sort) {
      case _TripSort.recent:
        return b.createdAt.compareTo(a.createdAt);
      case _TripSort.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _TripSort.rating:
        final byRating = (b.rating ?? 0).compareTo(a.rating ?? 0);
        if (byRating != 0) return byRating;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _TripSort.startDate:
        final aDate = a.startDate;
        final bDate = b.startDate;
        if (aDate == null && bDate == null) {
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        }
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        final byDate = aDate.compareTo(bDate);
        if (byDate != 0) return byDate;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  }

  int _activeFilterCount() {
    var count = 0;
    if (_query.trim().isNotEmpty) count++;
    if (_selectedRatings.isNotEmpty) count++;
    if (_startDateRange != null) count++;
    if (_onlyFavorites) count++;
    return count;
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _selectedRatings = {};
      _startDateRange = null;
      _onlyFavorites = false;
      _sort = _TripSort.recent;
    });
  }

  Future<void> _showFilters() async {
    final selectedRatings = _selectedRatings.toSet();
    var startDateRange = _startDateRange;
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
              icon: Icons.event_rounded,
              title: l10n.tripStartDate,
              actionLabel: l10n.all,
              onAction: () => setModalState(() => startDateRange = null),
              child: CollectionFilterDateRange(
                range: startDateRange,
                color: colors.cyan,
                onChanged: (range) =>
                    setModalState(() => startDateRange = range),
              ),
            ),
            CollectionFilterSection(
              icon: Icons.star_outline_rounded,
              title: l10n.tripRating,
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
                    selected: sort == _TripSort.recent,
                    onTap: () => setModalState(() => sort = _TripSort.recent),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: sort == _TripSort.title,
                    onTap: () => setModalState(() => sort = _TripSort.title),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.tripRating,
                    color: colors.accent,
                    selected: sort == _TripSort.rating,
                    onTap: () => setModalState(() => sort = _TripSort.rating),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.tripStartDate,
                    color: colors.accent,
                    selected: sort == _TripSort.startDate,
                    onTap: () =>
                        setModalState(() => sort = _TripSort.startDate),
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
      _selectedRatings = selectedRatings;
      _startDateRange = startDateRange;
      _onlyFavorites = onlyFavorites;
      _sort = sort;
    });
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = <Widget>[];
    if (_selectedRatings.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.tripRating}: ${(_selectedRatings.toList()..sort()).join(', ')}',
          onRemove: () => setState(() => _selectedRatings = {}),
        ),
      );
    }
    if (_startDateRange != null) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.tripStartDate}: ${collectionDateRangeLabel(_startDateRange!)}',
          onRemove: () => setState(() => _startDateRange = null),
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
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Consumer<TripsProvider>(
      builder: (context, provider, _) {
        final selectable = _filteredTrips(provider.trips);
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              selectable.isNotEmpty &&
              selectable.every((trip) => _selectedIds.contains(trip.id)),
          onSelectAll: () => _toggleSelectAll(selectable),
          actions: [
            SelectionAction(
              icon: Icons.check_circle_outline,
              label: l10n.tripStatusCompleted,
              color: colors.green,
              onPressed: () => _markSelectedCompleted(provider),
            ),
            SelectionAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              color: colors.red,
              onPressed: () => _deleteSelected(provider),
            ),
          ],
          child: SafeArea(
            child: _TripsLocationWarning(
              header: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(context),
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicator: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: colors.accentText,
                      unselectedLabelColor: colors.textTertiary,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      unselectedLabelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      dividerColor: Colors.transparent,
                      padding: const EdgeInsets.all(4),
                      tabs: [
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.flight_takeoff, size: 16),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l10n.tripUpcoming,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.history, size: 16),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l10n.tripHistory,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              builder: (context, topInset) => TabBarView(
                controller: _tabController,
                children: [
                  _buildTripList(
                    context,
                    provider,
                    isUpcoming: true,
                    topInset: topInset,
                  ),
                  _buildTripList(
                    context,
                    provider,
                    isUpcoming: false,
                    topInset: topInset,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchTripsHint,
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

  void _toggleSelectAll(List<Trip> trips) {
    setState(() {
      final all =
          trips.isNotEmpty &&
          trips.every((trip) => _selectedIds.contains(trip.id));
      if (all) {
        _selectedIds.removeAll(trips.map((trip) => trip.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(trips.map((trip) => trip.id));
      }
    });
  }

  Future<void> _markSelectedCompleted(TripsProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final selected = provider.trips
        .where((trip) => _selectedIds.contains(trip.id))
        .toList();
    for (final trip in selected) {
      await provider.updateTrip(trip.copyWith(status: TripStatus.completed));
    }
    if (!mounted) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.tripStatusCompleted);
  }

  Future<void> _deleteSelected(TripsProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.trips
        .where((trip) => _selectedIds.contains(trip.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(selected.map((trip) => trip.id));
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.tripDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final trip in selected) {
          provider.restoreTrip(trip);
        }
      },
    );
  }

  Widget _buildTripList(
    BuildContext context,
    TripsProvider provider, {
    required bool isUpcoming,
    required double topInset,
  }) {
    final l10n = AppLocalizations.of(context);
    final all = isUpcoming
        ? provider.activeTrips
        : <Trip>[...provider.completedTrips, ...provider.cancelledTrips];
    final trips = _filteredTrips(all);

    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadTrips(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const SkeletonList(itemCount: 3),
      );
    }
    if (trips.isEmpty) {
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
          icon: isUpcoming
              ? Icons.flight_takeoff_rounded
              : Icons.history_rounded,
          title: isUpcoming ? l10n.tripNoUpcoming : l10n.tripNoHistory,
          message: isUpcoming
              ? l10n.tripsEmptyUpcoming
              : l10n.tripsEmptyCompleted,
          actionLabel: isUpcoming ? l10n.createTrip : null,
          actionIcon: Icons.add_rounded,
          onAction: isUpcoming ? () => _createTrip(context) : null,
        ),
      );
    }

    return PaginatedGridView<Trip>(
      items: trips,
      topInset: topInset,
      onRefresh: () => provider.loadTrips(),
      maxCrossAxisExtent: 280,
      childAspectRatio: 0.95,
      itemBuilder: (context, trip) => SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(trip.id),
        onLongPress: () => _enterSelection(trip.id),
        onSelect: () => _toggleSelection(trip.id),
        borderRadius: BorderRadius.circular(14),
        child: _TripCard(
          trip: trip,
          isFavorite: trip.isFavorite,
          onToggleFavorite: () => provider.toggleFavorite(trip.id),
          onTap: () => _openTrip(context, trip),
          onDelete: () => _deleteTrip(context, provider, trip),
        ),
      ),
    );
  }

  void _createTrip(BuildContext context) async {
    HapticHelper.selection();
    final result = await TripFormSheet.show(context);
    if (result != null && context.mounted) {
      context.read<TripsProvider>().addTrip(
        title: result.title,
        description: result.description,
        destination: result.destination,
        latitude: result.latitude,
        longitude: result.longitude,
        startDate: result.startDate,
        endDate: result.endDate,
        status: result.status,
        photos: result.photos,
        notes: result.notes,
        companion: result.companion,
        rating: result.rating,
      );
    }
  }

  void _openTrip(BuildContext context, Trip trip) {
    HapticHelper.selection();
    Navigator.push(
      context,
      appChromeRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<TripsProvider>(),
          child: TripDetailScreen(tripId: trip.id),
        ),
      ),
    );
  }

  void _deleteTrip(BuildContext context, TripsProvider provider, Trip trip) {
    HapticHelper.medium();
    showDialog(
      context: context,
      builder: (ctx) {
        final dlgColors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: dlgColors.card,
          title: Text(
            AppLocalizations.of(context).tripDeleteConfirm,
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            AppLocalizations.of(context).tripDeleteConfirmMsg,
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            FilledButton(
              onPressed: () async {
                final deleted = await provider.deleteTrip(trip.id);
                if (!deleted || !ctx.mounted || !context.mounted) return;
                Navigator.pop(ctx);
                showSuccessNotification(
                  AppLocalizations.of(context).tripDeleted,
                  actionLabel: AppLocalizations.of(context).undo,
                  onAction: () => provider.restoreTrip(trip),
                );
              },
              style: FilledButton.styleFrom(backgroundColor: dlgColors.red),
              child: Text(AppLocalizations.of(context).delete),
            ),
          ],
        );
      },
    );
  }
}

/// Trips depend on the device location for the map picker and nearby photos.
/// The warning is conditional, so it disappears as soon as the service or the
/// permission is enabled and the app comes back to the foreground.
class _TripsLocationWarning extends StatefulWidget {
  const _TripsLocationWarning({required this.header, required this.builder});

  final Widget header;
  final Widget Function(BuildContext context, double topInset) builder;

  @override
  State<_TripsLocationWarning> createState() => _TripsLocationWarningState();
}

class _TripsLocationWarningState extends State<_TripsLocationWarning>
    with WidgetsBindingObserver {
  bool _show = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    var show = false;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled().timeout(
        const Duration(seconds: 2),
      );
      final permission = await Geolocator.checkPermission().timeout(
        const Duration(seconds: 2),
      );
      show = tripsLocationUnavailable(
        serviceEnabled: enabled,
        permission: permission,
      );
    } catch (_) {
      // Desktop and widget tests have no location implementation: an unknown
      // state must not show a warning.
    }
    if (!mounted) return;
    setState(() {
      // A new warning starts visible again; dismissing it only hides the
      // current occurrence, not the next time location becomes unavailable.
      if (!show || !_show) _dismissed = false;
      _show = show;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CollectionTopLayout(
      tipScreenId: 'trips',
      header: widget.header,
      builder: widget.builder,
      messages: [
        if (_show && !_dismissed)
          FixedMessage(
            type: NotificationType.warning,
            title: l10n.tripsLocationWarningTitle,
            message: l10n.tripsLocationWarningBody,
            onClose: () => setState(() => _dismissed = true),
          ),
      ],
    );
  }
}

class _TripCard extends StatelessWidget {
  final Trip trip;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _TripCard({
    required this.trip,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final hasPhoto = trip.photos.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasPhoto)
                    ExcludeSemantics(
                      child: CachedNetworkImage(
                        cacheManager: SgiImageCache.manager,
                        imageUrl: trip.photos.first,
                        fit: BoxFit.cover,
                        memCacheWidth: 640,
                        placeholder: (ctx, _) => _cardBackground(ctx),
                        errorWidget: (ctx, _, __) => _cardBackground(ctx),
                      ),
                    )
                  else
                    _cardBackground(context),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _buildStatusBadge(context, trip),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Semantics(
                      button: true,
                      toggled: isFavorite,
                      label: isFavorite
                          ? l10n.removeFromFavorites
                          : l10n.addToFavorites,
                      child: Tooltip(
                        message: isFavorite
                            ? l10n.removeFromFavorites
                            : l10n.addToFavorites,
                        child: GestureDetector(
                          onTap: onToggleFavorite,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_outline,
                              size: 16,
                              color: isFavorite
                                  ? Colors.redAccent
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 5, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          trip.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: l10n.delete,
                        child: GestureDetector(
                          onTap: onDelete,
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: Icon(
                              Icons.delete_outline,
                              size: 15,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 11,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          trip.destination.isNotEmpty
                              ? trip.destination
                              : l10n.tripDestinationUnspecified,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (trip.rating != null || trip.startDate != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (trip.rating != null) ...[
                          ...List.generate(
                            5,
                            (i) => Icon(
                              i < trip.rating! ? Icons.star : Icons.star_border,
                              size: 10,
                              color: Colors.amber,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        if (trip.startDate != null)
                          Expanded(
                            child: Text(
                              _formatDate(trip.startDate!),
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardBackground(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      color: colors.card,
      child: Center(
        child: Icon(
          Icons.flight_takeoff,
          size: 34,
          color: colors.textTertiary.withValues(alpha: 0.2),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, Trip trip) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final (Color color, String label) = switch (trip.status) {
      TripStatus.pending => (Colors.orange, l10n.tripStatusPending),
      TripStatus.inProgress => (
        const Color(0xFF3B82F6),
        l10n.tripStatusInProgress,
      ),
      TripStatus.completed => (
        const Color(0xFF10B981),
        l10n.tripStatusCompleted,
      ),
      TripStatus.cancelled => (Colors.grey, l10n.tripStatusCancelled),
    };

    return Container(
      constraints: const BoxConstraints(maxWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: colors.readableText(color),
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return FormatPrefs.formatDate(date);
  }
}
