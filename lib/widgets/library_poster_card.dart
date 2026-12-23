// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:cached_network_image/cached_network_image.dart';

import '../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';

/// Poster-shaped card for the games, media and books grids.
///
/// The cover keeps its aspect ratio inside the image area (letterboxed on the
/// card background instead of cropped) and the title and metadata live below
/// it, so the artwork is never covered by a gradient.
class LibraryPosterCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final String? subtitle;
  final String? badge;
  final Color badgeColor;
  final double? externalRating;
  final int? stars;
  final double? progress;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const LibraryPosterCard({
    super.key,
    required this.title,
    required this.imageUrl,
    required this.fallbackIcon,
    required this.onTap,
    required this.onDelete,
    this.subtitle,
    this.badge,
    this.badgeColor = const Color(0xFF9D4EDD),
    this.externalRating,
    this.stars,
    this.progress,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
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
                  _cover(colors),
                  if (badge != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _Badge(label: badge!, color: badgeColor),
                    ),
                  if (onToggleFavorite != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _favoriteButton(context),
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
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: AppLocalizations.of(context).delete,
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
                  if (subtitle != null || externalRating != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (externalRating != null) ...[
                          const Icon(Icons.star, size: 11, color: Colors.amber),
                          const SizedBox(width: 2),
                          Text(
                            externalRating!.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (subtitle != null)
                          Expanded(
                            child: Text(
                              subtitle!,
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
                  if (stars != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < stars! ? Icons.star : Icons.star_border,
                          size: 11,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                  ],
                  if (progress != null) ...[
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: colors.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colors.orange,
                        ),
                        minHeight: 3,
                      ),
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

  Widget _favoriteButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = isFavorite ? l10n.removeFromFavorites : l10n.addToFavorites;
    return Semantics(
      button: true,
      toggled: isFavorite,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onTap: onToggleFavorite,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_outline,
              size: 17,
              color: isFavorite ? Colors.redAccent : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cover(BrainColors colors) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        color: colors.card,
        child: Center(
          child: Icon(
            fallbackIcon,
            size: 38,
            color: colors.textTertiary.withValues(alpha: 0.25),
          ),
        ),
      );
    }
    return ColoredBox(
      color: colors.surface,
      child: ExcludeSemantics(
        child: CachedNetworkImage(
          cacheManager: SgiImageCache.manager,
          imageUrl: url,
          fit: BoxFit.contain,
          memCacheWidth: 480,
          placeholder: (_, __) =>
              _CoverPlaceholder(icon: fallbackIcon, colors: colors),
          errorWidget: (_, __, ___) =>
              _CoverPlaceholder(icon: fallbackIcon, colors: colors),
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  final IconData icon;
  final BrainColors colors;

  const _CoverPlaceholder({required this.icon, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: colors.card,
      child: Center(
        child: Icon(
          icon,
          size: 38,
          color: colors.textTertiary.withValues(alpha: 0.25),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 130),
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
}
