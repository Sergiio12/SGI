// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../config/routes.dart';
import '../../models/note.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/bulk_pdf_exporter.dart';
import '../../utils/bulk_excel_exporter.dart';
import '../../utils/calendar_day.dart';
import '../../utils/debouncer.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/single_item_pdf_exporter.dart';
import '../../utils/status_helpers.dart';
import '../../widgets/collection_filter_sheet.dart';
import '../../widgets/collection_top_layout.dart';
import '../../widgets/collection_ui.dart';
import '../../widgets/fixed_messages.dart';
import '../../widgets/note_card.dart';
import '../../widgets/note_color_picker_sheet.dart';
import '../../widgets/pagination_bar.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/skeleton_card.dart';
import '../../models/tag.dart';
import '../../widgets/load_error_screen.dart';
import '../../widgets/search_field.dart';
import '../../widgets/selection_header.dart';
import '../../widgets/app_chrome.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

enum _NoteDateFilter { all, today, thisWeek, thisMonth }

class _NotesScreenState extends State<NotesScreen> {
  String? _filterNotebook;
  SortOption _sortOption = SortOption.updatedAt;
  _NoteDateFilter _dateFilter = _NoteDateFilter.all;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  final _searchDebouncer = Debouncer(delay: const Duration(milliseconds: 300));

  bool _selectionMode = false;
  final Set<String> _selectedNoteIds = {};
  bool _autosaveHintDismissed = false;
  bool _onlyFavorites = false;
  Set<String> _filterTagIds = {};
  int _currentPage = 0;
  int _pageSize = 20;
  bool _isGridView = false;
  late final int _weekStart;

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _filterNotebook = null;
      _sortOption = SortOption.updatedAt;
      _dateFilter = _NoteDateFilter.all;
      _onlyFavorites = false;
      _filterTagIds = {};
    });
  }

  List<Widget> _buildFilterChips(BuildContext context) {
    final chips = <Widget>[];
    final l10n = AppLocalizations.of(context);
    if (_dateFilter != _NoteDateFilter.all) {
      final label = switch (_dateFilter) {
        _NoteDateFilter.all => '',
        _NoteDateFilter.today => l10n.today,
        _NoteDateFilter.thisWeek => l10n.thisWeek,
        _NoteDateFilter.thisMonth => l10n.thisMonth,
      };
      chips.add(
        CollectionActiveFilterChip(
          label: label,
          onRemove: () {
            setState(() => _dateFilter = _NoteDateFilter.all);
          },
        ),
      );
    }
    if (_onlyFavorites) {
      chips.add(
        CollectionActiveFilterChip(
          label: l10n.favorites,
          onRemove: () {
            setState(() => _onlyFavorites = false);
          },
        ),
      );
    }
    if (_searchQuery.isNotEmpty) {
      chips.add(
        CollectionActiveFilterChip(
          label: '"$_searchQuery"',
          onRemove: () {
            _searchController.clear();
            setState(() => _searchQuery = '');
          },
        ),
      );
    }
    if (_filterTagIds.isNotEmpty) {
      // Rendered during build; see the note about `watch` below.
      final tp = context.watch<TagsProvider>();
      for (final tagId in _filterTagIds) {
        final tag = tp.getById(tagId);
        if (tag != null) {
          chips.add(
            CollectionActiveFilterChip(
              label: '#${tag.name}',
              onRemove: () {
                setState(() => _filterTagIds.remove(tagId));
              },
            ),
          );
        }
      }
    }
    return chips;
  }

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    AppNavigation.registerCreationAction(
      'notes',
      label: (l10n) => l10n.createNote,
      action: () => Navigator.pushNamed(context, '/note'),
    );
    _weekStart = settings.weekStart;
    _isGridView = settings.screenDefault('notes_view') == 'grid';
    _sortOption = settings.screenDefault('notes_sort') == 'title'
        ? SortOption.title
        : SortOption.updatedAt;
  }

  @override
  void dispose() {
    _searchDebouncer.dispose();
    _searchController.dispose();
    AppNavigation.unregisterCreationAction('notes');
    super.dispose();
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedNoteIds.clear();
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedNoteIds.contains(id)) {
        _selectedNoteIds.remove(id);
        if (_selectedNoteIds.isEmpty) _selectionMode = false;
      } else {
        _selectedNoteIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<Note> notes) {
    setState(() {
      final all =
          notes.isNotEmpty &&
          notes.every((note) => _selectedNoteIds.contains(note.id));
      if (all) {
        _selectedNoteIds.removeAll(notes.map((note) => note.id));
        if (_selectedNoteIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedNoteIds.addAll(notes.map((note) => note.id));
      }
    });
  }

  Future<void> _deleteSelected() async {
    final provider = context.read<NotesProvider>();
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;
    final ids = List<String>.from(_selectedNoteIds);
    final deleted = await provider.batchDelete(ids);
    if (!deleted || !mounted) return;
    _exitSelectionMode();
    _showTopNotification(
      '${ids.length} ${AppLocalizations.of(context).notesDeleted}',
      actionLabel: AppLocalizations.of(context).undo,
      onAction: () {
        for (final id in ids) {
          provider.restoreNote(id);
        }
      },
    );
  }

  Future<void> _pinSelected() async {
    final provider = context.read<NotesProvider>();
    for (final id in _selectedNoteIds) {
      final note = provider.getNoteById(id);
      if (note != null && !note.isPinned) {
        await provider.togglePin(id);
      }
    }
    _exitSelectionMode();
  }

  void _showMoveSelectedDialog() {
    final provider = context.read<NotesProvider>();
    final notebooks = provider.notebooks;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(ctx).moveToNotebook,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ListView(
                  shrinkWrap: true,
                  children: notebooks
                      .map(
                        (nb) => ListTile(
                          leading: Icon(
                            Icons.folder_outlined,
                            color: colors.textSecondary,
                          ),
                          title: Text(
                            nb,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            for (final id in _selectedNoteIds) {
                              final note = provider.getNoteById(id);
                              if (note != null) {
                                await provider.updateNote(
                                  note.copyWith(notebook: nb),
                                );
                              }
                            }
                            _exitSelectionMode();
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTopNotification(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showSuccessNotification(
      message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  void _copyNoteContent(Note note) {
    final text = '${note.title}\n\n${note.content}';
    Clipboard.setData(ClipboardData(text: text));
    _showTopNotification(AppLocalizations.of(context).contentCopiedToClipboard);
  }

  void _shareNote(Note note) {
    final text = '${note.title}\n\n${note.content}';
    Clipboard.setData(ClipboardData(text: text));
    _showTopNotification(AppLocalizations.of(context).contentCopiedForSharing);
  }

  void _duplicateNote(NotesProvider provider, Note note) async {
    final result = await provider.duplicateNote(note.id);
    // The provider shows its own error; only claim success when there is one.
    if (!result.isSuccess || !mounted) return;
    final copy = result.unwrap();
    if (copy.projectId != null) {
      await context.read<ProjectsProvider>().syncItemLink(
        projectId: copy.projectId!,
        noteId: copy.id,
      );
    }
    if (!mounted) return;
    _showTopNotification(AppLocalizations.of(context).noteDuplicated);
  }

  void _showMoveSingleDialog(
    BuildContext context,
    NotesProvider provider,
    Note note,
  ) {
    final notebooks = provider.notebooks;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final colors = BrainColors.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).moveToNotebook,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ListView(
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  children: notebooks
                      .map(
                        (nb) => ListTile(
                          leading: Icon(
                            Icons.folder_outlined,
                            color: colors.textSecondary,
                          ),
                          title: Text(
                            nb,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            await provider.updateNote(
                              note.copyWith(notebook: nb),
                            );
                            if (context.mounted) {
                              _showTopNotification(
                                AppLocalizations.of(
                                  context,
                                ).noteMovedToNotebook(nb),
                              );
                            }
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteNoteWithUndo(
    BuildContext context,
    NotesProvider provider,
    Note note,
  ) async {
    final confirmed = await showDeleteConfirmation(
      context,
      itemName: note.title,
    );
    if (!confirmed) return;
    final noteId = note.id;
    provider
        .deleteNote(noteId)
        .then((deleted) {
          if (deleted && context.mounted) {
            _showTopNotification(
              AppLocalizations.of(context).noteDeleted,
              actionLabel: AppLocalizations.of(context).undo,
              onAction: () => provider.restoreNote(noteId),
            );
          }
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();
    if (provider.loadFailed) {
      return LoadErrorView(compact: true, onRetry: () => provider.loadNotes());
    }
    if (!provider.isLoaded) {
      return const SkeletonList();
    }

    final filteredNotes = _getFilteredNotes(provider);
    final notes = [
      ...filteredNotes.where((note) => note.isPinned),
      ...filteredNotes.where((note) => !note.isPinned),
    ];

    final totalPages = _pageSize > 0
        ? (notes.length / _pageSize).ceil().clamp(1, 9999)
        : 1;
    if (_currentPage >= totalPages) {
      _currentPage = (totalPages - 1).clamp(0, totalPages - 1);
    }
    final start = _currentPage * _pageSize;
    final end = (start + _pageSize).clamp(0, notes.length);
    final pageNotes = start < notes.length
        ? notes.sublist(start, end)
        : <Note>[];
    final pagePinned = pageNotes.where((note) => note.isPinned).toList();
    final pageOthers = pageNotes.where((note) => !note.isPinned).toList();

    return SelectionScaffold(
      count: _selectedNoteIds.length,
      onClear: _exitSelectionMode,
      allSelected:
          notes.isNotEmpty &&
          notes.every((note) => _selectedNoteIds.contains(note.id)),
      onSelectAll: () => _toggleSelectAll(notes),
      actions: [
        SelectionAction(
          icon: Icons.push_pin_outlined,
          label: AppLocalizations.of(context).pin,
          color: BrainColors.of(context).orange,
          onPressed: _pinSelected,
        ),
        SelectionAction(
          icon: Icons.drive_file_move_outlined,
          label: AppLocalizations.of(context).moveLabel,
          color: BrainColors.of(context).blue,
          onPressed: _showMoveSelectedDialog,
        ),
        SelectionAction(
          icon: Icons.picture_as_pdf_outlined,
          label: AppLocalizations.of(context).sharePdf,
          onPressed: () {
            final selected = provider.notes
                .where((note) => _selectedNoteIds.contains(note.id))
                .toList();
            unawaited(
              BulkPdfExporter.shareNotesPdf(selected).whenComplete(() {
                if (mounted) _exitSelectionMode();
              }),
            );
          },
        ),
        SelectionAction(
          icon: Icons.table_view_outlined,
          label: AppLocalizations.of(context).exportExcel,
          color: BrainColors.of(context).green,
          onPressed: () {
            final selected = provider.notes
                .where((note) => _selectedNoteIds.contains(note.id))
                .toList();
            unawaited(
              BulkExcelExporter.shareNotesExcel(selected).whenComplete(() {
                if (mounted) _exitSelectionMode();
              }),
            );
          },
        ),
        SelectionAction(
          icon: Icons.delete_outline,
          label: AppLocalizations.of(context).delete,
          color: BrainColors.of(context).red,
          onPressed: _deleteSelected,
        ),
      ],
      child: ResponsiveContent(
        child: Column(
          children: [
            Expanded(
              child: CollectionTopLayout(
                tipScreenId: 'notes',
                header: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Search and actions stay at the very top; notebook chips
                    // belong below the search, like the other collections.
                    _buildFilterBar(),
                    if (!_selectionMode)
                      _buildNotebookFilters(context, provider),
                  ],
                ),
                messages: [?_autosaveMessage(context)],
                builder: (context, topInset) => GestureDetector(
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: RefreshIndicator(
                    onRefresh: () => provider.loadNotes(),
                    edgeOffset: topInset,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(child: SizedBox(height: topInset)),
                        if (notes.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _buildEmptyState(),
                          )
                        else ...[
                          ..._buildNoteSections(
                            pagePinned,
                            pageOthers,
                            provider,
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: 80)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (notes.isNotEmpty && totalPages > 1)
              PaginationControls(
                currentPage: _currentPage,
                totalPages: totalPages,
                totalItems: notes.length,
                pageSize: _pageSize,
                onPageChanged: (p) => setState(() => _currentPage = p),
                onPageSizeChanged: (s) => setState(() {
                  _pageSize = s;
                  _currentPage = 0;
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotebookFilters(BuildContext context, NotesProvider provider) {
    final notebooks = provider.notebooks;
    if (notebooks.length <= 1) return const SizedBox.shrink();
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [
          _NotebookChip(
            label: l10n.all,
            color: colors.accent,
            selected: _filterNotebook == null,
            onTap: () => setState(() => _filterNotebook = null),
          ),
          for (final notebook in notebooks) ...[
            const SizedBox(width: 6),
            _NotebookChip(
              label: notebook,
              color: provider.getNotebookColor(notebook),
              selected: _filterNotebook == notebook,
              onTap: () => setState(
                () => _filterNotebook = _filterNotebook == notebook
                    ? null
                    : notebook,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildNoteSections(
    List<Note> pinned,
    List<Note> others,
    NotesProvider provider,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final slivers = <Widget>[];
    if (pinned.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CollectionSectionHeader(
              title: l10n.pinnedNotes,
              count: pinned.length,
              color: colors.orange,
              icon: Icons.push_pin_outlined,
            ),
          ),
        ),
      );
      slivers.add(
        _isGridView
            ? _buildMasonrySliver(pinned, provider, keyName: 'grid-pinned')
            : _buildListSliver(pinned, provider, keyName: 'list-pinned'),
      );
    }
    if (others.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CollectionSectionHeader(
              title: l10n.notes,
              count: others.length,
              color: colors.accent,
              icon: Icons.sticky_note_2_outlined,
            ),
          ),
        ),
      );
      slivers.add(
        _isGridView
            ? _buildMasonrySliver(others, provider)
            : _buildListSliver(others, provider),
      );
    }
    return slivers;
  }

  List<Note> _getFilteredNotes(NotesProvider provider) {
    final now = DateTime.now();
    final tp = context.read<TagsProvider>();
    var notes = provider.filteredNotes(
      notebook: _filterNotebook,
      sortBy: _sortOption,
    );
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      notes = notes.where((n) {
        if (n.title.toLowerCase().contains(query) ||
            n.content.toLowerCase().contains(query) ||
            n.notebook.toLowerCase().contains(query)) {
          return true;
        }
        return n.tags
            .map((id) => tp.getById(id))
            .whereType<Tag>()
            .any((t) => t.name.toLowerCase().contains(query));
      }).toList();
    }
    if (_filterTagIds.isNotEmpty) {
      notes = notes
          .where((n) => n.tags.any((tagId) => _filterTagIds.contains(tagId)))
          .toList();
    }
    if (_onlyFavorites) {
      notes = notes.where((n) => n.isFavorite).toList();
    }
    if (_dateFilter == _NoteDateFilter.all) return notes;
    return notes.where((n) {
      final date = _sortOption == SortOption.createdAt
          ? n.createdAt
          : n.updatedAt;
      switch (_dateFilter) {
        case _NoteDateFilter.all:
          return true;
        case _NoteDateFilter.today:
          return date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        case _NoteDateFilter.thisWeek:
          final weekStart = startOfWeek(now, weekStart: _weekStart);
          final weekEnd = DateTime(
            weekStart.year,
            weekStart.month,
            weekStart.day + 7,
          );
          return !date.isBefore(weekStart) && date.isBefore(weekEnd);
        case _NoteDateFilter.thisMonth:
          return date.year == now.year && date.month == now.month;
      }
    }).toList();
  }

  Widget _buildEmptyState() {
    final l10n = AppLocalizations.of(context);
    final query = _searchController.text.trim();
    final hasFilters =
        _filterNotebook != null ||
        _dateFilter != _NoteDateFilter.all ||
        _onlyFavorites ||
        _filterTagIds.isNotEmpty ||
        _searchQuery.isNotEmpty;
    return AppSearchEmptyState(
      icon: _searchQuery.isNotEmpty
          ? Icons.search_off_rounded
          : Icons.sticky_note_2_outlined,
      title: hasFilters
          ? (query.isEmpty ? l10n.noResults : l10n.noResultsForQuery(query))
          : l10n.emptyNotes,
      message: hasFilters ? l10n.financeNoResultsMsg : l10n.emptyNotesSubtitle,
      actionLabel: hasFilters ? l10n.clearFilters : l10n.createNote,
      actionIcon: hasFilters ? Icons.filter_alt_off_rounded : Icons.add_rounded,
      onAction: hasFilters
          ? _clearFilters
          : () => Navigator.pushNamed(context, '/note'),
    );
  }

  FixedMessage? _autosaveMessage(BuildContext context) {
    if (_selectionMode) return null;
    final l10n = AppLocalizations.of(context);
    final enabled = context.watch<SettingsProvider>().notesAutosaveEnabled;
    // With autosave off the note editor asks for the save itself, so there is
    // no fixed message to keep at the top.
    if (!enabled || _autosaveHintDismissed) return null;
    return FixedMessage(
      type: NotificationType.info,
      title: l10n.settingsNotesAutosave,
      message: l10n.notesAutosaveOnHint,
      actionLabel: l10n.settings,
      onAction: () => Navigator.pushNamed(context, AppRoutes.behavior),
      onClose: () => setState(() => _autosaveHintDismissed = true),
    );
  }

  Widget _buildFilterBar() {
    final l10n = AppLocalizations.of(context);
    var activeFilters = 0;
    if (_dateFilter != _NoteDateFilter.all) activeFilters++;
    if (_onlyFavorites) activeFilters++;
    if (_filterTagIds.isNotEmpty) activeFilters++;
    if (_searchQuery.isNotEmpty) activeFilters++;
    return CollectionSearchHeader(
      controller: _searchController,
      hintText: l10n.searchInNotes,
      onChanged: (v) => _searchDebouncer.call(() {
        if (mounted) setState(() => _searchQuery = v.toLowerCase());
      }),
      onCleared: () {
        _searchDebouncer.cancel();
        setState(() => _searchQuery = '');
      },
      actions: [
        CollectionToolbarButton(
          icon: _isGridView
              ? Icons.view_agenda_outlined
              : Icons.grid_view_rounded,
          label: _isGridView ? l10n.listView : l10n.gridView,
          isActive: !_isGridView,
          onTap: _toggleView,
        ),
        CollectionToolbarButton(
          icon: Icons.filter_alt_outlined,
          label: l10n.filter,
          isActive: activeFilters > 0,
          badgeCount: activeFilters,
          onTap: () => _showFilterSheet(context),
        ),
      ],
      activeFilters: _buildFilterChips(context),
      onClearFilters: _clearFilters,
      clearLabel: l10n.clear,
    );
  }

  void _toggleView() {
    final next = !_isGridView;
    setState(() => _isGridView = next);
    context.read<SettingsProvider>().setScreenDefault(
      'notes_view',
      next ? 'grid' : 'list',
    );
  }

  Future<void> _showFilterSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    var localDateFilter = _dateFilter;
    var localSort = _sortOption;
    var localOnlyFavorites = _onlyFavorites;

    final action = await showCollectionFilterSheet(
      context,
      builder: (setModalState) {
        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.event_rounded,
              title: l10n.dateLabel,
              actionLabel: l10n.all,
              onAction: () =>
                  setModalState(() => localDateFilter = _NoteDateFilter.all),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  CollectionFilterOptionChip(
                    label: l10n.all,
                    color: colors.accent,
                    selected: localDateFilter == _NoteDateFilter.all,
                    onTap: () => setModalState(
                      () => localDateFilter = _NoteDateFilter.all,
                    ),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.today,
                    color: colors.orange,
                    selected: localDateFilter == _NoteDateFilter.today,
                    onTap: () => setModalState(
                      () => localDateFilter = _NoteDateFilter.today,
                    ),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.thisWeek,
                    color: colors.blue,
                    selected: localDateFilter == _NoteDateFilter.thisWeek,
                    onTap: () => setModalState(
                      () => localDateFilter = _NoteDateFilter.thisWeek,
                    ),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.thisMonth,
                    color: colors.green,
                    selected: localDateFilter == _NoteDateFilter.thisMonth,
                    onTap: () => setModalState(
                      () => localDateFilter = _NoteDateFilter.thisMonth,
                    ),
                  ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.tune_rounded,
              title: l10n.extraFilters,
              child: CollectionFilterSwitch(
                title: l10n.favoritesOnly,
                value: localOnlyFavorites,
                onChanged: (value) =>
                    setModalState(() => localOnlyFavorites = value),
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
                    label: l10n.itemUpdated,
                    color: colors.accent,
                    selected: localSort == SortOption.updatedAt,
                    onTap: () =>
                        setModalState(() => localSort = SortOption.updatedAt),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.itemCreated,
                    color: colors.accent,
                    selected: localSort == SortOption.createdAt,
                    onTap: () =>
                        setModalState(() => localSort = SortOption.createdAt),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.sortTitle,
                    color: colors.accent,
                    selected: localSort == SortOption.title,
                    onTap: () =>
                        setModalState(() => localSort = SortOption.title),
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
      _dateFilter = localDateFilter;
      _sortOption = localSort;
      _onlyFavorites = localOnlyFavorites;
    });
  }

  Widget _buildListSliver(
    List<Note> pageNotes,
    NotesProvider provider, {
    String keyName = 'list',
  }) {
    return SliverList(
      key: ValueKey(keyName),
      delegate: SliverChildBuilderDelegate((context, index) {
        final note = pageNotes[index];
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: _buildNoteCard(note, provider),
        );
      }, childCount: pageNotes.length),
    );
  }

  Widget _buildMasonrySliver(
    List<Note> pageNotes,
    NotesProvider provider, {
    String keyName = 'grid',
  }) {
    return SliverToBoxAdapter(
      key: ValueKey(keyName),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 600
                ? 3
                : 2;
            final buckets = List.generate(columns, (_) => <Note>[]);
            final heights = List<double>.filled(columns, 0);
            for (final note in pageNotes) {
              var shortest = 0;
              for (var index = 1; index < columns; index++) {
                if (heights[index] < heights[shortest]) shortest = index;
              }
              buckets[shortest].add(note);
              heights[shortest] += _estimatedNoteHeight(note);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < columns; index++) ...[
                  if (index > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      children: [
                        for (final note in buckets[index])
                          _buildNoteCard(note, provider, grid: true),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  double _estimatedNoteHeight(Note note) {
    final titleLines = note.title.isEmpty
        ? 0
        : (note.title.length / 20).ceil().clamp(1, 3);
    final contentLines = note.content.isEmpty
        ? 0
        : (note.content.length / 24).ceil().clamp(1, 8);
    return 45 +
        titleLines * 20 +
        contentLines * 17 +
        (note.tags.isNotEmpty ? 16 : 0);
  }

  Future<void> _changeNoteColor(Note note, NotesProvider provider) async {
    final value = await showNoteColorPickerSheet(
      context,
      selectedValue: note.colorValue,
    );
    if (value == null || !mounted) return;
    await provider.updateNote(note.copyWith(colorValue: value));
  }

  Widget _buildNoteCard(
    Note note,
    NotesProvider provider, {
    bool grid = false,
  }) {
    return NoteCard(
      note: note,
      grid: grid,
      searchQuery: _searchQuery,
      isSelected: _selectedNoteIds.contains(note.id),
      onSelect: _selectionMode ? (v) => _toggleSelection(note.id) : null,
      onTap: () =>
          Navigator.pushNamed(context, '/note-detail', arguments: note.id),
      onLongPress: () {
        setState(() {
          if (!_selectionMode) _selectionMode = true;
          _selectedNoteIds.add(note.id);
        });
      },
      onDelete: _selectionMode
          ? null
          : () => _deleteNoteWithUndo(context, provider, note),
      onTogglePin: _selectionMode ? null : () => provider.togglePin(note.id),
      onCopyContent: _selectionMode ? null : () => _copyNoteContent(note),
      onShare: _selectionMode ? null : () => _shareNote(note),
      onDuplicate: _selectionMode ? null : () => _duplicateNote(provider, note),
      onEdit: _selectionMode
          ? null
          : () => Navigator.pushNamed(context, '/note', arguments: note.id),
      onToggleFavorite: _selectionMode
          ? null
          : () => provider.toggleFavorite(note.id),
      onSharePdf: _selectionMode
          ? null
          : () => SingleItemPdfExporter.shareNotePdf(note),
      onMoveToNotebook: _selectionMode
          ? null
          : () => _showMoveSingleDialog(context, provider, note),
      onChangeColor: _selectionMode
          ? null
          : () => _changeNoteColor(note, provider),
      onTagTap: (tagId) => setState(() {
        if (_filterTagIds.contains(tagId)) {
          _filterTagIds.remove(tagId);
        } else {
          _filterTagIds.add(tagId);
        }
      }),
    );
  }
}

class _NotebookChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _NotebookChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.16) : colors.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.45)
                  : colors.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
