// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/book.dart';
import '../../providers/books_provider.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/search_text.dart';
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
import 'book_detail_screen.dart';
import 'book_form_sheet.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/app_chrome.dart';

enum _BookSort { recent, title, rating }

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  Set<BookStatus> _selectedStatuses = {};
  Set<String> _selectedCategories = {};
  Set<int> _selectedRatings = {};
  bool _onlyFavorites = false;
  _BookSort _sort = _BookSort.recent;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    AppNavigation.registerCreationAction(
      'books',
      label: (l10n) => l10n.addBookItem,
      action: () => _addItem(context),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<BooksProvider>().loadItems(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('books');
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

  void _toggleSelectAll(List<Book> books) {
    setState(() {
      final all =
          books.isNotEmpty &&
          books.every((book) => _selectedIds.contains(book.id));
      if (all) {
        _selectedIds.removeAll(books.map((book) => book.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(books.map((book) => book.id));
      }
    });
  }

  Future<void> _markSelectedCompleted(BooksProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final selected = provider.items
        .where((book) => _selectedIds.contains(book.id))
        .toList();
    var allSaved = true;
    for (final book in selected) {
      if (!await provider.updateItem(
        book.copyWith(status: BookStatus.completed),
      )) {
        allSaved = false;
      }
    }
    if (!mounted || !allSaved) return;
    _exitSelectionMode();
    showSuccessNotification(l10n.bookStatusCompleted);
  }

  Future<void> _deleteSelected(BooksProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final selected = provider.items
        .where((book) => _selectedIds.contains(book.id))
        .toList();
    if (selected.isEmpty) return;
    final deleted = await provider.batchDelete(selected.map((book) => book.id));
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    showSuccessNotification(
      l10n.bookDeleted,
      actionLabel: l10n.undo,
      onAction: () {
        for (final book in selected) {
          provider.restoreItem(book);
        }
      },
    );
  }

  List<Book> _filtered(List<Book> items) {
    final query = normalizeSearchText(_query);
    final filtered = items.where((book) {
      if (query.isNotEmpty &&
          !normalizeSearchText(book.title).contains(query) &&
          !normalizeSearchText(book.author ?? '').contains(query) &&
          !normalizeSearchText(book.isbn ?? '').contains(query) &&
          !normalizeSearchText(book.description ?? '').contains(query) &&
          !normalizeSearchText(book.notes).contains(query) &&
          !book.categories.any(
            (category) => normalizeSearchText(category).contains(query),
          )) {
        return false;
      }
      if (_selectedStatuses.isNotEmpty &&
          !_selectedStatuses.contains(book.status)) {
        return false;
      }
      if (_selectedCategories.isNotEmpty &&
          !book.categories.any(_selectedCategories.contains)) {
        return false;
      }
      if (_selectedRatings.isNotEmpty &&
          !_selectedRatings.contains(book.personalRating)) {
        return false;
      }
      return !_onlyFavorites || book.isFavorite;
    }).toList();
    filtered.sort(_compare);
    return filtered;
  }

  int _compare(Book a, Book b) {
    switch (_sort) {
      case _BookSort.recent:
        return b.createdAt.compareTo(a.createdAt);
      case _BookSort.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case _BookSort.rating:
        final byRating = (b.personalRating ?? 0).compareTo(
          a.personalRating ?? 0,
        );
        if (byRating != 0) return byRating;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  }

  int _activeFilterCount() {
    var count = 0;
    if (_query.trim().isNotEmpty) count++;
    if (_selectedStatuses.isNotEmpty) count++;
    if (_selectedCategories.isNotEmpty) count++;
    if (_selectedRatings.isNotEmpty) count++;
    if (_onlyFavorites) count++;
    return count;
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _selectedStatuses = {};
      _selectedCategories = {};
      _selectedRatings = {};
      _onlyFavorites = false;
      _sort = _BookSort.recent;
    });
  }

  Future<void> _showFilters(BooksProvider provider) async {
    final categories =
        provider.items.expand((book) => book.categories).toSet().toList()
          ..sort();
    final selectedStatuses = _selectedStatuses.toSet();
    final selectedCategories = _selectedCategories.toSet();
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
                  for (final status in BookStatus.values)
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
            if (categories.isNotEmpty)
              CollectionFilterSection(
                icon: Icons.category_outlined,
                title: l10n.categories,
                actionLabel: l10n.all,
                onAction: () => setModalState(() => selectedCategories.clear()),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final category in categories)
                      CollectionFilterOptionChip(
                        label: category,
                        color: colors.orange,
                        selected: selectedCategories.contains(category),
                        onTap: () => setModalState(() {
                          if (!selectedCategories.remove(category)) {
                            selectedCategories.add(category);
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
                    selected: sort == _BookSort.recent,
                    onTap: () => setModalState(() => sort = _BookSort.recent),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: sort == _BookSort.title,
                    onTap: () => setModalState(() => sort = _BookSort.title),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.myRating,
                    color: colors.accent,
                    selected: sort == _BookSort.rating,
                    onTap: () => setModalState(() => sort = _BookSort.rating),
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
      _selectedCategories = selectedCategories;
      _selectedRatings = selectedRatings;
      _onlyFavorites = onlyFavorites;
      _sort = sort;
    });
  }

  String _statusLabel(BookStatus status, AppLocalizations l10n) {
    return switch (status) {
      BookStatus.reading => l10n.bookStatusReading,
      BookStatus.completed => l10n.bookStatusCompleted,
      BookStatus.wantToRead => l10n.wantToRead,
      BookStatus.onHold => l10n.statusPaused,
      BookStatus.dropped => l10n.bookStatusDropped,
    };
  }

  Color _statusColor(BookStatus status, BrainColors colors) {
    return switch (status) {
      BookStatus.reading => colors.blue,
      BookStatus.completed => colors.green,
      BookStatus.wantToRead => colors.orange,
      BookStatus.onHold => colors.purple,
      BookStatus.dropped => colors.red,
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
    if (_selectedCategories.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label:
              '${l10n.categories}: ${(_selectedCategories.toList()..sort()).join(', ')}',
          onRemove: () => setState(() => _selectedCategories = {}),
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
    return Consumer<BooksProvider>(
      builder: (context, provider, _) {
        final selectable = _filtered(provider.items);
        return SelectionScaffold(
          count: _selectedIds.length,
          onClear: _exitSelectionMode,
          allSelected:
              selectable.isNotEmpty &&
              selectable.every((book) => _selectedIds.contains(book.id)),
          onSelectAll: () => _toggleSelectAll(selectable),
          actions: [
            SelectionAction(
              icon: Icons.check_circle_outline,
              label: AppLocalizations.of(context).bookStatusCompleted,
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
              tipScreenId: 'books',
              header: _buildHeader(context, provider),
              builder: (context, topInset) =>
                  _buildList(context, selectable, provider, topInset),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, BooksProvider provider) {
    final l10n = AppLocalizations.of(context);
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchBooksHint,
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
    List<Book> items,
    BooksProvider provider,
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
          icon: Icons.menu_book_rounded,
          title: l10n.noContent,
          message: l10n.emptyBooksSubtitle,
          actionLabel: l10n.addBookItem,
          actionIcon: Icons.add_rounded,
          onAction: () => _addItem(context),
        ),
      );
    }

    return PaginatedGridView<Book>(
      items: items,
      topInset: topInset,
      onRefresh: () => provider.loadItems(),
      itemBuilder: (context, book) => SelectableCard(
        selectionMode: _selectionMode,
        selected: _selectedIds.contains(book.id),
        onLongPress: () => _enterSelection(book.id),
        onSelect: () => _toggleSelection(book.id),
        borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
        child: LibraryPosterCard(
          title: book.title,
          imageUrl: book.coverUrl,
          badge: _statusLabel(book.status, l10n),
          badgeColor: _statusColor(book.status, colors),
          subtitle: book.author,
          stars: book.personalRating,
          progress: book.status == BookStatus.reading ? book.progress : null,
          fallbackIcon: Icons.menu_book_rounded,
          isFavorite: book.isFavorite,
          onToggleFavorite: () => provider.toggleFavorite(book.id),
          onTap: () => _openDetail(context, book),
          onDelete: () => _deleteItem(context, provider, book),
        ),
      ),
    );
  }

  void _addItem(BuildContext context) async {
    HapticHelper.selection();
    final result = await BookFormSheet.show(context);
    if (result != null && context.mounted) {
      context.read<BooksProvider>().addItem(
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
      ).ignore();
    }
  }

  void _openDetail(BuildContext context, Book book) {
    HapticHelper.selection();
    Navigator.push(
      context,
      appChromeRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<BooksProvider>(),
          child: BookDetailScreen(book: book),
        ),
      ),
    );
  }

  void _deleteItem(BuildContext context, BooksProvider provider, Book book) {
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
          AppLocalizations.of(context).deleteConfirmTitle(book.title),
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
              final deleted = await provider.deleteItem(book.id);
              if (!deleted || !ctx.mounted || !context.mounted) return;
              Navigator.pop(ctx);
              showSuccessNotification(
                AppLocalizations.of(context).bookDeleted,
                actionLabel: AppLocalizations.of(context).undo,
                onAction: () => provider.restoreItem(book),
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
