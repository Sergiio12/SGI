// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/book.dart';
import '../../providers/books_provider.dart';
import '../../utils/haptic_helper.dart';
import 'book_form_sheet.dart';
import '../../utils/notification_service_v2.dart';

class BookDetailScreen extends StatelessWidget {
  final Book book;

  const BookDetailScreen({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final current = context.watch<BooksProvider>().getItemById(book.id) ?? book;
    final hasCover = current.coverUrl != null && current.coverUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 320,
              pinned: true,
              backgroundColor: colors.scaffoldBackground,
              leading: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: colors.onAccent,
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
                    if (hasCover)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          color: colors.card,
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 140,
                                height: 210,
                                child: ExcludeSemantics(
                                  child: CachedNetworkImage(
                                    cacheManager: SgiImageCache.manager,
                                    imageUrl: current.coverUrl!,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) =>
                                        _placeholder(colors),
                                    errorWidget: (_, __, ___) =>
                                        _placeholder(colors),
                                  ),
                                ),
                              ),
                            ),
                          ),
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
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: colors.onAccent,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (current.author != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              current.author!,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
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
                    if (current.description != null &&
                        current.description!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildSection(
                        context,
                        colors,
                        AppLocalizations.of(context).synopsis,
                        current.description!,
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
                    if (current.status == BookStatus.reading) ...[
                      const SizedBox(height: 14),
                      _buildProgressSection(context, colors, current),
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
    Book current,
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
            context.read<BooksProvider>().toggleFavorite(current.id),
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            current.isFavorite ? Icons.favorite : Icons.favorite_outline,
            color: current.isFavorite ? Colors.redAccent : colors.onAccent,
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
          Icons.menu_book_rounded,
          size: 64,
          color: colors.textTertiary.withValues(alpha: 0.2),
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    BrainColors colors,
    Book current,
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
          _infoRow(
            colors,
            Icons.person_outline,
            AppLocalizations.of(context).author,
            current.author ?? AppLocalizations.of(context).unknownAuthor,
          ),
          Divider(height: 20, color: colors.border),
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
          if (current.pageCount != null) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.description_outlined,
              AppLocalizations.of(context).page,
              '${current.pageCount}',
            ),
          ],
          if (current.currentPage != null) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.auto_stories_outlined,
              AppLocalizations.of(context).bookCurrentPage,
              '${current.currentPage}',
            ),
          ],
          if (current.categories.isNotEmpty) ...[
            Divider(height: 20, color: colors.border),
            _infoRow(
              colors,
              Icons.category_outlined,
              AppLocalizations.of(context).categories,
              current.categories.join(', '),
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

  Widget _buildProgressSection(
    BuildContext context,
    BrainColors colors,
    Book current,
  ) {
    final progress = current.progress;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.orange.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).readingProgress,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(colors.orange),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            current.pageCount == null
                ? AppLocalizations.of(context).bookReadingUnknown(
                    current.currentPage ?? 0,
                    (progress * 100).round(),
                  )
                : AppLocalizations.of(context).bookReadingPages(
                    current.currentPage ?? 0,
                    current.pageCount!,
                    (progress * 100).round(),
                  ),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _edit(context, current),
              child: Text(
                AppLocalizations.of(context).edit,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context, BrainColors colors, Book current) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _edit(context, current),
            icon: Icon(Icons.edit_outlined, size: 16, color: colors.orange),
            label: Text(l10n.edit, style: const TextStyle(fontSize: 13)),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.orange.withValues(alpha: 0.3)),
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

  void _edit(BuildContext context, Book current) async {
    HapticHelper.selection();
    final result = await BookFormSheet.show(context, item: current);
    if (result != null && context.mounted) {
      final updated = current.copyWith(
        title: result.title,
        author: result.author,
        isbn: result.isbn,
        coverUrl: result.coverUrl,
        description: result.description,
        pageCount: result.pageCount,
        categories: result.categories,
        personalRating: result.personalRating,
        status: result.status,
        notes: result.notes,
        currentPage: result.currentPage,
        clearAuthor: result.author == null,
        clearIsbn: result.isbn == null,
        clearCoverUrl: result.coverUrl == null,
        clearDescription: result.description == null,
        clearPageCount: result.pageCount == null,
        clearPersonalRating: result.personalRating == null,
        clearCurrentPage: result.currentPage == null,
      );
      context.read<BooksProvider>().updateItem(updated).ignore();
    }
  }

  void _delete(BuildContext context, Book current) {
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
              final booksProv = context.read<BooksProvider>();
              final deleted = await booksProv.deleteItem(current.id);
              if (!deleted || !ctx.mounted || !context.mounted) return;
              showSuccessNotification(
                AppLocalizations.of(context).bookDeleted,
                actionLabel: AppLocalizations.of(context).undo,
                onAction: () => booksProv.restoreItem(current),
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

  String _statusLabel(BuildContext context, BookStatus status) {
    final l10n = AppLocalizations.of(context);
    return switch (status) {
      BookStatus.reading => l10n.bookStatusReading,
      BookStatus.completed => l10n.bookStatusCompleted,
      BookStatus.wantToRead => l10n.wantToRead,
      BookStatus.onHold => l10n.statusPaused,
      BookStatus.dropped => l10n.bookStatusDropped,
    };
  }
}
