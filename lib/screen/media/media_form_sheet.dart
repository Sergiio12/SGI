// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/media_item.dart';
import '../../services/data_source_settings.dart';
import '../../services/media/image_cache_manager.dart';
import '../../services/media_search_service.dart';
import '../../utils/external_launcher.dart';
import '../../utils/haptic_helper.dart';
import '../../widgets/field_error_text.dart';

class MediaFormResult {
  final String title;
  final MediaType mediaType;
  final int pageId;
  final String? imdbId;
  final String? posterUrl;
  final String? backdropUrl;
  final String? overview;
  final DateTime? releaseDate;
  final List<String> genres;
  final double? rating;
  final int? personalRating;
  final MediaStatus status;
  final String notes;
  final int? seasonCount;
  final int? episodeCount;

  MediaFormResult({
    required this.title,
    required this.mediaType,
    required this.pageId,
    this.imdbId,
    this.posterUrl,
    this.backdropUrl,
    this.overview,
    this.releaseDate,
    this.genres = const [],
    this.rating,
    this.personalRating,
    this.status = MediaStatus.planToWatch,
    this.notes = '',
    this.seasonCount,
    this.episodeCount,
  });
}

class MediaFormSheet extends StatefulWidget {
  final MediaItem? item;

  const MediaFormSheet({super.key, this.item});

  static Future<MediaFormResult?> show(
    BuildContext context, {
    MediaItem? item,
  }) {
    return showModalBottomSheet<MediaFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MediaFormSheet(item: item),
    );
  }

  @override
  State<MediaFormSheet> createState() => _MediaFormSheetState();
}

class _MediaFormSnapshot {
  final MediaSearchResult? selected;
  final MediaType type;
  final String title;
  final String seasons;
  final String episodes;
  final String notes;
  final int? rating;
  final MediaStatus status;

  const _MediaFormSnapshot({
    required this.selected,
    required this.type,
    required this.title,
    required this.seasons,
    required this.episodes,
    required this.notes,
    required this.rating,
    required this.status,
  });

  @override
  bool operator ==(Object other) =>
      other is _MediaFormSnapshot &&
      identical(other.selected, selected) &&
      other.type == type &&
      other.title == title &&
      other.seasons == seasons &&
      other.episodes == episodes &&
      other.notes == notes &&
      other.rating == rating &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    identityHashCode(selected),
    type,
    title,
    seasons,
    episodes,
    notes,
    rating,
    status,
  );
}

class _MediaFormSheetState extends State<MediaFormSheet> {
  final _searchCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _seasonCtrl = TextEditingController();
  final _episodeCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  List<MediaSearchResult> _searchResults = [];
  bool _isSearching = false;
  bool _searchFailed = false;
  bool _showForm = false;
  int _searchToken = 0;
  String _lastQuery = '';
  String? _titleError;
  final GlobalKey _titleFieldKey = GlobalKey();
  MediaType _selectedType = MediaType.movie;

  MediaSearchResult? _selected;
  int? _personalRating;
  MediaStatus _status = MediaStatus.planToWatch;
  _MediaFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  _MediaFormSnapshot get _currentSnapshot => _MediaFormSnapshot(
    selected: _selected,
    type: _selectedType,
    title: _titleCtrl.text,
    seasons: _seasonCtrl.text,
    episodes: _episodeCtrl.text,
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
    if (widget.item != null) {
      final item = widget.item!;
      _selected = MediaSearchResult(
        id: item.externalId,
        title: item.title,
        imdbId: item.imdbId,
        posterUrl: item.posterUrl,
        backdropUrl: item.backdropUrl,
        extract: item.overview,
        year: item.releaseDate?.year.toString(),
        rating: item.externalRating,
        genres: item.genres,
        mediaType: item.mediaType == MediaType.movie ? 'movie' : 'tv',
      );
      _selectedType = item.mediaType;
      _titleCtrl.text = item.title;
      _seasonCtrl.text = item.seasonCount?.toString() ?? '';
      _episodeCtrl.text = item.episodeCount?.toString() ?? '';
      _notesCtrl.text = item.notes;
      _personalRating = item.personalRating;
      _status = item.status;
      _showForm = true;
    }
    for (final c in [_titleCtrl, _seasonCtrl, _episodeCtrl, _notesCtrl]) {
      c.addListener(_onFieldChanged);
    }
    _initialSnapshot = _currentSnapshot;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _seasonCtrl.dispose();
    _episodeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _selectType(MediaType type) {
    if (_selectedType == type) return;
    _searchToken++;
    final editingSelection = _showForm && _selected != null;
    setState(() {
      _selectedType = type;
      if (editingSelection) {
        final selected = _selected!;
        _selected = MediaSearchResult(
          id: 0,
          title: selected.title,
          posterUrl: selected.posterUrl,
          backdropUrl: selected.backdropUrl,
          extract: selected.extract,
          year: selected.year,
          rating: selected.rating,
          genres: selected.genres,
          mediaType: type == MediaType.movie ? 'movie' : 'tv',
        );
      } else {
        _searchResults = [];
        _searchFailed = false;
        _isSearching = false;
      }
    });
    if (!editingSelection && _lastQuery.isNotEmpty) {
      unawaited(_search(_lastQuery));
    }
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    _lastQuery = query.trim();
    final type = _selectedType;
    final token = ++_searchToken;
    setState(() {
      _isSearching = true;
      _searchResults = [];
      _searchFailed = false;
    });
    final response = await MediaSearchService.search(
      _lastQuery,
      mediaType: type,
    );
    if (!mounted || token != _searchToken) return;
    setState(() {
      _searchResults = response.results;
      _searchFailed = response.failed;
      _isSearching = false;
    });
  }

  /// Registers the typed title without a catalogue match, which is the only
  /// path when the device is offline.
  void _addManually() {
    final title = _lastQuery.trim();
    if (title.isEmpty) return;
    HapticHelper.selection();
    // The fields are written outside the rebuild: their listeners ask for a
    // new frame on their own.
    _titleCtrl.text = title;
    _seasonCtrl.clear();
    _episodeCtrl.clear();
    _searchCtrl.clear();
    setState(() {
      _selected = MediaSearchResult(
        id: 0,
        title: title,
        mediaType: _selectedType == MediaType.movie ? 'movie' : 'tv',
      );
      _showForm = true;
      _searchResults = [];
      _searchFailed = false;
    });
  }

  void _selectResult(MediaSearchResult result) {
    // The fields are written outside the rebuild: their listeners ask for a
    // new frame on their own.
    _titleCtrl.text = result.title;
    _seasonCtrl.clear();
    _episodeCtrl.clear();
    _searchCtrl.clear();
    setState(() {
      _selected = result;
      _selectedType = result.mediaType == 'movie'
          ? MediaType.movie
          : MediaType.tv;
      _showForm = true;
      _searchResults = [];
    });
    unawaited(_enrichSelection(result));
  }

  /// The search endpoints omit season/episode counts and, in the built-in
  /// catalogue, often the synopsis. The detail request runs once, after the
  /// user has picked the result, and never replaces a later selection.
  Future<void> _enrichSelection(MediaSearchResult result) async {
    final enriched = await MediaSearchService.enrich(result);
    if (!mounted || !identical(_selected, result)) return;
    _selected = enriched;
    if (enriched.seasonCount != null) {
      _seasonCtrl.text = '${enriched.seasonCount}';
    }
    if (enriched.episodeCount != null) {
      _episodeCtrl.text = '${enriched.episodeCount}';
    }
    setState(() {});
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

    final isTv = _selectedType == MediaType.tv;
    var seasons = isTv ? int.tryParse(_seasonCtrl.text.trim()) : null;
    var episodes = isTv ? int.tryParse(_episodeCtrl.text.trim()) : null;
    if (seasons != null && seasons < 0) seasons = null;
    if (episodes != null && episodes < 0) episodes = null;

    final result = MediaFormResult(
      title: title,
      mediaType: _selectedType,
      pageId: _selected!.id,
      imdbId: _selected!.imdbId,
      posterUrl: _selected!.posterUrl,
      backdropUrl: _selected!.backdropUrl,
      overview: _selected!.extract,
      releaseDate: _selected!.year != null
          ? DateTime.tryParse('${_selected!.year}-01-01')
          : null,
      genres: _selected!.genres,
      rating: _selected!.rating,
      personalRating: _personalRating,
      status: _status,
      notes: _notesCtrl.text.trim(),
      seasonCount: seasons,
      episodeCount: episodes,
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
                        color: colors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.tv_rounded,
                        size: 20,
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selected != null
                            ? AppLocalizations.of(context).edit
                            : AppLocalizations.of(context).addMediaItem,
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
                      AppLocalizations.of(context).searchMediaHint,
                      Icons.search,
                    ),
                    onChanged: (value) =>
                        setState(() => _lastQuery = value.trim()),
                    onSubmitted: _search,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _typeChip(
                        MediaType.movie,
                        AppLocalizations.of(context).movie,
                        Icons.movie_outlined,
                      ),
                      const SizedBox(width: 8),
                      _typeChip(
                        MediaType.tv,
                        AppLocalizations.of(context).series,
                        Icons.tv_outlined,
                      ),
                    ],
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
                  if (!_isSearching && _lastQuery.isNotEmpty)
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
                  if (_searchResults.isNotEmpty && !_isSearching) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        AppLocalizations.of(
                          context,
                        ).resultsCount(_searchResults.length),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _searchResults.length,
                        itemBuilder: (_, i) =>
                            _buildSearchResult(_searchResults[i], colors),
                      ),
                    ),
                    if (DataSources.current.media == MediaApiSource.tmdb)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          AppLocalizations.of(
                            context,
                          ).dataSourcesTmdbAttribution,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.3,
                            color: colors.textTertiary,
                          ),
                        ),
                      )
                    else
                      TextButton(
                        onPressed: () => launchExternalUri(
                          Uri.parse('https://www.tvmaze.com'),
                        ),
                        child: Text(
                          AppLocalizations.of(context).mediaTvmazeAttribution,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textTertiary,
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
                  if (_selectedType == MediaType.tv) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            selectAllOnFocus: false,
                            controller: _seasonCtrl,
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 15,
                            ),
                            decoration: _inputDecoration(
                              AppLocalizations.of(context).seasonCount,
                              Icons.video_library_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            selectAllOnFocus: false,
                            controller: _episodeCtrl,
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 15,
                            ),
                            decoration: _inputDecoration(
                              AppLocalizations.of(context).episodeCount,
                              Icons.playlist_play_rounded,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_selected!.isManual) ...[
                    Text(
                      AppLocalizations.of(context).type,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _typeChip(
                          MediaType.movie,
                          AppLocalizations.of(context).movie,
                          Icons.movie_outlined,
                        ),
                        const SizedBox(width: 8),
                        _typeChip(
                          MediaType.tv,
                          AppLocalizations.of(context).series,
                          Icons.tv_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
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
                            backgroundColor: colors.accent,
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
                              color: colors.onAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!_showForm && _searchResults.isEmpty && !_isSearching)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(
                            _searchFailed
                                ? Icons.cloud_off_rounded
                                : Icons.movie_filter_outlined,
                            size: 48,
                            color: colors.textTertiary.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchFailed
                                ? AppLocalizations.of(context).mediaSearchFailed
                                : AppLocalizations.of(context).searchMediaEmpty,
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

  Widget _typeChip(MediaType type, String label, IconData icon) {
    final colors = BrainColors.of(context);
    final selected = _selectedType == type;
    final color = type == MediaType.movie
        ? const Color(0xFF3B82F6)
        : const Color(0xFF9D4EDD);
    return GestureDetector(
      onTap: () => _selectType(type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : colors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? color : colors.textTertiary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? color : colors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResult(MediaSearchResult result, BrainColors colors) {
    final hasThumb = result.posterUrl != null && result.posterUrl!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => _selectResult(result),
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
                  width: 50,
                  height: 70,
                  color: colors.card,
                  child: hasThumb
                      ? CachedNetworkImage(
                          imageUrl: result.posterUrl!,
                          cacheManager: SgiImageCache.manager,
                          fit: BoxFit.cover,
                          memCacheWidth: 150,
                          errorWidget: (_, __, ___) =>
                              Icon(Icons.movie, color: colors.textTertiary),
                        )
                      : Icon(Icons.movie, color: colors.textTertiary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (result.year != null || result.rating != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (result.year != null)
                            Text(
                              result.year!,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textTertiary,
                              ),
                            ),
                          if (result.year != null && result.rating != null)
                            const SizedBox(width: 8),
                          if (result.rating != null)
                            Row(
                              children: [
                                Icon(Icons.star, size: 10, color: Colors.amber),
                                const SizedBox(width: 2),
                                Text(
                                  result.rating!.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                    if (result.genres.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        result.genres.take(3).join(' · '),
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.textTertiary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (result.extract != null &&
                        result.extract!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        result.extract!,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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
    final hasThumb = result.posterUrl != null && result.posterUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.accent.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 60,
              height: 85,
              color: colors.card,
              child: hasThumb
                  ? CachedNetworkImage(
                      imageUrl: result.posterUrl!,
                      cacheManager: SgiImageCache.manager,
                      fit: BoxFit.cover,
                      memCacheWidth: 180,
                      errorWidget: (_, __, ___) =>
                          Icon(Icons.movie, color: colors.textTertiary),
                    )
                  : Icon(Icons.movie, color: colors.textTertiary),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _selectedType == MediaType.movie
                      ? AppLocalizations.of(context).movie
                      : AppLocalizations.of(context).series,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.accentText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (result.genres.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    result.genres.join(', '),
                    style: TextStyle(fontSize: 11, color: colors.textTertiary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (result.extract != null && result.extract!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    result.extract!,
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
      (
        MediaStatus.watching,
        l10n.mediaStatusWatching,
        Icons.play_circle_outline,
      ),
      (
        MediaStatus.completed,
        l10n.mediaStatusCompleted,
        Icons.check_circle_outline,
      ),
      (MediaStatus.planToWatch, l10n.mediaStatusPlanned, Icons.bookmark_border),
      (MediaStatus.onHold, l10n.statusPaused, Icons.pause_circle_outline),
      (MediaStatus.dropped, l10n.mediaStatusDropped, Icons.cancel_outlined),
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
                  ? colors.accent.withValues(alpha: 0.15)
                  : colors.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  s.$3,
                  size: 14,
                  color: selected ? colors.accentText : colors.textTertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  s.$2,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected ? colors.accentText : colors.textTertiary,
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
