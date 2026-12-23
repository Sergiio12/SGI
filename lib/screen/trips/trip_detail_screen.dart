// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/trip.dart';
import '../../providers/trips_provider.dart';
import '../../services/places_api_service.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/format_prefs.dart';
import 'trip_form_sheet.dart';

class TripDetailScreen extends StatefulWidget {
  final String? tripId;

  const TripDetailScreen({super.key, this.tripId});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late ScrollController _scrollController;
  double _scrollOffset = 0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()
      ..addListener(
        () => setState(() => _scrollOffset = _scrollController.offset),
      );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Trip? _getTrip(BuildContext context) {
    if (widget.tripId != null) {
      return context.read<TripsProvider>().getTripById(widget.tripId!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);

    return Consumer<TripsProvider>(
      builder: (context, provider, _) {
        final l10n = AppLocalizations.of(context);
        final trip = _getTrip(context);
        if (trip == null) {
          return Scaffold(
            backgroundColor: colors.scaffoldBackground,
            appBar: AppBar(
              backgroundColor: colors.scaffoldBackground,
              leading: IconButton(
                tooltip: l10n.goBack,
                icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: Center(
              child: Text(
                l10n.tripNotFound,
                style: TextStyle(color: colors.textTertiary),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: colors.scaffoldBackground,
          body: SafeArea(
            top: false,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                _buildSliverAppBar(context, trip),
                SliverToBoxAdapter(child: _buildBody(context, trip)),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _editTrip(context, trip),
            backgroundColor: colors.accent,
            icon: Icon(Icons.edit, color: colors.onAccent, size: 18),
            label: Text(
              l10n.edit,
              style: TextStyle(
                color: colors.onAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSliverAppBar(BuildContext context, Trip trip) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final hasPhoto = trip.photos.isNotEmpty;
    final headerHeight = 320.0;
    final parallaxOffset = (_scrollOffset / 2).clamp(0.0, 100.0);

    return SliverAppBar(
      expandedHeight: headerHeight,
      pinned: true,
      backgroundColor: colors.scaffoldBackground,
      leading: IconButton(
        tooltip: l10n.goBack,
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
        ),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton(
            tooltip: trip.isFavorite
                ? l10n.removeFromFavorites
                : l10n.addToFavorites,
            onPressed: () =>
                context.read<TripsProvider>().toggleFavorite(trip.id),
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                trip.isFavorite ? Icons.favorite : Icons.favorite_outline,
                color: trip.isFavorite ? Colors.redAccent : Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              ExcludeSemantics(
                child: CachedNetworkImage(
                  cacheManager: SgiImageCache.manager,
                  imageUrl: trip.photos.first,
                  fit: BoxFit.cover,
                  alignment: Alignment(0, -0.3 + parallaxOffset / headerHeight),
                  placeholder: (_, __) => _buildPhotoPlaceholder(context),
                  errorWidget: (_, __, ___) => _buildPhotoPlaceholder(context),
                ),
              )
            else
              _buildPhotoPlaceholder(context),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          trip.destination.isNotEmpty
                              ? trip.destination
                              : l10n.tripNoDestination,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildStatusBadge(trip.status, l10n),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoPlaceholder(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              colors.accent.withValues(alpha: 0.28),
              colors.card,
            ),
            colors.card,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.flight_takeoff_rounded,
          size: 64,
          color: colors.readableText(colors.accent).withValues(alpha: 0.45),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, Trip trip) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoRow(context, trip),
          const SizedBox(height: 20),
          if (trip.latitude != null && trip.longitude != null) ...[
            _buildMapSection(context, trip),
            const SizedBox(height: 20),
          ],
          if (trip.description.isNotEmpty) ...[
            _buildSection(l10n.description, trip.description, context),
            const SizedBox(height: 16),
          ],
          if (trip.notes.isNotEmpty) ...[
            _buildSection(
              AppLocalizations.of(context).tripNotes,
              trip.notes,
              context,
            ),
            const SizedBox(height: 16),
          ],
          if (trip.photos.isNotEmpty) ...[
            _buildPhotosSection(context, trip),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, Trip trip) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        children: [
          _infoTile(
            Icons.calendar_today,
            l10n.tripDates,
            _formatDateRange(trip.startDate, trip.endDate, l10n),
            context,
          ),
          if (trip.companion != null && trip.companion!.isNotEmpty)
            _infoTile(
              Icons.people_outline,
              l10n.tripCompanion,
              trip.companion!,
              context,
            ),
          _infoTile(
            Icons.assessment_outlined,
            l10n.status,
            _statusLabel(trip.status, l10n),
            context,
          ),
          if (trip.rating != null)
            _infoTile(
              Icons.star,
              l10n.tripRating,
              _ratingString(trip.rating!),
              context,
            ),
        ],
      ),
    );
  }

  Widget _infoTile(
    IconData icon,
    String label,
    String value,
    BuildContext context,
  ) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 16,
              color: colors.readableText(colors.accent),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                  height: 1.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapSection(BuildContext context, Trip trip) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tripDestination,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: AppLocalizations.of(context).tripViewOnGoogleMaps,
          child: GestureDetector(
            onTap: () => _openInMaps(trip),
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border.withValues(alpha: 0.3)),
                color: colors.card,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(trip.latitude!, trip.longitude!),
                      initialZoom: 14,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom,
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'es.sgi.system',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(trip.latitude!, trip.longitude!),
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.location_on,
                              color: colors.accent,
                              size: 36,
                            ),
                          ),
                        ],
                      ),
                      // Required by the OSMF tile and Nominatim usage policies.
                      const RichAttributionWidget(
                        attributions: [
                          TextSourceAttribution('© OpenStreetMap contributors'),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.card.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.open_in_new,
                        size: 16,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSection(String title, String content, BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border.withValues(alpha: 0.8)),
          ),
          child: Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: colors.textSecondary,
              height: 1.55,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotosSection(BuildContext context, Trip trip) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).tripPhotos,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: trip.photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ExcludeSemantics(
                  child: CachedNetworkImage(
                    cacheManager: SgiImageCache.manager,
                    imageUrl: trip.photos[i],
                    width: 180,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      width: 180,
                      color: colors.card,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      width: 180,
                      color: colors.card,
                      child: Icon(
                        Icons.broken_image,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(TripStatus status, AppLocalizations l10n) {
    final (Color color, String label) = switch (status) {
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: BrainColors.of(context).readableText(color),
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Future<void> _editTrip(BuildContext context, Trip trip) async {
    final trips = context.read<TripsProvider>();
    HapticHelper.selection();
    final result = await TripFormSheet.show(context, trip: trip);
    if (result != null && mounted) {
      trips.updateTrip(result);
    }
  }

  Future<void> _openInMaps(Trip trip) async {
    if (trip.latitude == null || trip.longitude == null) return;
    final url = PlacesApiService.getMapsUrl(trip.latitude!, trip.longitude!);
    final launched = await launchExternalUri(Uri.parse(url));
    if (!launched && mounted) {
      showErrorDialog(AppLocalizations.of(context).aboutLinkFailed);
    }
  }

  String _formatDateRange(
    DateTime? start,
    DateTime? end,
    AppLocalizations l10n,
  ) {
    if (start == null && end == null) return '—';
    if (start != null && end != null) {
      return '${FormatPrefs.formatDate(start)} - ${FormatPrefs.formatDate(end)}';
    }
    if (start != null) return FormatPrefs.formatDate(start);
    return FormatPrefs.formatDate(end!);
  }

  String _statusLabel(TripStatus status, AppLocalizations l10n) {
    return switch (status) {
      TripStatus.pending => l10n.tripStatusPending,
      TripStatus.inProgress => l10n.tripStatusInProgress,
      TripStatus.completed => l10n.tripStatusCompleted,
      TripStatus.cancelled => l10n.tripStatusCancelled,
    };
  }

  String _ratingString(int rating) => '${'★' * rating}${'☆' * (5 - rating)}';
}
