// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/book.dart';
import '../../services/media/image_cache_manager.dart';
import '../../services/open_library_service.dart';
import '../../utils/haptic_helper.dart';
import '../../widgets/field_error_text.dart';

class BookFormResult {
  final String title;
  final String? author;
  final String? isbn;
  final String? coverUrl;
  final String? description;
  final int? pageCount;
  final List<String> categories;
  final int? personalRating;
  final BookStatus status;
  final String notes;
  final int? currentPage;

  BookFormResult({
    required this.title,
    this.author,
    this.isbn,
    this.coverUrl,
    this.description,
    this.pageCount,
    this.categories = const [],
    this.personalRating,
    this.status = BookStatus.wantToRead,
    this.notes = '',
    this.currentPage,
  });
}

class BookFormSheet extends StatefulWidget {
  final Book? item;

  const BookFormSheet({super.key, this.item});

  static Future<BookFormResult?> show(BuildContext context, {Book? item}) {
    return showModalBottomSheet<BookFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BookFormSheet(item: item),
    );
  }

  @override
  State<BookFormSheet> createState() => _BookFormSheetState();
}

class _BookFormSnapshot {
  final BookFormResult? selected;
  final String title;
  final String author;
  final String pageCount;
  final String currentPage;
  final String notes;
  final int? rating;
  final BookStatus status;

  const _BookFormSnapshot({
    required this.selected,
    required this.title,
    required this.author,
    required this.pageCount,
    required this.currentPage,
    required this.notes,
    required this.rating,
    required this.status,
  });

  @override
  bool operator ==(Object other) =>
      other is _BookFormSnapshot &&
      identical(other.selected, selected) &&
      other.title == title &&
      other.author == author &&
      other.pageCount == pageCount &&
      other.currentPage == currentPage &&
      other.notes == notes &&
      other.rating == rating &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    identityHashCode(selected),
    title,
    author,
    pageCount,
    currentPage,
    notes,
    rating,
    status,
  );
}

class _BookFormSheetState extends State<BookFormSheet> {
  final _searchCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _authorCtrl = TextEditingController();
  final _pageCountCtrl = TextEditingController();
  final _currentPageCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> _searchDocs = [];
  bool _isSearching = false;
  bool _isLoadingMore = false;
  bool _searchFailed = false;
  bool _languageFallback = false;
  bool _showForm = false;
  int _currentPage = 1;
  int _totalResults = 0;
  int _searchToken = 0;
  String _lastQuery = '';
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();

  BookFormResult? _selected;
  int? _personalRating;
  BookStatus _status = BookStatus.wantToRead;
  _BookFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  _BookFormSnapshot get _currentSnapshot => _BookFormSnapshot(
    selected: _selected,
    title: _titleCtrl.text,
    author: _authorCtrl.text,
    pageCount: _pageCountCtrl.text,
    currentPage: _currentPageCtrl.text,
    notes: _notesCtrl.text,
    rating: _personalRating,
    status: _status,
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
    _scrollCtrl.addListener(_onScroll);
    if (widget.item != null) {
      final b = widget.item!;
      _selected = BookFormResult(
        title: b.title,
        author: b.author,
        isbn: b.isbn,
        coverUrl: b.coverUrl,
        description: b.description,
        pageCount: b.pageCount,
        categories: b.categories,
        personalRating: b.personalRating,
        status: b.status,
        notes: b.notes,
        currentPage: b.currentPage,
      );
      _titleCtrl.text = b.title;
      _authorCtrl.text = b.author ?? '';
      _pageCountCtrl.text = b.pageCount?.toString() ?? '';
      _currentPageCtrl.text = b.currentPage?.toString() ?? '';
      _notesCtrl.text = b.notes;
      _personalRating = b.personalRating;
      _status = b.status;
      _showForm = true;
    }
    for (final c in [
      _titleCtrl,
      _authorCtrl,
      _pageCountCtrl,
      _currentPageCtrl,
      _notesCtrl,
    ]) {
      c.addListener(_onFieldChanged);
    }
    _initialSnapshot = _currentSnapshot;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    _pageCountCtrl.dispose();
    _currentPageCtrl.dispose();
    _notesCtrl.dispose();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasMore) return;
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    final currentScroll = _scrollCtrl.position.pixels;
    if (currentScroll >= maxScroll - 200) {
      unawaited(_loadMore());
    }
  }

  bool get _hasMore => _searchDocs.length < _totalResults;

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    _lastQuery = query.trim();
    final token = ++_searchToken;
    setState(() {
      _isSearching = true;
      _isLoadingMore = false;
      _currentPage = 1;
      _searchDocs = [];
      _searchFailed = false;
      _languageFallback = false;
    });
    final response = await OpenLibraryService.search(_lastQuery, page: 1);
    if (!mounted || token != _searchToken) return;
    setState(() {
      _searchDocs = response.docs;
      _totalResults = response.totalResults;
      _searchFailed = response.failed;
      _languageFallback = response.usedFallback;
      _isSearching = false;
    });
  }

  /// Registers the typed title without a catalogue entry, which is the only
  /// path when the device is offline or the book is not in Open Library.
  void _addManually() {
    final title = _lastQuery.trim();
    if (title.isEmpty) return;
    HapticHelper.selection();
    // The fields are written outside the rebuild: their listeners ask for a
    // new frame on their own.
    _titleCtrl.text = title;
    _authorCtrl.clear();
    _pageCountCtrl.clear();
    _currentPageCtrl.clear();
    _searchCtrl.clear();
    setState(() {
      _selected = BookFormResult(title: title);
      _showForm = true;
      _searchDocs = [];
      _searchFailed = false;
    });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    final token = _searchToken;
    final nextPage = _currentPage + 1;
    setState(() => _isLoadingMore = true);
    final response = await OpenLibraryService.search(
      _lastQuery,
      page: nextPage,
      skipLanguage: _languageFallback,
    );
    if (!mounted || token != _searchToken) return;
    final merged = _mergeDocs(_searchDocs, response.docs);
    setState(() {
      _currentPage = nextPage;
      // A provider that repeats its last page must not leave "load more"
      // spinning forever with no new rows.
      if (merged.length == _searchDocs.length) {
        _totalResults = merged.length;
      }
      _searchDocs = merged;
      _isLoadingMore = false;
    });
  }

  static String _docKey(Map<String, dynamic> doc) {
    final key = doc['key'];
    if (key != null) return key.toString();
    final authors = doc['author_name'];
    final author = authors is List && authors.isNotEmpty ? authors.first : '';
    return '${doc['title']}|$author';
  }

  static List<Map<String, dynamic>> _mergeDocs(
    List<Map<String, dynamic>> current,
    List<Map<String, dynamic>> incoming,
  ) {
    final seen = current.map(_docKey).toSet();
    final merged = List<Map<String, dynamic>>.from(current);
    for (final doc in incoming) {
      if (seen.add(_docKey(doc))) merged.add(doc);
    }
    return merged;
  }

  void _selectResult(Map<String, dynamic> doc) {
    final data = OpenLibraryService.resultToBook(doc);
    if (data != null) {
      // The fields are written outside the rebuild: their listeners ask for a
      // new frame on their own.
      _titleCtrl.text = data['title'] as String? ?? '';
      _authorCtrl.text = data['author'] as String? ?? '';
      _pageCountCtrl.text = data['pageCount']?.toString() ?? '';
      _currentPageCtrl.clear();
      _searchCtrl.clear();
      setState(() {
        _selected = BookFormResult(
          title: data['title'],
          author: data['author'],
          isbn: data['isbn'],
          coverUrl: data['coverUrl'],
          description: data['description']?.toString(),
          pageCount: data['pageCount'],
          categories: List<String>.from(data['categories'] ?? []),
        );
        _showForm = true;
        _searchDocs = [];
      });
    }
  }

  void _submit() {
    if (_selected == null) return;
    final l10n = AppLocalizations.of(context);
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = l10n.titleRequired);
      revealValidationError(_titleFieldKey);
      return;
    }
    HapticHelper.selection();

    final pageCount = int.tryParse(_pageCountCtrl.text.trim());
    var currentPage = int.tryParse(_currentPageCtrl.text.trim());
    if (pageCount != null && currentPage != null) {
      currentPage = currentPage.clamp(0, pageCount);
    }
    if (_status == BookStatus.completed &&
        pageCount != null &&
        currentPage == null) {
      currentPage = pageCount;
    }

    final result = BookFormResult(
      title: title,
      author: _authorCtrl.text.trim().isEmpty ? null : _authorCtrl.text.trim(),
      isbn: _selected!.isbn,
      coverUrl: _selected!.coverUrl,
      description: _selected!.description,
      pageCount: pageCount,
      categories: _selected!.categories,
      personalRating: _personalRating,
      status: _status,
      notes: _notesCtrl.text.trim(),
      currentPage: currentPage,
    );
    _initialSnapshot = _currentSnapshot;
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
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return SingleChildScrollView(
            controller: scrollController,
            // `useSafeArea` keeps the sheet away from the top and sides; the
            // form itself must also clear the bottom system inset.
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.orange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.menu_book_rounded,
                        size: 20,
                        color: colors.orange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selected != null
                            ? AppLocalizations.of(context).editBook
                            : AppLocalizations.of(context).addBookItem,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: AppLocalizations.of(context).cancel,
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (!_showForm) ...[
                  TextField(
                    selectAllOnFocus: false,
                    textInputAction: TextInputAction.search,
                    controller: _searchCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      AppLocalizations.of(context).searchOpenLibrary,
                      Icons.search,
                    ),
                    onChanged: (value) =>
                        setState(() => _lastQuery = value.trim()),
                    onSubmitted: _search,
                  ),
                  const SizedBox(height: 8),
                  if (_isSearching)
                    Semantics(
                      label: AppLocalizations.of(context).loading,
                      child: const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  if (_searchDocs.isNotEmpty && !_isSearching) ...[
                    if (_totalResults > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          AppLocalizations.of(
                            context,
                          ).resultsCount(_totalResults),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                    SafeArea(
                      top: false,
                      child: SizedBox(
                        height: (_searchDocs.length * 85.0).clamp(0, 400),
                        child: ListView.builder(
                          controller: _scrollCtrl,
                          physics: const ClampingScrollPhysics(),
                          itemCount:
                              _searchDocs.length + (_isLoadingMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _searchDocs.length) {
                              return const Padding(
                                padding: EdgeInsets.all(12),
                                child: Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              );
                            }
                            return _buildSearchResult(_searchDocs[i], colors);
                          },
                        ),
                      ),
                    ),
                    if (_hasMore && !_isLoadingMore)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _loadMore,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              side: BorderSide(
                                color: colors.orange.withValues(alpha: 0.3),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: Text(
                              AppLocalizations.of(context).loadMoreResults,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
                if (_showForm && _selected != null) ...[
                  _buildPreview(colors),
                  const SizedBox(height: 16),
                  KeyedSubtree(
                    key: _titleFieldKey,
                    child: TextField(
                      selectAllOnFocus: false,
                      controller: _titleCtrl,
                      style: TextStyle(color: colors.textPrimary, fontSize: 15),
                      decoration: validationErrorDecoration(
                        context,
                        _inputDecoration(
                          AppLocalizations.of(context).bookTitle,
                          Icons.title_rounded,
                        ),
                        _titleError,
                      ),
                      onChanged: (_) {
                        if (_titleError != null) {
                          setState(() => _titleError = null);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _authorCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      AppLocalizations.of(context).author,
                      Icons.person_outline,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          selectAllOnFocus: false,
                          controller: _pageCountCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                          ),
                          decoration: _inputDecoration(
                            AppLocalizations.of(context).bookPageCount,
                            Icons.description_outlined,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          selectAllOnFocus: false,
                          controller: _currentPageCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                          ),
                          decoration: _inputDecoration(
                            AppLocalizations.of(context).bookCurrentPage,
                            Icons.auto_stories_outlined,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).personalRating,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildRating(colors),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).status,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildStatusSelector(),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).notes,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.3),
                      ),
                    ),
                    child: TextField(
                      selectAllOnFocus: false,
                      controller: _notesCtrl,
                      style: TextStyle(color: colors.textPrimary, fontSize: 14),
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context).yourImpressions,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(AppLocalizations.of(context).cancel),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.orange,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            AppLocalizations.of(context).save,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: BrainColors.readableOn(colors.orange),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!_showForm && _lastQuery.isNotEmpty && !_isSearching)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _addManually,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(
                        AppLocalizations.of(context).catalogManualEntry,
                      ),
                    ),
                  ),
                if (!_showForm && _searchDocs.isEmpty && !_isSearching)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(
                            _searchFailed
                                ? Icons.cloud_off_rounded
                                : Icons.menu_book_rounded,
                            size: 48,
                            color: colors.textTertiary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchFailed
                                ? AppLocalizations.of(context).bookSearchFailed
                                : AppLocalizations.of(context).searchBookEmpty,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              color: colors.textTertiary,
                            ),
                          ),
                          if (_lastQuery.isEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              AppLocalizations.of(
                                context,
                              ).catalogManualEntryHint,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchResult(Map<String, dynamic> doc, BrainColors colors) {
    final data = OpenLibraryService.resultToBook(doc);
    if (data == null) return const SizedBox.shrink();

    final title = data['title'] as String? ?? '';
    final author = data['author'] as String?;
    final coverUrl = data['coverUrl'] as String? ?? '';
    final hasCover = coverUrl.isNotEmpty;
    final year = doc['first_publish_year'];
    final pages = doc['number_of_pages_median'];
    final metadata = [
      if (year != null) '$year',
      if (pages is int) AppLocalizations.of(context).pagesCount(pages),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => _selectResult(doc),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 45,
                  height: 65,
                  color: colors.card,
                  child: hasCover
                      ? CachedNetworkImage(
                          imageUrl: coverUrl,
                          cacheManager: SgiImageCache.manager,
                          fit: BoxFit.cover,
                          memCacheWidth: 135,
                          errorWidget: (_, __, ___) =>
                              Icon(Icons.menu_book, color: colors.textTertiary),
                        )
                      : Icon(Icons.menu_book, color: colors.textTertiary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (author != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        author,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                    if (metadata.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        metadata,
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: colors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(BrainColors colors) {
    final result = _selected!;
    final hasCover = result.coverUrl != null && result.coverUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.orange.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 55,
              height: 80,
              color: colors.card,
              child: hasCover
                  ? CachedNetworkImage(
                      imageUrl: result.coverUrl!,
                      cacheManager: SgiImageCache.manager,
                      fit: BoxFit.cover,
                      memCacheWidth: 165,
                      errorWidget: (_, __, ___) =>
                          Icon(Icons.menu_book, color: colors.textTertiary),
                    )
                  : Icon(Icons.menu_book, color: colors.textTertiary),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleCtrl.text.trim().isEmpty
                      ? result.title
                      : _titleCtrl.text.trim(),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (_authorCtrl.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    _authorCtrl.text.trim(),
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (int.tryParse(_pageCountCtrl.text.trim()) != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(
                      context,
                    ).pagesCount(int.parse(_pageCountCtrl.text.trim())),
                    style: TextStyle(fontSize: 11, color: colors.textTertiary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRating(BrainColors colors) {
    return Row(
      children: List.generate(5, (i) {
        final filled = i < (_personalRating ?? 0);
        return Semantics(
          button: true,
          label: AppLocalizations.of(context).ratingLabel,
          child: GestureDetector(
            onTap: () =>
                setState(() => _personalRating = filled ? null : i + 1),
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                filled ? Icons.star : Icons.star_border,
                color: filled ? Colors.amber : colors.textTertiary,
                size: 32,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildStatusSelector() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final statuses = [
      (BookStatus.reading, l10n.bookStatusReading, Icons.menu_book_rounded),
      (
        BookStatus.completed,
        l10n.bookStatusCompleted,
        Icons.check_circle_outline,
      ),
      (BookStatus.wantToRead, l10n.wantToRead, Icons.bookmark_border),
      (BookStatus.onHold, l10n.statusPaused, Icons.pause_circle_outline),
      (BookStatus.dropped, l10n.bookStatusDropped, Icons.cancel_outlined),
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: statuses.map((s) {
        final selected = _status == s.$1;
        return GestureDetector(
          onTap: () => setState(() => _status = s.$1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? colors.orange.withValues(alpha: 0.15)
                  : colors.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? colors.orange : colors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  s.$3,
                  size: 14,
                  color: selected ? colors.orange : colors.textTertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  s.$2,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? colors.readableText(colors.orange)
                        : colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    final colors = BrainColors.of(context);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.textTertiary),
      prefixIcon: Icon(icon, size: 18, color: colors.textSecondary),
      filled: true,
      fillColor: colors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}
