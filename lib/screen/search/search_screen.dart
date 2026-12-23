// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../core/navigation.dart';
import '../../providers/books_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/gym_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/medications_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/parking_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/trips_provider.dart';
import '../../screen/books/book_detail_screen.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../screen/gym/gym_screen.dart';
import '../../screen/media/media_detail_screen.dart';
import '../../screen/games/game_detail_screen.dart';
import '../../screen/medications/medications_screen.dart';
import '../../screen/parking/parking_screen.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/search_field.dart';
import '../../widgets/app_chrome.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with RouteAware {
  static const int _resultsPage = 25;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final List<ChangeNotifier> _watchedProviders = [];
  int _visibleResults = _resultsPage;
  bool _showAllCategories = false;
  bool _waitingForData = false;
  bool _dataDirty = false;
  late final SearchProvider _searchProvider;
  ModalRoute<dynamic>? _route;
  Future<void>? _pendingDataLoad;

  @override
  void initState() {
    super.initState();
    _searchProvider = context.read<SearchProvider>();
    final settings = context.read<SettingsProvider>();
    _searchProvider.setRecentSearches(settings.recentSearches);
    _searchProvider.onRecentSearchesChanged = (searches) {
      if (!mounted) return;
      unawaited(context.read<SettingsProvider>().setRecentSearches(searches));
    };
    _watchDataProviders();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_ensureSearchDataLoaded());
    });
  }

  void _watchDataProviders() {
    void watch(ChangeNotifier provider) {
      provider.addListener(_markDataDirty);
      _watchedProviders.add(provider);
    }

    watch(context.read<TasksProvider>());
    watch(context.read<ProjectsProvider>());
    watch(context.read<NotesProvider>());
    watch(context.read<TagsProvider>());
    watch(context.read<GoalsProvider>());
    watch(context.read<DiaryProvider>());
    watch(context.read<EventsProvider>());
    watch(context.read<BooksProvider>());
    watch(context.read<MediaProvider>());
    watch(context.read<GameProvider>());
    watch(context.read<TripsProvider>());
    watch(context.read<ParkingProvider>());
    watch(context.read<MedicationsProvider>());
    watch(context.read<GymProvider>());
    watch(context.read<FinanceProvider>());
  }

  void _markDataDirty() {
    _dataDirty = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && !identical(route, _route)) {
      if (_route != null) appRouteObserver.unsubscribe(this);
      _route = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    // A detail screen may have edited or deleted a record. Only rebuild the
    // cached corpus when a provider actually changed while we were away.
    if (!_dataDirty) return;
    _dataDirty = false;
    _searchProvider.invalidateIndex();
    if (!mounted) return;
    final query = _searchController.text;
    if (query.trim().isNotEmpty || _searchProvider.filter != SearchFilter.all) {
      _onSearch(query);
    }
  }

  bool get _searchDataLoaded =>
      context.read<TasksProvider>().isLoaded &&
      context.read<ProjectsProvider>().isLoaded &&
      context.read<NotesProvider>().isLoaded &&
      context.read<TagsProvider>().isLoaded &&
      context.read<GoalsProvider>().isLoaded &&
      context.read<DiaryProvider>().isLoaded &&
      context.read<EventsProvider>().isLoaded &&
      context.read<BooksProvider>().isLoaded &&
      context.read<MediaProvider>().isLoaded &&
      context.read<GameProvider>().isLoaded &&
      context.read<TripsProvider>().isLoaded &&
      context.read<ParkingProvider>().isLoaded &&
      context.read<MedicationsProvider>().isLoaded &&
      context.read<GymProvider>().isLoaded &&
      context.read<FinanceProvider>().isLoaded;

  /// Background startup loads are not awaited before Home opens. Searching
  /// before they finish would cache an index missing whole collections, so the
  /// first search waits for whichever providers are still loading.
  Future<void> _ensureSearchDataLoaded() {
    return _pendingDataLoad ??=
        Future.wait<void>([
              if (!context.read<TasksProvider>().isLoaded)
                context.read<TasksProvider>().loadTasks(),
              if (!context.read<ProjectsProvider>().isLoaded)
                context.read<ProjectsProvider>().loadProjects(),
              if (!context.read<NotesProvider>().isLoaded)
                context.read<NotesProvider>().loadNotes(),
              if (!context.read<TagsProvider>().isLoaded)
                context.read<TagsProvider>().loadTags(),
              if (!context.read<GoalsProvider>().isLoaded)
                context.read<GoalsProvider>().loadGoals(),
              if (!context.read<DiaryProvider>().isLoaded)
                context.read<DiaryProvider>().loadEntries(),
              if (!context.read<EventsProvider>().isLoaded)
                context.read<EventsProvider>().loadEvents(),
              if (!context.read<BooksProvider>().isLoaded)
                context.read<BooksProvider>().loadItems(),
              if (!context.read<MediaProvider>().isLoaded)
                context.read<MediaProvider>().loadItems(),
              if (!context.read<GameProvider>().isLoaded)
                context.read<GameProvider>().loadItems(),
              if (!context.read<TripsProvider>().isLoaded)
                context.read<TripsProvider>().loadTrips(),
              if (!context.read<ParkingProvider>().isLoaded)
                context.read<ParkingProvider>().loadRecords(),
              if (!context.read<MedicationsProvider>().isLoaded)
                context.read<MedicationsProvider>().loadItems(),
              if (!context.read<GymProvider>().isLoaded)
                context.read<GymProvider>().loadEntries(),
              if (!context.read<FinanceProvider>().isLoaded)
                context.read<FinanceProvider>().loadTransactions(),
            ])
            .then<void>((_) {})
            .catchError((_) {})
            .whenComplete(() => _pendingDataLoad = null);
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    for (final provider in _watchedProviders) {
      provider.removeListener(_markDataDirty);
    }
    _watchedProviders.clear();
    _searchProvider.onRecentSearchesChanged = null;
    // The index is a full lowercased copy of the note and diary corpus; do
    // not keep it alive after the search screen is gone.
    _searchProvider.releaseIndex();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    if (!mounted) return;
    if (!_searchDataLoaded) {
      final pending = _ensureSearchDataLoaded();
      if (!_waitingForData) {
        setState(() => _waitingForData = true);
        unawaited(
          pending.then((_) {
            if (!mounted) return;
            setState(() => _waitingForData = false);
            if (!_searchDataLoaded) return;
            _dataDirty = false;
            _searchProvider.invalidateIndex();
            _onSearch(_searchController.text);
          }),
        );
      }
      return;
    }
    _waitingForData = false;
    if (_dataDirty) {
      _dataDirty = false;
      _searchProvider.invalidateIndex();
    }
    _visibleResults = _resultsPage;
    final search = _searchProvider;
    final tasks = context.read<TasksProvider>().tasks;
    final projects = context.read<ProjectsProvider>().projects;
    final notes = context.read<NotesProvider>().notes;
    final goals = context.read<GoalsProvider>().goals;
    final diaryEntries = context.read<DiaryProvider>().entries;
    final events = context.read<EventsProvider>().events;
    final books = context.read<BooksProvider>().items;
    final mediaItems = context.read<MediaProvider>().items;
    final gameItems = context.read<GameProvider>().items;
    final trips = context.read<TripsProvider>().trips;
    final parkingRecords = context.read<ParkingProvider>().records;
    final medications = context.read<MedicationsProvider>().items;
    final gymEntries = context.read<GymProvider>().entries;
    final financeTransactions = context.read<FinanceProvider>().transactions;
    final tagNames = {
      for (final tag in context.read<TagsProvider>().tags) tag.id: tag.name,
    };

    search.search(
      query: query,
      tasks: tasks,
      projects: projects,
      notes: notes,
      goals: goals,
      diaryEntries: diaryEntries,
      events: events,
      books: books,
      mediaItems: mediaItems,
      gameItems: gameItems,
      trips: trips,
      parkingRecords: parkingRecords,
      medications: medications,
      gymEntries: gymEntries,
      financeTransactions: financeTransactions,
      tagNames: tagNames,
    );
  }

  /// Reloads every collection a search can hit, then runs the current query
  /// again so the results reflect what was just read from storage.
  Future<void> _refreshAll() async {
    _dataDirty = false;
    await Future.wait([
      context.read<TasksProvider>().loadTasks(force: true),
      context.read<ProjectsProvider>().loadProjects(force: true),
      context.read<NotesProvider>().loadNotes(force: true),
      context.read<TagsProvider>().loadTags(force: true),
      context.read<GoalsProvider>().loadGoals(force: true),
      context.read<DiaryProvider>().loadEntries(force: true),
      context.read<EventsProvider>().loadEvents(force: true),
      context.read<BooksProvider>().loadItems(force: true),
      context.read<MediaProvider>().loadItems(force: true),
      context.read<GameProvider>().loadItems(force: true),
      context.read<TripsProvider>().loadTrips(force: true),
      context.read<ParkingProvider>().loadRecords(force: true),
      context.read<MedicationsProvider>().loadItems(force: true),
      context.read<GymProvider>().loadEntries(force: true),
      context.read<FinanceProvider>().loadTransactions(force: true),
    ]);
    _dataDirty = false;
    if (!mounted) return;
    _searchProvider.invalidateIndex();
    _onSearch(_searchController.text);
  }

  void _clearQuery() {
    _searchController.clear();
    _searchProvider.clearQuery();
    _visibleResults = _resultsPage;
    _searchFocusNode.requestFocus();
    setState(() {});
  }

  void _setQuery(String text) {
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
    _onSearch(text);
  }

  void _runRecentSearch(String query) {
    _searchController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _searchProvider.setFilter(SearchFilter.all);
    setState(() {});
    _onSearch(query);
  }

  void _applyFilter(SearchFilter filter) {
    if (_searchProvider.filter == filter) return;
    _searchProvider.setFilter(filter);
    _visibleResults = _resultsPage;
    final query = _searchController.text;
    if (query.trim().isEmpty) {
      if (filter == SearchFilter.all) {
        _searchProvider.clearQuery();
      } else {
        _onSearch('');
      }
    }
    setState(() {});
  }

  Future<void> _showFilterSheet() async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final options = _filterOptions(l10n);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.searchFilterCategory,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.45,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in options)
                        _FilterChip(
                          label: option.label,
                          selected: _searchProvider.filter == option.filter,
                          leadingIcon: Icons.check_rounded,
                          onSelected: () {
                            Navigator.pop(sheetContext);
                            _applyFilter(option.filter);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_SearchCategory> _filterOptions(AppLocalizations l10n) => [
    _SearchCategory(
      label: l10n.searchAllTypes,
      icon: Icons.apps_rounded,
      filter: SearchFilter.all,
      types: const [],
    ),
    ..._categories(l10n),
  ];

  List<_SearchCategory> _categories(AppLocalizations l10n) => [
    _SearchCategory(
      label: l10n.searchTypeTask,
      icon: Icons.checklist_rounded,
      filter: SearchFilter.tasks,
      types: const ['task'],
    ),
    _SearchCategory(
      label: l10n.searchTypeProject,
      icon: Icons.folder_outlined,
      filter: SearchFilter.projects,
      types: const ['project'],
    ),
    _SearchCategory(
      label: l10n.searchCategoryDiaryNotes,
      icon: Icons.book_outlined,
      filter: SearchFilter.diaryNotes,
      types: const ['diary', 'note'],
    ),
    _SearchCategory(
      label: l10n.searchTypeEvent,
      icon: Icons.event_outlined,
      filter: SearchFilter.events,
      types: const ['event'],
    ),
    _SearchCategory(
      label: l10n.searchCategoryBooksMedia,
      icon: Icons.menu_book_outlined,
      filter: SearchFilter.booksMedia,
      types: const ['book', 'media'],
    ),
    _SearchCategory(
      label: l10n.searchTypeFinance,
      icon: Icons.account_balance_wallet_outlined,
      filter: SearchFilter.finance,
      types: const ['finance'],
    ),
    _SearchCategory(
      label: l10n.searchTypeGoal,
      icon: Icons.track_changes_outlined,
      filter: SearchFilter.goals,
      types: const ['goal'],
    ),
    _SearchCategory(
      label: l10n.searchTypeGame,
      icon: Icons.sports_esports_outlined,
      filter: SearchFilter.games,
      types: const ['game'],
    ),
    _SearchCategory(
      label: l10n.searchTypeTrip,
      icon: Icons.flight_takeoff_outlined,
      filter: SearchFilter.trips,
      types: const ['trip'],
    ),
    _SearchCategory(
      label: l10n.navParking,
      icon: Icons.local_parking_outlined,
      filter: SearchFilter.parking,
      types: const ['parking'],
    ),
    _SearchCategory(
      label: l10n.navMedications,
      icon: Icons.medication_outlined,
      filter: SearchFilter.medications,
      types: const ['medication'],
    ),
    _SearchCategory(
      label: l10n.navGym,
      icon: Icons.fitness_center_outlined,
      filter: SearchFilter.gym,
      types: const ['gym'],
    ),
  ];

  _SearchCategory? _categoryForFilter(
    SearchFilter filter,
    AppLocalizations l10n,
  ) {
    if (filter == SearchFilter.all) return null;
    for (final category in _categories(l10n)) {
      if (category.filter == filter) return category;
    }
    return null;
  }

  List<_OperatorChoice> _typeChoices(AppLocalizations l10n) {
    final spanish = Localizations.localeOf(context).languageCode == 'es';
    String value(String en, String es) => spanish ? es : en;
    return [
      _OperatorChoice(
        label: l10n.searchTypeTask,
        value: value('task', 'tarea'),
        icon: Icons.checklist_rounded,
      ),
      _OperatorChoice(
        label: l10n.searchTypeProject,
        value: value('project', 'proyecto'),
        icon: Icons.folder_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeNote,
        value: value('note', 'nota'),
        icon: Icons.sticky_note_2_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeGoal,
        value: value('goal', 'objetivo'),
        icon: Icons.track_changes_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeDiary,
        value: value('diary', 'diario'),
        icon: Icons.auto_stories_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeEvent,
        value: value('event', 'evento'),
        icon: Icons.event_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeBook,
        value: value('book', 'libro'),
        icon: Icons.menu_book_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeMedia,
        value: value('media', 'media'),
        icon: Icons.movie_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeGame,
        value: value('game', 'juego'),
        icon: Icons.sports_esports_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeTrip,
        value: value('trip', 'viaje'),
        icon: Icons.flight_takeoff_outlined,
      ),
      _OperatorChoice(
        label: l10n.navParking,
        value: value('parking', 'aparcamiento'),
        icon: Icons.local_parking_outlined,
      ),
      _OperatorChoice(
        label: l10n.navMedications,
        value: value('medication', 'medicamento'),
        icon: Icons.medication_outlined,
      ),
      _OperatorChoice(
        label: l10n.navGym,
        value: value('gym', 'gimnasio'),
        icon: Icons.fitness_center_outlined,
      ),
      _OperatorChoice(
        label: l10n.searchTypeFinance,
        value: value('finance', 'finanzas'),
        icon: Icons.account_balance_wallet_outlined,
      ),
    ];
  }

  List<_OperatorChoice> _statusChoices(AppLocalizations l10n) => [
    _OperatorChoice(label: l10n.statusPending, value: 'pending'),
    _OperatorChoice(label: l10n.statusInProgress, value: 'inProgress'),
    _OperatorChoice(label: l10n.statusCompleted, value: 'completed'),
    _OperatorChoice(label: l10n.statusCancelled, value: 'cancelled'),
    _OperatorChoice(label: l10n.active, value: 'active'),
    _OperatorChoice(label: l10n.paused, value: 'paused'),
    _OperatorChoice(label: l10n.bookStatusReading, value: 'reading'),
    _OperatorChoice(label: l10n.mediaStatusWatching, value: 'watching'),
    _OperatorChoice(label: l10n.mediaStatusDropped, value: 'dropped'),
  ];

  List<_OperatorChoice> _linkChoices(AppLocalizations l10n) => [
    _OperatorChoice(
      label: l10n.searchTypeTask,
      value: 'task',
      icon: Icons.checklist_rounded,
    ),
    _OperatorChoice(
      label: l10n.searchTypeProject,
      value: 'project',
      icon: Icons.folder_outlined,
    ),
    _OperatorChoice(
      label: l10n.searchTypeNote,
      value: 'note',
      icon: Icons.sticky_note_2_outlined,
    ),
    _OperatorChoice(
      label: l10n.searchTypeGoal,
      value: 'goal',
      icon: Icons.track_changes_outlined,
    ),
    _OperatorChoice(
      label: l10n.searchAny,
      value: 'any',
      icon: Icons.link_rounded,
    ),
  ];

  Map<_OperatorKind, _OperatorSpec> _operatorSpecs(AppLocalizations l10n) => {
    _OperatorKind.type: _OperatorSpec(
      kind: _OperatorKind.type,
      aliases: r'type|tipo',
      label: l10n.searchOperatorType,
      title: l10n.type,
    ),
    _OperatorKind.tag: _OperatorSpec(
      kind: _OperatorKind.tag,
      aliases: r'tag|etiqueta',
      label: l10n.searchOperatorTag,
      title: l10n.tag,
    ),
    _OperatorKind.status: _OperatorSpec(
      kind: _OperatorKind.status,
      aliases: r'status|estado',
      label: l10n.searchOperatorStatus,
      title: l10n.status,
    ),
    _OperatorKind.linked: _OperatorSpec(
      kind: _OperatorKind.linked,
      aliases:
          r'linked|enlace|enlaces|relacionado|relacionada|relacionados|relacionadas',
      label: l10n.searchOperatorLinked,
      title: l10n.searchLinkedTo,
    ),
    _OperatorKind.before: _OperatorSpec(
      kind: _OperatorKind.before,
      aliases: r'before|antes',
      label: l10n.searchOperatorBefore,
      title: l10n.searchBeforeDate,
    ),
    _OperatorKind.after: _OperatorSpec(
      kind: _OperatorKind.after,
      aliases: r'after|despues|después',
      label: l10n.searchOperatorAfter,
      title: l10n.searchAfterDate,
    ),
    _OperatorKind.on: _OperatorSpec(
      kind: _OperatorKind.on,
      aliases: r'on|dia|día',
      label: l10n.searchOperatorOn,
      title: l10n.searchOnDate,
    ),
  };

  bool _hasOperator(String query, String aliases) =>
      RegExp('(^|\\s)(?:$aliases):', caseSensitive: false).hasMatch(query);

  void _onOperatorTapped(_OperatorSpec spec) {
    final l10n = AppLocalizations.of(context);
    switch (spec.kind) {
      case _OperatorKind.type:
        unawaited(_showChoiceSheet(spec, _typeChoices(l10n)));
      case _OperatorKind.status:
        unawaited(_showChoiceSheet(spec, _statusChoices(l10n)));
      case _OperatorKind.linked:
        unawaited(_showChoiceSheet(spec, _linkChoices(l10n)));
      case _OperatorKind.tag:
        final seen = <String>{};
        final choices = <_OperatorChoice>[];
        for (final tag in context.read<TagsProvider>().tags) {
          final name = tag.name.trim();
          if (name.isEmpty || !seen.add(name)) continue;
          choices.add(
            _OperatorChoice(
              label: name,
              value: name,
              icon: Icons.label_outline_rounded,
            ),
          );
        }
        unawaited(
          _showChoiceSheet(spec, choices, emptyMessage: l10n.searchNoTags),
        );
      case _OperatorKind.before:
      case _OperatorKind.after:
      case _OperatorKind.on:
        unawaited(_pickOperatorDate(spec));
    }
  }

  Future<void> _showChoiceSheet(
    _OperatorSpec spec,
    List<_OperatorChoice> choices, {
    String? emptyMessage,
  }) async {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final listHeight = (choices.length * 48.0).clamp(
      48.0,
      MediaQuery.sizeOf(context).height * 0.45,
    );
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  spec.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            if (choices.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Text(
                  emptyMessage ?? l10n.noData,
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              )
            else
              SizedBox(
                height: listHeight,
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: choices.length,
                  itemBuilder: (context, index) {
                    final choice = choices[index];
                    return ListTile(
                      dense: true,
                      leading: choice.icon == null
                          ? null
                          : Icon(
                              choice.icon,
                              size: 20,
                              color: colors.accentText,
                            ),
                      title: Text(
                        choice.label,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textPrimary,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _applyOperator(spec, choice.value);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickOperatorDate(_OperatorSpec spec) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: spec.title,
    );
    if (picked == null || !mounted) return;
    _applyOperator(spec, FormatPrefs.formatDate(picked));
  }

  void _applyOperator(_OperatorSpec spec, String value) {
    final cleanValue = value.replaceAll('"', '').trim();
    if (cleanValue.isEmpty) return;
    final formatted = RegExp(r'\s').hasMatch(cleanValue)
        ? '"$cleanValue"'
        : cleanValue;
    final current = _searchController.text;
    final without = current.replaceAll(
      RegExp(
        '(^|\\s)(?:${spec.aliases}):\\s*(?:"[^"]*"|\\S*)',
        caseSensitive: false,
      ),
      ' ',
    );
    final cleaned = without.replaceAll(RegExp(r'\s+'), ' ').trim();
    final token = '${spec.label}$formatted';
    _setQuery(cleaned.isEmpty ? token : '$cleaned $token');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: colors.scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        leadingWidth: 44,
        leading: IconButton(
          icon: Icon(
            Icons.chevron_left_rounded,
            size: 30,
            color: colors.textPrimary,
          ),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: _buildSearchField(l10n, colors),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Consumer<SearchProvider>(
          builder: (context, search, _) {
            final hasFilter = search.filter != SearchFilter.all;
            final typing = _searchController.text.trim().isNotEmpty;
            final waitingData = _waitingForData && (typing || hasFilter);
            final showInitial =
                search.query.isEmpty && !hasFilter && !waitingData;
            final isEmpty = search.results.isEmpty;
            return Column(
              children: [
                _buildOperatorChips(l10n, colors),
                if (hasFilter) _buildActiveFilterRow(search, l10n, colors),
                if (search.isSearching || waitingData)
                  const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: showInitial
                      ? _buildInitialState(search)
                      : waitingData || (search.isSearching && isEmpty)
                      ? const Center(child: CircularProgressIndicator())
                      : isEmpty
                      ? _buildEmptyState(search)
                      : _buildResults(search),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n, BrainColors colors) {
    final radius = BorderRadius.circular(BrainRadius.scale(14));
    final outline = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: colors.border),
    );
    return SizedBox(
      height: 48,
      child: TextField(
        selectAllOnFocus: false,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        controller: _searchController,
        focusNode: _searchFocusNode,
        autofocus: true,
        onChanged: (value) {
          setState(() {});
          _onSearch(value);
        },
        style: TextStyle(fontSize: 15, color: colors.textPrimary),
        decoration: InputDecoration(
          hintText: l10n.searchFieldHint,
          hintStyle: TextStyle(fontSize: 15, color: colors.textTertiary),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 22,
            color: colors.textSecondary,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 42,
            minHeight: 48,
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _clearQuery,
                tooltip: l10n.clearSearch,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 38, minHeight: 44),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
              Container(width: 1, height: 22, color: colors.border),
              Consumer<SearchProvider>(
                builder: (context, search, _) => IconButton(
                  onPressed: _showFilterSheet,
                  tooltip: l10n.filter,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: search.filter != SearchFilter.all
                        ? colors.accent
                        : colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 78,
            minHeight: 48,
          ),
          filled: true,
          fillColor: colors.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          border: outline,
          enabledBorder: outline,
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: colors.accent, width: 1.6),
          ),
        ),
      ),
    );
  }

  Widget _buildOperatorChips(AppLocalizations l10n, BrainColors colors) {
    final specs = _operatorSpecs(l10n);
    final query = _searchController.text;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
        child: Row(
          children: [
            for (final entry in specs.entries) ...[
              if (entry.key != specs.keys.first) const SizedBox(width: 8),
              _FilterChip(
                label: entry.value.label,
                selected: _hasOperator(query, entry.value.aliases),
                leadingIcon: Icons.check_rounded,
                onSelected: () => _onOperatorTapped(entry.value),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActiveFilterRow(
    SearchProvider search,
    AppLocalizations l10n,
    BrainColors colors,
  ) {
    final category = _categoryForFilter(search.filter, l10n);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: _FilterChip(
          label: category?.label ?? l10n.searchAllTypes,
          selected: true,
          leadingIcon: category?.icon,
          trailingIcon: Icons.close_rounded,
          onSelected: () => _applyFilter(SearchFilter.all),
        ),
      ),
    );
  }

  Widget _buildInitialState(SearchProvider search) {
    final l10n = AppLocalizations.of(context);
    final recent = search.recentSearches;
    final categories = _categories(l10n);
    final visibleCategories = _showAllCategories
        ? categories
        : categories.take(6).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        AppSearchEmptyState(
          icon: Icons.search_rounded,
          title: l10n.searchEmptyTitle,
          message: l10n.searchScopeHint,
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 24),
          _buildSectionHeader(
            title: l10n.searchRecentTitle,
            actionLabel: l10n.searchClearAll,
            onAction: () => search.clearRecentSearches(),
          ),
          const SizedBox(height: 2),
          ...recent.take(8).map(_buildRecentTile),
        ],
        const SizedBox(height: 24),
        _buildSectionHeader(
          title: l10n.categories,
          actionLabel: _showAllCategories
              ? l10n.searchViewLess
              : l10n.searchViewAll,
          onAction: () =>
              setState(() => _showAllCategories = !_showAllCategories),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final category in visibleCategories)
                  SizedBox(
                    width: cardWidth,
                    child: _buildCategoryCard(category),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final colors = BrainColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.accentText,
              letterSpacing: -0.1,
            ),
          ),
        ),
        _SectionActionButton(label: actionLabel, onTap: onAction),
      ],
    );
  }

  Widget _buildRecentTile(String query) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: InkWell(
        onTap: () => _runRecentSearch(query),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 20,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  query,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, color: colors.textPrimary),
                ),
              ),
              IconButton(
                onPressed: () =>
                    context.read<SearchProvider>().removeRecentSearch(query),
                tooltip: l10n.removeFromRecent,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(_SearchCategory category) {
    final colors = BrainColors.of(context);
    final selected = _searchProvider.filter == category.filter;
    return Material(
      color: selected ? colors.accent.withValues(alpha: 0.12) : colors.card,
      borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _applyFilter(category.filter),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
            border: Border.all(
              color: selected
                  ? colors.accent.withValues(alpha: 0.5)
                  : colors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(category.icon, size: 20, color: colors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(SearchProvider search) {
    final l10n = AppLocalizations.of(context);
    final queryText = search.queryText.isNotEmpty
        ? search.queryText
        : search.query;
    final category = _categoryForFilter(search.filter, l10n);
    final label = queryText.isNotEmpty ? queryText : (category?.label ?? '');
    return AppSearchEmptyState(
      icon: Icons.search_off_rounded,
      title: l10n.noResultsForQuery(label),
      message: l10n.financeNoResultsMsg,
      actionLabel: search.filter != SearchFilter.all
          ? l10n.searchShowAllResults
          : null,
      actionIcon: Icons.filter_alt_off_rounded,
      onAction: search.filter != SearchFilter.all
          ? () => _applyFilter(SearchFilter.all)
          : null,
    );
  }

  Widget _buildResults(SearchProvider search) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final results = search.results;
    final visible = results.take(_visibleResults).toList();
    final remaining = results.length - visible.length;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: 1 + visible.length + (remaining > 0 ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    l10n.resultsCount(results.length),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.textTertiary,
                    ),
                  ),
                );
              }
              final resultIndex = index - 1;
              if (resultIndex < visible.length) {
                return _buildResultTile(visible[resultIndex], search.queryText);
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _visibleResults += _resultsPage),
                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                    label: Text(l10n.searchLoadMore),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHighlightedText(String text, String query, TextStyle style) {
    final colors = BrainColors.of(context);
    final terms =
        query
            .split(RegExp(r'\s+'))
            .map(
              (term) => term.replaceAll(
                RegExp(r'^[^a-zA-Z0-9À-ÿ]+|[^a-zA-Z0-9À-ÿ]+$'),
                '',
              ),
            )
            .where((term) => term.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => b.length.compareTo(a.length));

    if (terms.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final pattern = RegExp(
      terms.map(RegExp.escape).join('|'),
      caseSensitive: false,
    );
    final spans = <TextSpan>[];
    final highlightStyle = style.copyWith(
      color: colors.accent,
      fontWeight: FontWeight.w800,
    );
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: text.substring(cursor, match.start), style: style),
        );
      }
      spans.add(TextSpan(text: match.group(0), style: highlightStyle));
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: style));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _snippetPreview(String text, String query) {
    final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    const maxLength = 120;
    if (clean.length <= maxLength) return clean;

    final terms = query
        .split(RegExp(r'\s+'))
        .map((term) => term.toLowerCase())
        .where((term) => term.isNotEmpty)
        .toList();
    final lower = clean.toLowerCase();
    var matchIndex = -1;
    for (final term in terms) {
      final index = lower.indexOf(term);
      if (index != -1 && (matchIndex == -1 || index < matchIndex)) {
        matchIndex = index;
      }
    }

    final start = matchIndex <= 36 ? 0 : matchIndex - 36;
    final end = (start + maxLength).clamp(0, clean.length).toInt();
    final prefix = start > 0 ? '…' : '';
    final suffix = end < clean.length ? '…' : '';
    return '$prefix${clean.substring(start, end)}$suffix';
  }

  Widget _buildResultTile(SearchResult result, String queryText) {
    final colors = BrainColors.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _typeColor(result.type).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(result.emoji, style: const TextStyle(fontSize: 18)),
          ),
        ),
        title: _buildHighlightedText(
          result.title,
          queryText,
          TextStyle(fontWeight: FontWeight.w500, color: colors.textPrimary),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHighlightedText(
              result.subtitle,
              queryText,
              TextStyle(fontSize: 12, color: colors.textTertiary),
            ),
            if (result.snippet.trim().isNotEmpty)
              _buildHighlightedText(
                _snippetPreview(result.snippet, queryText),
                queryText,
                TextStyle(
                  fontSize: 11,
                  color: colors.textTertiary,
                ),
              ),
          ],
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 14,
          color: colors.textTertiary,
        ),
        dense: true,
        onTap: () async {
          switch (result.type) {
            case 'task':
              Navigator.pushNamed(
                context,
                AppRoutes.taskDetail,
                arguments: result.id,
              );
              break;
            case 'project':
              Navigator.pushNamed(
                context,
                AppRoutes.projectDetail,
                arguments: result.id,
              );
              break;
            case 'note':
              Navigator.pushNamed(
                context,
                AppRoutes.noteEditor,
                arguments: result.id,
              );
              break;
            case 'goal':
              Navigator.pushNamed(
                context,
                AppRoutes.goalDetail,
                arguments: result.id,
              );
              break;
            case 'diary':
              Navigator.pushNamed(
                context,
                AppRoutes.diaryEntry,
                arguments: result.id,
              );
              break;
            case 'event':
              Navigator.pushNamed(
                context,
                AppRoutes.eventDetail,
                arguments: result.id,
              );
              break;
            case 'book':
              final books = context.read<BooksProvider>().items;
              final bookMatches = books.where((book) => book.id == result.id);
              if (bookMatches.isNotEmpty) {
                Navigator.push(
                  context,
                  appChromeRoute(
                    builder: (_) => BookDetailScreen(book: bookMatches.first),
                  ),
                );
              }
              break;
            case 'media':
              final mediaItems = context.read<MediaProvider>().items;
              final mediaMatches = mediaItems.where(
                (item) => item.id == result.id,
              );
              if (mediaMatches.isNotEmpty) {
                Navigator.push(
                  context,
                  appChromeRoute(
                    builder: (_) => MediaDetailScreen(item: mediaMatches.first),
                  ),
                );
              }
              break;
            case 'game':
              final gameItems = context.read<GameProvider>().items;
              final gameMatches = gameItems.where(
                (item) => item.id == result.id,
              );
              if (gameMatches.isNotEmpty) {
                Navigator.push(
                  context,
                  appChromeRoute(
                    builder: (_) => GameDetailScreen(item: gameMatches.first),
                  ),
                );
              }
              break;
            case 'trip':
              Navigator.pushNamed(
                context,
                AppRoutes.tripDetail,
                arguments: result.id,
              );
              break;
            case 'parking':
              final record = context.read<ParkingProvider>().getRecordById(
                result.id,
              );
              if (record != null) {
                Navigator.push(
                  context,
                  appChromeRoute<void>(
                    builder: (_) => ParkingDetailScreen(record: record),
                  ),
                );
              }
              break;
            case 'medication':
              final medicationsProvider = context.read<MedicationsProvider>();
              final medication = medicationsProvider.getById(result.id);
              if (medication != null) {
                final draft = await MedicationFormSheet.show(
                  context,
                  item: medication,
                  initialDay: medication.takenAt,
                );
                if (draft != null) {
                  medicationsProvider.updateIntake(
                    medication.copyWith(
                      name: draft.name,
                      kind: draft.kind,
                      dose: draft.dose,
                      method: draft.method,
                      takenAt: draft.takenAt,
                      notes: draft.notes,
                    ),
                  );
                }
              }
              break;
            case 'gym':
              final gymProvider = context.read<GymProvider>();
              final entry = gymProvider.getById(result.id);
              if (entry != null) {
                final draft = await GymFormSheet.show(context, entry: entry);
                if (draft != null) {
                  gymProvider.updateEntry(
                    entry.copyWith(
                      title: draft.title,
                      activity: draft.activity,
                      date: draft.date,
                      durationMinutes: draft.durationMinutes,
                      intensity: draft.intensity,
                      exercises: draft.exercises,
                      notes: draft.notes,
                    ),
                  );
                }
              }
              break;
            case 'finance':
              Navigator.push(
                context,
                appChromeRoute<void>(
                  builder: (_) =>
                      FinanceScreen(initialTransactionId: result.id),
                ),
              );
              break;
          }
        },
      ),
    );
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'task':
        return const Color(0xFF3B82F6);
      case 'project':
        return const Color(0xFFF59E0B);
      case 'note':
        return const Color(0xFF10B981);
      case 'goal':
        return const Color(0xFF9D4EDD);
      case 'diary':
        return const Color(0xFF8B5CF6);
      case 'event':
        return const Color(0xFF06B6D4);
      case 'book':
        return const Color(0xFFEAB308);
      case 'media':
        return const Color(0xFFEC4899);
      case 'game':
        return const Color(0xFF8B5CF6);
      case 'trip':
        return const Color(0xFF10B981);
      case 'parking':
        return const Color(0xFF06B6D4);
      case 'medication':
        return const Color(0xFFF59E0B);
      case 'gym':
        return const Color(0xFF3B82F6);
      case 'finance':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF9D4EDD);
    }
  }
}

class _SearchCategory {
  final String label;
  final IconData icon;
  final SearchFilter filter;
  final List<String> types;

  const _SearchCategory({
    required this.label,
    required this.icon,
    required this.filter,
    required this.types,
  });
}

class _SectionActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SectionActionButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final radius = BorderRadius.circular(BrainRadius.scale(8));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: colors.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.leadingIcon,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final chipColor = colors.accent;
    final radius = BorderRadius.circular(BrainRadius.scale(10));
    final foreground = selected
        ? colors.readableText(chipColor)
        : colors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onSelected,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? chipColor.withValues(alpha: 0.15) : colors.card,
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? chipColor.withValues(alpha: 0.5)
                  : colors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null && selected) ...[
                Icon(leadingIcon, size: 14, color: chipColor),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: foreground,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 4),
                Icon(trailingIcon, size: 14, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _OperatorKind { type, tag, status, linked, before, after, on }

class _OperatorSpec {
  final _OperatorKind kind;
  final String aliases;
  final String label;
  final String title;

  const _OperatorSpec({
    required this.kind,
    required this.aliases,
    required this.label,
    required this.title,
  });
}

class _OperatorChoice {
  final String label;
  final String value;
  final IconData? icon;

  const _OperatorChoice({required this.label, required this.value, this.icon});
}
