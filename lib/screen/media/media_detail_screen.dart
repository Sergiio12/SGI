// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/media_item.dart';
import '../../providers/media_provider.dart';
import '../../utils/haptic_helper.dart';
import 'media_form_sheet.dart';
import '../../utils/notification_service_v2.dart';

class MediaDetailScreen extends StatelessWidget {
  final MediaItem item;

  const MediaDetailScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final current = context.watch<MediaProvider>().getItemById(item.id) ?? item;
    final hasBackdrop =
        current.backdropUrl != null && current.backdropUrl!.isNotEmpty;
    final hasPoster =
        current.posterUrl != null && current.posterUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 280,
              pinned: true,
              backgroundColor: colors.scaffoldBackground,
              leading: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.pop(context),
              ),
              actions: [_favoriteAction(context, colors, current)],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasBackdrop)
                      ExcludeSemantics(
                        child: CachedNetworkImage(
                          cacheManager: SgiImageCache.manager,
                          imageUrl: current.backdropUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => _placeholder(colors),
                        ),
                      )
                    else if (hasPoster)
                      ExcludeSemantics(
                        child: CachedNetworkImage(
                          cacheManager: SgiImageCache.manager,
                          imageUrl: current.posterUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => _placeholder(colors),
                        ),
                      )
                    else
                      _placeholder(colors),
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
                            current.title,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _badge(
                                current.mediaType == MediaType.movie
                                    ? AppLocalizations.of(context).movie
                                    : AppLocalizations.of(context).series,
                                current.mediaType == MediaType.movie
                                    ? const Color(0xFF3B82F6)
                                    : const Color(0xFF9D4EDD),
                                colors,
                              ),
                              const SizedBox(width: 8),
                              if (current.releaseDate != null)
                                Text(
                                  '${current.releaseDate!.year}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    _buildInfoCard(context, colors, current),
                    if (current.overview != null &&
                        current.overview!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildSection(
                        context,
                        colors,
                        AppLocalizations.of(context).synopsis,
                        current.overview!,
                      ),
                    ],
                    if (current.notes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildSection(
                        context,
                        colors,
                        AppLocalizations.of(context).myNotes,
                        current.notes,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _buildActions(context, colors, current),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _favoriteAction(
    BuildContext context,
    BrainColors colors,
    MediaItem current,
  ) {
    final l10n = AppLocalizations.of(context);
    final label = current.isFavorite
        ? l10n.removeFromFavorites
        : l10n.addToFavorites;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: IconButton(
        tooltip: label,
        onPressed: () =>
            context.read<MediaProvider>().toggleFavorite(current.id),
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            current.isFavorite ? Icons.favorite : Icons.favorite_outline,
            color: current.isFavorite ? Colors.redAccent : Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _placeholder(BrainColors colors) {
    return Container(
      color: colors.card,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          size: 64,
          color: colors.textTertiary.withValues(alpha: 0.2),
        ),
      ),
    );
  }

  Widget _badge(String label, Color color, BrainColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: colors.readableText(color),
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    BrainColors colors,
    MediaItem current,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          if (current.externalRating != null) ...[
            _infoRow(
              colors,
              Icons.star,
              AppLocalizations.of(context).score,
              current.externalRating!.toStringAsFixed(1),
            ),
            Divider(height: 20, color: colors.border),
          ],
          _infoRow(
            colors,
            Icons.star_border,
            AppLocalizations.of(context).myRating,
            current.personalRating != null
                ? '★' * current.personalRating!
                : AppLocalizations.of(context).notRated,
          ),
          Divider(height: 20, color: colors.border),
          _infoRow(
            colors,
            Icons.label_outline,
            AppLocalizations.of(context).status,
            _statusLabel(context, current.status),
          ),
          if (current.releaseDate != null) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.calendar_today,
              AppLocalizations.of(context).diaryViewYear,
              '${current.releaseDate!.year}',
            ),
          ],
          if (current.seasonCount != null) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.video_library_outlined,
              AppLocalizations.of(context).seasonCount,
              '${current.seasonCount}',
            ),
          ],
          if (current.episodeCount != null) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.playlist_play_rounded,
              AppLocalizations.of(context).episodeCount,
              '${current.episodeCount}',
            ),
          ],
          if (current.genres.isNotEmpty) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.category_outlined,
              AppLocalizations.of(context).genres,
              current.genres.join(', '),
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

  Widget _buildSection(
    BuildContext context,
    BrainColors colors,
    String title,
    String content,
  ) {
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
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            content,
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

  Widget _buildActions(
    BuildContext context,
    BrainColors colors,
    MediaItem current,
  ) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _edit(context, current),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text(l10n.edit, style: const TextStyle(fontSize: 13)),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.accentText,
              side: BorderSide(color: colors.accent.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _delete(context, current),
            icon: Icon(Icons.delete_outline, size: 16, color: colors.red),
            label: Text(l10n.delete, style: const TextStyle(fontSize: 13)),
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

  void _edit(BuildContext context, MediaItem current) async {
    HapticHelper.selection();
    final result = await MediaFormSheet.show(context, item: current);
    if (result != null && context.mounted) {
      final updated = current.copyWith(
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
        clearPosterUrl: result.posterUrl == null,
        clearBackdropUrl: result.backdropUrl == null,
        clearOverview: result.overview == null,
        clearReleaseDate: result.releaseDate == null,
        clearExternalRating: result.rating == null,
        clearPersonalRating: result.personalRating == null,
        clearSeasonCount: result.seasonCount == null,
        clearEpisodeCount: result.episodeCount == null,
      );
      context.read<MediaProvider>().updateItem(updated);
    }
  }

  void _delete(BuildContext context, MediaItem current) {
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
          AppLocalizations.of(context).deleteConfirmTitle(current.title),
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
              final mediaProv = context.read<MediaProvider>();
              final deleted = await mediaProv.deleteItem(current.id);
              if (!deleted || !ctx.mounted || !context.mounted) return;
              showSuccessNotification(
                AppLocalizations.of(context).mediaDeleted,
                actionLabel: AppLocalizations.of(context).undo,
                onAction: () => mediaProv.restoreItem(current),
              );
              Navigator.pop(ctx);
              Navigator.pop(context);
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

  String _statusLabel(BuildContext context, MediaStatus status) {
    final l10n = AppLocalizations.of(context);
    return switch (status) {
      MediaStatus.watching => l10n.mediaStatusWatching,
      MediaStatus.completed => l10n.mediaStatusCompleted,
      MediaStatus.planToWatch => l10n.mediaStatusPlanned,
      MediaStatus.onHold => l10n.statusPaused,
      MediaStatus.dropped => l10n.mediaStatusDropped,
    };
  }
}
