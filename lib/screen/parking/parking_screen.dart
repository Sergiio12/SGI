// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';

import '../../models/parking_record.dart';
import '../../providers/parking_provider.dart';
import '../../services/media/image_cache_manager.dart';
import '../../services/places_api_service.dart';
import '../../services/interfaces/storage_service_interface.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/format_prefs.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/selectable_card.dart';
import '../../widgets/skeleton_card.dart';
import '../../widgets/secure_attachment_image.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/paginated_list_view.dart';
import '../../widgets/search_field.dart';
import '../../utils/logging.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_chrome.dart';

class ParkingScreen extends StatefulWidget {
  const ParkingScreen({super.key});

  @override
  State<ParkingScreen> createState() => _ParkingScreenState();
}

class _ParkingScreenState extends State<ParkingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ParkingProvider>().loadRecords(),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Consumer<ParkingProvider>(
      builder: (context, provider, _) {
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              provider.records.isNotEmpty &&
              provider.records.every(
                (record) => _selectedIds.contains(record.id),
              ),
          onSelectAll: () => _toggleSelectAll(provider.records),
          actions: [
            SelectionAction(
              icon: Icons.check_circle_outline,
              label: l10n.parkingFinish,
              color: colors.green,
              onPressed: () => _finishSelected(provider),
            ),
            SelectionAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              color: colors.red,
              onPressed: () => _deleteSelected(provider),
            ),
          ],
          child: SafeArea(
            child: CollectionTopLayout(
              tipScreenId: 'parking',
              header: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeroSection(context, colors),
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicator: BoxDecoration(
                        color: colors.cyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: colors.textPrimary,
                      unselectedLabelColor: colors.textTertiary,
                      labelStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      unselectedLabelStyle: const TextStyle(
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
                              Icon(Icons.local_parking, size: 16),
                              const SizedBox(width: 6),
                              Text(l10n.parkingTabActive),
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.history, size: 16),
                              const SizedBox(width: 6),
                              Text(l10n.parkingTabHistory),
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
                  _buildActiveList(context, provider, topInset),
                  _buildHistoryList(context, provider, topInset),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroSection(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.cyan.withValues(alpha: 0.12),
            colors.blue.withValues(alpha: 0.05),
            Colors.transparent,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.cyan.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.local_parking, size: 20, color: colors.cyan),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.parkingTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.parkingSubtitle,
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _registerParking(context),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.parkingRegister),
              style: FilledButton.styleFrom(
                backgroundColor: colors.cyan,
                foregroundColor: BrainColors.readableOn(colors.cyan),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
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

  void _toggleSelectAll(List<ParkingRecord> records) {
    setState(() {
      final all =
          records.isNotEmpty &&
          records.every((record) => _selectedIds.contains(record.id));
      if (all) {
        _selectedIds.removeAll(records.map((record) => record.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(records.map((record) => record.id));
      }
    });
  }

  Future<void> _finishSelected(ParkingProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final selected = provider.activeRecords
        .where((record) => _selectedIds.contains(record.id))
        .toList();
    if (selected.isEmpty) return;
    for (final record in selected) {
      await provider.finishParking(record.id);
    }
    if (!mounted) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.parkingFinished);
  }

  Future<void> _deleteSelected(ParkingProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.records
        .where((record) => _selectedIds.contains(record.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(
      selected.map((record) => record.id),
    );
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.parkingDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final record in selected) {
          provider.restoreRecord(record);
        }
      },
    );
  }

  Widget _buildActiveList(
    BuildContext context,
    ParkingProvider provider,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final active = provider.activeRecords;
    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadRecords(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const SkeletonList(itemCount: 2, itemHeight: 110),
      );
    }
    if (active.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: AppSearchEmptyState(
          icon: Icons.local_parking_rounded,
          title: l10n.parkingEmptyActive,
          message: l10n.parkingEmptyActiveSubtitle,
          actionLabel: l10n.parkingRegister,
          actionIcon: Icons.add_rounded,
          onAction: () => _registerParking(context),
        ),
      );
    }

    return PaginatedListView<ParkingRecord>(
      items: active,
      onRefresh: () => provider.loadRecords(),
      topInset: topInset,
      itemBuilder: (context, record) => SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(record.id),
        onLongPress: () => _enterSelection(record.id),
        onSelect: () => _toggleSelection(record.id),
        child: _ParkingCard(
          record: record,
          isFavorite: record.isFavorite,
          onToggleFavorite: () => provider.toggleFavorite(record.id),
          onTap: () => _openDetail(context, record),
          onFinish: () => _finishParking(context, provider, record),
          onDelete: () => _deleteParking(context, provider, record),
        ),
      ),
    );
  }

  Widget _buildHistoryList(
    BuildContext context,
    ParkingProvider provider,
    double topInset,
  ) {
    final l10n = AppLocalizations.of(context);
    final history = provider.historyRecords;
    if (!provider.isLoaded) {
      if (provider.loadFailed) {
        return Padding(
          padding: EdgeInsets.only(top: topInset),
          child: LoadErrorView(
            compact: true,
            onRetry: () => provider.loadRecords(),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const SkeletonList(itemCount: 3, itemHeight: 90),
      );
    }
    if (history.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: AppSearchEmptyState(
          icon: Icons.history_rounded,
          title: l10n.parkingEmptyHistory,
          message: l10n.parkingEmptyHistorySubtitle,
        ),
      );
    }

    return PaginatedListView<ParkingRecord>(
      items: history,
      onRefresh: () => provider.loadRecords(),
      topInset: topInset,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      itemBuilder: (context, record) => SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(record.id),
        onLongPress: () => _enterSelection(record.id),
        onSelect: () => _toggleSelection(record.id),
        child: _ParkingHistoryCard(
          record: record,
          isFavorite: record.isFavorite,
          onToggleFavorite: () => provider.toggleFavorite(record.id),
          onTap: () => _openDetail(context, record),
          onDelete: () => _deleteParking(context, provider, record),
        ),
      ),
    );
  }

  void _registerParking(BuildContext context) async {
    HapticHelper.selection();
    final result = await ParkingFormScreen.show(context);
    if (result != null && context.mounted) {
      context.read<ParkingProvider>().addRecord(
        latitude: result.latitude,
        longitude: result.longitude,
        address: result.address,
        notes: result.notes,
        photoUrl: result.photoUrl,
        spotLabel: result.spotLabel,
        vehiclePlate: result.vehiclePlate,
      );
    }
  }

  void _openDetail(BuildContext context, ParkingRecord record) {
    HapticHelper.selection();
    Navigator.push(
      context,
      appChromeRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<ParkingProvider>(),
          child: ParkingDetailScreen(record: record),
        ),
      ),
    );
  }

  void _deleteParking(
    BuildContext context,
    ParkingProvider provider,
    ParkingRecord record,
  ) {
    final l10n = AppLocalizations.of(context);
    HapticHelper.medium();
    showDialog(
      context: context,
      builder: (ctx) {
        final dlgColors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: dlgColors.card,
          title: Text(
            l10n.parkingDeleteTitle,
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            l10n.parkingDeleteMessage,
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                l10n.cancel,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            FilledButton(
              onPressed: () async {
                final deleted = await provider.deleteRecord(record.id);
                if (!deleted || !ctx.mounted || !context.mounted) return;
                Navigator.pop(ctx);
                showSuccessNotification(
                  l10n.parkingDeleted,
                  actionLabel: l10n.undo,
                  onAction: () => provider.restoreRecord(record),
                );
              },
              style: FilledButton.styleFrom(backgroundColor: dlgColors.red),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
  }

  void _finishParking(
    BuildContext context,
    ParkingProvider provider,
    ParkingRecord record,
  ) {
    final l10n = AppLocalizations.of(context);
    HapticHelper.medium();
    showDialog(
      context: context,
      builder: (ctx) {
        final dlgColors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: dlgColors.card,
          title: Text(
            l10n.parkingFinishTitle,
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            l10n.parkingFinishQuestion,
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                l10n.cancel,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            FilledButton(
              onPressed: () {
                provider.finishParking(record.id);
                Navigator.pop(ctx);
              },
              style: FilledButton.styleFrom(backgroundColor: dlgColors.cyan),
              child: Text(l10n.parkingFinish),
            ),
          ],
        );
      },
    );
  }
}

class _ParkingCard extends StatelessWidget {
  final ParkingRecord record;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final VoidCallback onFinish;
  final VoidCallback onDelete;

  const _ParkingCard({
    required this.record,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onFinish,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.cyan.withValues(alpha: 0.2)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.cyan.withValues(alpha: 0.06), colors.card],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          colors.cyan.withValues(alpha: 0.08),
                          colors.card,
                        ],
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.map_rounded,
                          size: 48,
                          color: colors.cyan.withValues(alpha: 0.15),
                        ),
                        Icon(
                          Icons.location_on_rounded,
                          size: 32,
                          color: colors.cyan.withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.cyan.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colors.cyan.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.cyan,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            record.formattedDuration,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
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
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite
                                      : Icons.favorite_outline,
                                  size: 14,
                                  color: isFavorite
                                      ? Colors.redAccent
                                      : Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Semantics(
                          button: true,
                          label: AppLocalizations.of(context).delete,
                          child: GestureDetector(
                            onTap: onDelete,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.delete_outline,
                                size: 14,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: colors.textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            record.address.isNotEmpty
                                ? record.address
                                : l10n.unknownLocation,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (record.spotLabel != null || record.notes != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (record.spotLabel != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.cyan.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                record.spotLabel!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (record.notes != null)
                            Expanded(
                              child: Text(
                                record.notes!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.textTertiary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onFinish,
                        icon: Icon(
                          Icons.check_circle_outline,
                          size: 14,
                          color: colors.cyan,
                        ),
                        label: Text(
                          l10n.parkingFinish,
                          style: const TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.textPrimary,
                          side: BorderSide(
                            color: colors.cyan.withValues(alpha: 0.3),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParkingHistoryCard extends StatelessWidget {
  final ParkingRecord record;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ParkingHistoryCard({
    required this.record,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.textTertiary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.local_parking,
                  size: 18,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.address.isNotEmpty
                          ? record.address
                          : l10n.unknownLocation,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatDate(record.parkedAt)} · ${record.formattedDuration}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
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
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            isFavorite
                                ? Icons.favorite
                                : Icons.favorite_outline,
                            size: 16,
                            color: isFavorite
                                ? colors.red
                                : colors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: AppLocalizations.of(context).delete,
                    child: GestureDetector(
                      onTap: onDelete,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return FormatPrefs.formatDate(date);
  }
}

class ParkingFormResult {
  final double latitude;
  final double longitude;
  final String address;
  final String? notes;
  final String? photoUrl;
  final String? spotLabel;
  final String? vehiclePlate;

  ParkingFormResult({
    required this.latitude,
    required this.longitude,
    required this.address,
    this.notes,
    this.photoUrl,
    this.spotLabel,
    this.vehiclePlate,
  });
}

class ParkingFormScreen extends StatefulWidget {
  const ParkingFormScreen({super.key});

  static Future<ParkingFormResult?> show(BuildContext context) {
    return Navigator.push<ParkingFormResult>(
      context,
      PageRouteBuilder(
        pageBuilder: (_, animation, __) => FadeTransition(
          opacity: animation,
          child: const AppChromeShell(child: ParkingFormScreen()),
        ),
        transitionsBuilder: (_, animation, __, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  State<ParkingFormScreen> createState() => _ParkingFormScreenState();
}

class _ParkingFormSnapshot {
  final String notes;
  final String spot;
  final String plate;
  final String? photoUrl;

  const _ParkingFormSnapshot({
    required this.notes,
    required this.spot,
    required this.plate,
    required this.photoUrl,
  });

  @override
  bool operator ==(Object other) =>
      other is _ParkingFormSnapshot &&
      other.notes == notes &&
      other.spot == spot &&
      other.plate == plate &&
      other.photoUrl == photoUrl;

  @override
  int get hashCode => Object.hash(notes, spot, plate, photoUrl);
}

class _ParkingFormScreenState extends State<ParkingFormScreen> {
  final _notesCtrl = TextEditingController();
  final _spotCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  bool _isLoading = true;
  bool _isLocating = true;
  double? _latitude;
  double? _longitude;
  String _address = '';
  String? _photoUrl;
  String? _newPhotoPath;
  late final IStorageService _storage;
  bool _isSaving = false;
  _ParkingFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  _ParkingFormSnapshot get _currentSnapshot => _ParkingFormSnapshot(
    notes: _notesCtrl.text,
    spot: _spotCtrl.text,
    plate: _plateCtrl.text,
    photoUrl: _photoUrl,
  );

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _storage = context.read<IStorageService>();
    unawaited(_detectLocation());
    for (final c in [_notesCtrl, _spotCtrl, _plateCtrl]) {
      c.addListener(_onFieldChanged);
    }
    _initialSnapshot = _currentSnapshot;
  }

  @override
  void dispose() {
    final unsavedPhoto = _newPhotoPath;
    if (unsavedPhoto != null) {
      unawaited(_storage.deleteAttachment(unsavedPhoto));
    }
    _notesCtrl.dispose();
    _spotCtrl.dispose();
    _plateCtrl.dispose();
    super.dispose();
  }

  void _removePhoto() {
    final path = _photoUrl;
    setState(() => _photoUrl = null);
    if (path != null && path == _newPhotoPath) {
      _newPhotoPath = null;
      unawaited(_storage.deleteAttachment(path));
    }
  }

  Future<void> _detectLocation() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isLocating = true;
      _isLoading = true;
    });
    // The shared helper asks for the permission when it was never granted,
    // so a first launch without permission is not a dead end.
    final position = await PlacesApiService.getCurrentPosition();
    if (!mounted) return;
    if (position == null) {
      setState(() {
        _isLocating = false;
        _isLoading = false;
      });
      // Without this the button looks broken: the spinner just stops.
      showWarningDialog(l10n.mapLocationUnavailable);
      return;
    }
    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
      _isLocating = false;
    });
    unawaited(_reverseGeocode(position.latitude, position.longitude));
  }

  Future<void> _reverseGeocode(double lat, double lng) async {
    try {
      final address = await PlacesApiService.reverseGeocode(lat, lng);
      if (mounted && address != null) {
        setState(() => _address = address);
      }
    } catch (e) {
      logDebug('Reverse geocoding failed', e);
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    HapticHelper.selection();
    if (_latitude == null || _longitude == null) return;

    setState(() => _isSaving = true);

    final result = ParkingFormResult(
      latitude: _latitude!,
      longitude: _longitude!,
      address: _address.isNotEmpty ? _address : l10n.currentLocation,
      notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      photoUrl: _photoUrl,
      spotLabel: _spotCtrl.text.trim().isNotEmpty
          ? _spotCtrl.text.trim()
          : null,
      vehiclePlate: _plateCtrl.text.trim().isNotEmpty
          ? _plateCtrl.text.trim().toUpperCase()
          : null,
    );

    _initialSnapshot = _currentSnapshot;
    // The saved record now owns the attachment; do not delete it on dispose.
    _newPhotoPath = null;
    Navigator.pop(context, result);
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final colors = BrainColors.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(ctx).discardTitle),
        content: Text(AppLocalizations.of(ctx).discardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(ctx).discard),
          ),
        ],
      ),
    );
    if (result == true) {
      final unsavedPhoto = _newPhotoPath;
      _newPhotoPath = null;
      _photoUrl = null;
      if (unsavedPhoto != null) {
        unawaited(_storage.deleteAttachment(unsavedPhoto));
      }
    }
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: colors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: l10n.close,
            icon: Icon(Icons.close_rounded, color: colors.textPrimary),
            onPressed: () async {
              if (!await _onWillPop()) return;
              if (context.mounted) Navigator.pop(context);
            },
          ),
          title: Text(
            l10n.parkingRegister,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _buildMapSection(colors),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildAddressCard(colors),
                      const SizedBox(height: 16),
                      _buildSectionTitle(l10n.parkingVehicleSection, colors),
                      const SizedBox(height: 10),
                      _buildNotesField(colors),
                      const SizedBox(height: 16),
                      _buildPhotoSection(colors),
                      const SizedBox(height: 16),
                      _buildSectionTitle(l10n.parkingDetailsSection, colors),
                      const SizedBox(height: 10),
                      _buildSpotField(colors),
                      const SizedBox(height: 12),
                      _buildPlateField(colors),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(child: _buildBottomBar(colors)),
      ),
    );
  }

  Widget _buildMapSection(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      height: 220,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: colors.card,
        border: Border.all(color: colors.cyan.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_isLocating)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: colors.cyan,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.parkingDetectingLocation,
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                ],
              ),
            )
          else ...[
            if (_latitude != null && _longitude != null)
              FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(_latitude!, _longitude!),
                  initialZoom: 16,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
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
                        point: LatLng(_latitude!, _longitude!),
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: colors.cyan,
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
              )
            else
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_rounded, size: 48, color: colors.cyan),
                    const SizedBox(height: 4),
                    Text(
                      l10n.parkingInteractiveMap,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _detectLocation,
                      child: Text(
                        l10n.retry,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colors.cyan.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.local_parking_rounded,
                      color: colors.cyan,
                      size: 28,
                    ),
                  ),
                  Container(
                    width: 3,
                    height: 30,
                    color: colors.cyan.withValues(alpha: 0.5),
                  ),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: colors.cyan.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.cyan.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_latitude != null && _longitude != null)
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}',
                    style: const TextStyle(
                      fontSize: 9,
                      color: Colors.white,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAddressCard(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.cyan.withValues(alpha: 0.08), colors.card],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cyan.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.cyan.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.location_on_rounded,
              size: 18,
              color: colors.cyan,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.parkingLocation,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isLoading ? l10n.parkingGettingAddress : _address,
                  style: TextStyle(fontSize: 13, color: colors.textPrimary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, BrainColors colors) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.textSecondary,
      ),
    );
  }

  Widget _buildNotesField(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: TextField(
        selectAllOnFocus: false,
        controller: _notesCtrl,
        style: TextStyle(color: colors.textPrimary, fontSize: 14),
        maxLines: 3,
        decoration: InputDecoration(
          hintText: l10n.parkingConditionsHint,
          hintStyle: TextStyle(color: colors.textTertiary, fontSize: 13),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(14),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    HapticHelper.selection();
    final picker = ImagePicker();
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) {
        final dlgColors = BrainColors.of(ctx);
        return AlertDialog(
          backgroundColor: dlgColors.card,
          title: Text(
            l10n.parkingAddPhoto,
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            l10n.parkingSelectOption,
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, ImageSource.camera),
              child: Text(
                l10n.parkingCamera,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
              child: Text(
                l10n.parkingGallery,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
          ],
        );
      },
    );
    if (source == null || !mounted) return;
    try {
      final file = await picker.pickImage(source: source, imageQuality: 85);
      if (file == null || !mounted) return;
      // Stream into encrypted storage: a rejected photo must not be loaded
      // into memory in full just to discover it is over the limit.
      final securePath = await _storage.saveAttachmentFromFile(
        file.name,
        file.path,
      );
      final previousNewPhoto = _newPhotoPath;
      if (previousNewPhoto != null && previousNewPhoto != securePath) {
        unawaited(_storage.deleteAttachment(previousNewPhoto));
      }
      if (mounted) {
        setState(() {
          _newPhotoPath = securePath;
          _photoUrl = securePath;
        });
      }
    } on AttachmentStorageLimitException {
      if (mounted) {
        showErrorDialog(AppLocalizations.of(context).attachmentStorageFull);
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Could not encrypt selected parking photo',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      if (mounted) {
        showErrorDialog(AppLocalizations.of(context).unexpectedError);
      }
    }
  }

  Widget _buildPhotoSection(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(l10n.parkingPhotoOptional, colors),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _photoUrl == null ? _pickImage : _removePhoto,
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _photoUrl != null
                    ? colors.cyan.withValues(alpha: 0.3)
                    : colors.border.withValues(alpha: 0.3),
              ),
            ),
            child: _photoUrl == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.cyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.camera_alt_rounded,
                            size: 28,
                            color: colors.cyan,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.parkingAddVehiclePhoto,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                        Text(
                          l10n.parkingTapToAdd,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _photoUrl!.startsWith('secure:')
                              ? SecureAttachmentImage(
                                  path: _photoUrl!,
                                  fit: BoxFit.cover,
                                )
                              : _photoUrl!.startsWith('http')
                              ? CachedNetworkImage(
                                  imageUrl: _photoUrl!,
                                  cacheManager: SgiImageCache.manager,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 1080,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Semantics(
                          button: true,
                          label: AppLocalizations.of(context).clear,
                          child: GestureDetector(
                            onTap: _removePhoto,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSpotField(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: TextField(
        selectAllOnFocus: false,
        textInputAction: TextInputAction.next,
        controller: _spotCtrl,
        style: TextStyle(color: colors.textPrimary, fontSize: 14),
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          hintText: l10n.parkingSpotHint,
          hintStyle: TextStyle(color: colors.textTertiary, fontSize: 13),
          prefixIcon: Icon(
            Icons.grid_on_rounded,
            size: 18,
            color: colors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildPlateField(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: TextField(
        selectAllOnFocus: false,
        textInputAction: TextInputAction.done,
        controller: _plateCtrl,
        style: TextStyle(color: colors.textPrimary, fontSize: 14),
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [LengthLimitingTextInputFormatter(10)],
        decoration: InputDecoration(
          hintText: l10n.parkingPlateHint,
          hintStyle: TextStyle(color: colors.textTertiary, fontSize: 13),
          prefixIcon: Icon(
            Icons.directions_car_rounded,
            size: 18,
            color: colors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      decoration: BoxDecoration(
        color: colors.scaffoldBackground,
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: 0.2)),
        ),
      ),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _isSaving || _latitude == null ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: colors.cyan,
            foregroundColor: BrainColors.readableOn(colors.cyan),
            disabledBackgroundColor: colors.cyan.withValues(alpha: 0.3),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _isSaving
              ? Semantics(
                  label: l10n.parkingSave,
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: BrainColors.readableOn(colors.cyan),
                    ),
                  ),
                )
              : Text(
                  l10n.parkingSave,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: BrainColors.readableOn(colors.cyan),
                  ),
                ),
        ),
      ),
    );
  }
}

class ParkingDetailScreen extends StatelessWidget {
  final ParkingRecord record;

  const ParkingDetailScreen({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.goBack,
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          l10n.parkingDetailTitle,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeader(context, colors),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    _buildInfoCard(context, colors),
                    if (record.notes != null) ...[
                      const SizedBox(height: 14),
                      _buildNotesCard(context, colors),
                    ],
                    if (record.photoUrl != null) ...[
                      const SizedBox(height: 14),
                      _buildPhotoCard(context, colors),
                    ],
                    const SizedBox(height: 20),
                    _buildActions(context, colors),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.cyan.withValues(alpha: 0.1), Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (record.isActive ? colors.cyan : colors.textTertiary)
                  .withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              record.isActive ? Icons.local_parking : Icons.local_parking,
              size: 28,
              color: record.isActive ? colors.cyan : colors.textTertiary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.isActive ? l10n.parkingParked : l10n.parkingFinished,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  record.isActive
                      ? record.formattedDuration
                      : '${record.formattedDuration} total',
                  style: TextStyle(
                    fontSize: 14,
                    color: record.isActive
                        ? colors.readableText(colors.cyan)
                        : colors.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (record.isActive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colors.cyan.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.cyan.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 8,
                    height: 8,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.cyan,
                    ),
                  ),
                  SizedBox(width: 6),
                  Text(
                    l10n.parkingLive,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          _infoRow(
            colors,
            Icons.location_on_outlined,
            l10n.parkingAddress,
            record.address,
          ),
          Divider(height: 24, color: colors.border),
          _infoRow(
            colors,
            Icons.access_time_rounded,
            l10n.parkingParkedAt,
            _formatFullDate(record.parkedAt),
          ),
          if (record.leftAt != null) ...[
            Divider(height: 24, color: colors.border),
            _infoRow(
              colors,
              Icons.exit_to_app_rounded,
              l10n.parkingFinishedAt,
              _formatFullDate(record.leftAt!),
            ),
          ],
          if (record.spotLabel != null) ...[
            Divider(height: 24, color: colors.border),
            _infoRow(
              colors,
              Icons.grid_on_rounded,
              l10n.parkingSpot,
              record.spotLabel!,
            ),
          ],
          if (record.vehiclePlate != null) ...[
            Divider(height: 24, color: colors.border),
            _infoRow(
              colors,
              Icons.directions_car_rounded,
              l10n.parkingPlate,
              record.vehiclePlate!,
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(
    BrainColors colors,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: colors.textTertiary),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.description_outlined,
                size: 16,
                color: colors.textTertiary,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.parkingVehicleSection,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            record.notes!,
            style: TextStyle(
              fontSize: 13,
              color: colors.textPrimary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 200,
            width: double.infinity,
            child: record.photoUrl!.startsWith('secure:')
                ? SecureAttachmentImage(
                    path: record.photoUrl!,
                    fit: BoxFit.cover,
                  )
                : CachedNetworkImage(
                    imageUrl: record.photoUrl!,
                    cacheManager: SgiImageCache.manager,
                    fit: BoxFit.cover,
                    memCacheWidth: 1080,
                    errorWidget: (context, error, stack) =>
                        const ColoredBox(color: Colors.black12),
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: colors.card,
            child: Row(
              children: [
                Icon(
                  Icons.image_outlined,
                  size: 14,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.parkingVehiclePhoto,
                  style: TextStyle(fontSize: 11, color: colors.textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context, BrainColors colors) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        if (record.isActive)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                context.read<ParkingProvider>().finishParking(record.id);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text(
                l10n.parkingFinishTitle,
                style: const TextStyle(fontSize: 14),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colors.cyan,
                foregroundColor: BrainColors.readableOn(colors.cyan),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        if (record.isActive) const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: colors.card,
                  title: Text(
                    l10n.parkingDeleteTitle,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  content: Text(
                    l10n.parkingDeleteMessage,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        l10n.cancel,
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final parkingProv = context.read<ParkingProvider>();
                        final deleted = await parkingProv.deleteRecord(
                          record.id,
                        );
                        if (!deleted || !ctx.mounted || !context.mounted) {
                          return;
                        }
                        showSuccessNotification(
                          l10n.parkingDeleted,
                          actionLabel: l10n.undo,
                          onAction: () => parkingProv.restoreRecord(record),
                        );
                        Navigator.pop(ctx);
                        Navigator.pop(context);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.red,
                        foregroundColor: BrainColors.readableOn(colors.red),
                      ),
                      child: Text(l10n.delete),
                    ),
                  ],
                ),
              );
            },
            icon: Icon(Icons.delete_outline, size: 16, color: colors.red),
            label: Text(
              l10n.parkingDeleteRecord,
              style: const TextStyle(fontSize: 13),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.red.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatFullDate(DateTime date) {
    return '${FormatPrefs.formatDate(date)} · ${FormatPrefs.formatTime(date)}';
  }
}
