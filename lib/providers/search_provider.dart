// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/book.dart';
import '../models/diary_entry.dart';
import '../models/event.dart';
import '../models/finance_transaction.dart';
import '../models/goal.dart';
import '../models/gym_entry.dart';
import '../models/media_item.dart';
import '../models/game_item.dart';
import '../models/medication.dart';
import '../models/note.dart';
import '../models/parking_record.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../models/trip.dart';
import '../utils/event_type_labels.dart';
import '../utils/format_prefs.dart';
import '../utils/localization.dart';
import '../utils/search_text.dart';

class SearchResult {
  final String id;
  final String title;
  final String subtitle;
  final String type;
  final String emoji;
  final String snippet;
  final double relevance;

  const SearchResult({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.emoji,
    this.snippet = '',
    this.relevance = 1.0,
  });
}

class _ParsedSearchQuery {
  final String text;
  final Set<String> types;
  final Set<String> tags;
  final Set<String> statuses;
  final Set<String> links;
  final DateTime? before;
  final DateTime? after;
  final DateTime? on;
  final bool hasInvalidOperator;

  const _ParsedSearchQuery({
    required this.text,
    required this.types,
    required this.tags,
    required this.statuses,
    required this.links,
    required this.before,
    required this.after,
    required this.on,
    required this.hasInvalidOperator,
  });

  bool get hasConstraints =>
      text.isNotEmpty ||
      types.isNotEmpty ||
      tags.isNotEmpty ||
      statuses.isNotEmpty ||
      links.isNotEmpty ||
      before != null ||
      after != null ||
      on != null ||
      hasInvalidOperator;
}

enum SearchFilter {
  all,
  tasks,
  projects,
  notes,
  goals,
  diary,
  diaryNotes,
  events,
  books,
  media,
  booksMedia,
  games,
  trips,
  parking,
  medications,
  gym,
  finance,
}

/// Holds the latest data snapshot until the debounced search runs. Building
/// this index includes joining large note/diary bodies, so it should not happen
/// synchronously for every keystroke.
class _SearchIndexInput {
  const _SearchIndexInput({
    required this.tasks,
    required this.projects,
    required this.notes,
    required this.goals,
    required this.diaryEntries,
    required this.events,
    required this.books,
    required this.mediaItems,
    required this.gameItems,
    required this.trips,
    required this.parkingRecords,
    required this.medications,
    required this.gymEntries,
    required this.financeTransactions,
    required this.tagNames,
  });

  final List<Task> tasks;
  final List<Project> projects;
  final List<Note> notes;
  final List<Goal> goals;
  final List<DiaryEntry> diaryEntries;
  final List<Event> events;
  final List<Book> books;
  final List<MediaItem> mediaItems;
  final List<GameItem> gameItems;
  final List<Trip> trips;
  final List<ParkingRecord> parkingRecords;
  final List<Medication> medications;
  final List<GymEntry> gymEntries;
  final List<FinanceTransaction> financeTransactions;
  final Map<String, String> tagNames;
}

final _searchOperatorPattern = RegExp(
  r'(^|\s)(type|tipo|tag|etiqueta|status|estado|linked|enlace|enlaces|relacionado|relacionada|relacionados|relacionadas|before|antes|after|despues|después|on|dia|día):\s*(?:"([^"]*)"|(\S*))',
  caseSensitive: false,
);

String? _canonicalSearchType(String value) {
  switch (value.toLowerCase()) {
    case 'task':
    case 'tasks':
    case 'tarea':
    case 'tareas':
      return 'task';
    case 'project':
    case 'projects':
    case 'proyecto':
    case 'proyectos':
      return 'project';
    case 'note':
    case 'notes':
    case 'nota':
    case 'notas':
      return 'note';
    case 'goal':
    case 'goals':
    case 'objetivo':
    case 'objetivos':
      return 'goal';
    case 'diary':
    case 'journal':
    case 'diario':
      return 'diary';
    case 'event':
    case 'events':
    case 'evento':
    case 'eventos':
      return 'event';
    case 'book':
    case 'books':
    case 'libro':
    case 'libros':
      return 'book';
    case 'media':
    case 'tv':
    case 'cine':
    case 'pelicula':
    case 'películas':
    case 'peliculas':
    case 'serie':
    case 'series':
      return 'media';
    case 'game':
    case 'games':
    case 'videojuego':
    case 'videojuegos':
    case 'juego':
    case 'juegos':
      return 'game';
    case 'trip':
    case 'trips':
    case 'viaje':
    case 'viajes':
      return 'trip';
    case 'parking':
    case 'aparcamiento':
    case 'parkingrecord':
      return 'parking';
    case 'medication':
    case 'medications':
    case 'medicamento':
    case 'medicamentos':
    case 'medicina':
      return 'medication';
    case 'gym':
    case 'gimnasio':
    case 'workout':
    case 'entrenamiento':
      return 'gym';
    case 'finance':
    case 'finances':
    case 'finanzas':
      return 'finance';
    default:
      return null;
  }
}

String? _canonicalSearchStatus(String value) {
  switch (value.toLowerCase().replaceAll('-', '').replaceAll('_', '')) {
    case 'todo':
    case 'pending':
    case 'pendiente':
    case 'pendientes':
      return 'pending';
    case 'inprogress':
    case 'doing':
    case 'progress':
    case 'encurso':
    case 'enprogreso':
      return 'inProgress';
    case 'done':
    case 'completed':
    case 'complete':
    case 'hecho':
    case 'hecha':
    case 'completado':
    case 'completada':
      return 'completed';
    case 'cancelled':
    case 'canceled':
    case 'cancelado':
    case 'cancelada':
      return 'cancelled';
    case 'active':
    case 'activo':
    case 'activa':
      return 'active';
    case 'paused':
    case 'pause':
    case 'pausado':
    case 'pausada':
      return 'paused';
    case 'abandoned':
    case 'abandonado':
    case 'abandonada':
      return 'abandoned';
    case 'reading':
    case 'leyendo':
      return 'reading';
    case 'wanttoread':
    case 'toread':
    case 'porleer':
      return 'wantToRead';
    case 'watching':
    case 'viendo':
      return 'watching';
    case 'plantowatch':
    case 'towatch':
    case 'paraver':
      return 'planToWatch';
    case 'onhold':
    case 'enespera':
    case 'enpausa':
      return 'onHold';
    case 'dropped':
    case 'descartado':
    case 'descartada':
      return 'dropped';
    default:
      return null;
  }
}

String? _canonicalSearchLink(String value) {
  switch (value.toLowerCase()) {
    case 'task':
    case 'tasks':
    case 'tarea':
    case 'tareas':
      return 'task';
    case 'project':
    case 'projects':
    case 'proyecto':
    case 'proyectos':
      return 'project';
    case 'note':
    case 'notes':
    case 'nota':
    case 'notas':
      return 'note';
    case 'goal':
    case 'goals':
    case 'objetivo':
    case 'objetivos':
      return 'goal';
    case 'any':
    case 'all':
    case 'alguno':
    case 'alguna':
    case 'cualquiera':
      return 'any';
    default:
      return null;
  }
}

/// Reads a date written the way the user reads it: the configured pattern
/// comes first and the ISO form is always accepted.
DateTime? _parseSearchDate(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final configured = FormatPrefs.datePattern;
  final patterns = <String>{
    configured,
    configured.replaceAll('/', '-'),
    'yyyy-MM-dd',
    'yyyy/MM/dd',
  };
  for (final pattern in patterns) {
    try {
      return DateFormat(pattern).parseStrict(trimmed);
    } on FormatException {
      continue;
    }
  }
  return null;
}

_ParsedSearchQuery _parseSearchQuery(String raw) {
  final textParts = <String>[];
  final types = <String>{};
  final tags = <String>{};
  final statuses = <String>{};
  final links = <String>{};
  DateTime? before;
  DateTime? after;
  DateTime? on;
  var hasInvalidOperator = false;
  var cursor = 0;

  for (final match in _searchOperatorPattern.allMatches(raw)) {
    textParts.add(raw.substring(cursor, match.start));
    final operator = match.group(2)!.toLowerCase();
    final value = (match.group(3) ?? match.group(4) ?? '').trim();

    switch (operator) {
      case 'type':
      case 'tipo':
        final values = value.split(',');
        if (values.isEmpty) {
          hasInvalidOperator = true;
        } else {
          for (final typeValue in values) {
            final type = _canonicalSearchType(typeValue);
            if (type == null) {
              hasInvalidOperator = true;
            } else {
              types.add(type);
            }
          }
        }
        break;
      case 'tag':
      case 'etiqueta':
        final tag = normalizeSearchText(value.replaceFirst(RegExp(r'^#'), ''));
        if (tag.isEmpty) {
          hasInvalidOperator = true;
        } else {
          tags.add(tag);
        }
        break;
      case 'status':
      case 'estado':
        final values = value.split(',');
        if (values.isEmpty) {
          hasInvalidOperator = true;
        } else {
          for (final statusValue in values) {
            final status = _canonicalSearchStatus(statusValue);
            if (status == null) {
              hasInvalidOperator = true;
            } else {
              statuses.add(status);
            }
          }
        }
        break;
      case 'linked':
      case 'enlace':
      case 'enlaces':
      case 'relacionado':
      case 'relacionada':
      case 'relacionados':
      case 'relacionadas':
        final values = value.split(',');
        if (values.isEmpty) {
          hasInvalidOperator = true;
        } else {
          for (final linkValue in values) {
            final link = _canonicalSearchLink(linkValue);
            if (link == null) {
              hasInvalidOperator = true;
            } else {
              links.add(link);
            }
          }
        }
        break;
      case 'before':
      case 'antes':
        before = _parseSearchDate(value);
        hasInvalidOperator = before == null || hasInvalidOperator;
        break;
      case 'after':
      case 'despues':
      case 'después':
        after = _parseSearchDate(value);
        hasInvalidOperator = after == null || hasInvalidOperator;
        break;
      case 'on':
      case 'dia':
      case 'día':
        on = _parseSearchDate(value);
        hasInvalidOperator = on == null || hasInvalidOperator;
        break;
    }
    cursor = match.end;
  }
  textParts.add(raw.substring(cursor));

  return _ParsedSearchQuery(
    text: textParts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
    types: types,
    tags: tags,
    statuses: statuses,
    links: links,
    before: before,
    after: after,
    on: on,
    hasInvalidOperator: hasInvalidOperator,
  );
}

bool _matchesSearchDate(DateTime? value, _ParsedSearchQuery query) {
  if (value == null) return false;
  final day = DateTime(value.year, value.month, value.day);

  if (query.before != null && !day.isBefore(query.before!)) return false;
  if (query.after != null && day.isBefore(query.after!)) return false;
  if (query.on != null &&
      (day.year != query.on!.year ||
          day.month != query.on!.month ||
          day.day != query.on!.day)) {
    return false;
  }
  return true;
}

class SearchProvider extends ChangeNotifier {
  // Search rank and filtering still use titles, tags and metadata exactly.
  // Only the body copy kept for free-text matching is bounded so opening search
  // cannot duplicate a very large note/diary corpus in memory.
  // shortcut: body text past this per-item/total budget is not searchable by
  // content; upgrade to a persistent full-text index if that becomes required.
  static const int _maxIndexedBodyCharsPerItem = 16 * 1024;
  static const int _maxIndexedBodyCharsTotal = 4 * 1024 * 1024;
  // The snippet is shown in a list row, not used for matching. Keeping the
  // whole note here made the result list duplicate the corpus and could OOM.
  static const int _maxSnippetChars = 240;
  static const int _maxResults = 500;
  int _indexedBodyCharsRemaining = _maxIndexedBodyCharsTotal;

  String _query = '';
  Timer? _debounceTimer;
  SearchFilter _filter = SearchFilter.all;

  List<SearchResult> _allItems = [];
  Map<String, String> _searchableTextLower = {};
  Map<String, String> _titleLower = {};
  Map<String, Set<String>> _itemTagsLower = {};
  Map<String, Set<String>> _itemStates = {};
  Map<String, Set<String>> _itemLinks = {};
  Map<String, DateTime?> _itemDates = {};
  Map<String, String> _tagNames = const {};
  // Inverted index: token -> item positions. Secondary postings keep
  // operator-only queries (type:, tag:, status:, linked:, dates) proportional
  // to the matching slice instead of every item.
  Map<String, List<int>> _tokenPostings = {};
  Map<String, List<int>> _typePostings = {};
  Map<String, List<int>> _statePostings = {};
  Map<String, List<int>> _linkPostings = {};
  List<int> _anyLinkPostings = [];
  Map<String, List<int>> _tagPostings = {};
  List<(DateTime, int)> _datePostings = [];
  Map<String, List<int>> _dayPostings = {};
  final List<String> _recentSearches = [];
  _SearchIndexInput? _pendingIndexInput;
  bool _indexReady = false;
  bool _isSearching = false;

  /// Called whenever the recent-search list changes so the screen can persist
  /// it (the provider itself has no access to settings storage).
  void Function(List<String> searches)? onRecentSearchesChanged;

  String get query => _query;
  String get queryText => _parseSearchQuery(_query).text;
  bool get isSearching => _isSearching;
  List<SearchResult> get results => _results;
  SearchFilter get filter => _filter;
  List<String> get recentSearches => List.unmodifiable(_recentSearches);

  /// Replaces the recent-search list, for example when loading it from
  /// settings. Does not invoke [onRecentSearchesChanged].
  void setRecentSearches(Iterable<String> searches) {
    final cleaned = _cleanRecentSearches(searches);
    if (_sameSearches(cleaned, _recentSearches)) return;
    _recentSearches
      ..clear()
      ..addAll(cleaned);
    notifyListeners();
  }

  static List<String> _cleanRecentSearches(Iterable<String> searches) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in searches) {
      final value = raw.trim();
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
      if (result.length == 10) break;
    }
    return result;
  }

  static bool _sameSearches(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _notifyRecentSearchesChanged() {
    onRecentSearchesChanged?.call(List.unmodifiable(_recentSearches));
  }

  List<SearchResult> _resultsList = [];
  Set<String> _resultTypes = const {};
  Map<String, List<SearchResult>> _resultsByType = const {};

  List<SearchResult> get _results => _resultsList;
  set _results(List<SearchResult> value) {
    _resultsList = value;
    _resultTypes = {for (final result in value) result.type};
    final grouped = <String, List<SearchResult>>{};
    for (final result in value) {
      (grouped[result.type] ??= <SearchResult>[]).add(result);
    }
    _resultsByType = grouped;
  }

  List<SearchResult> _resultsOf(String type) =>
      _resultsByType[type] ?? const <SearchResult>[];

  List<SearchResult> get tasksResults => _resultsOf('task');
  List<SearchResult> get projectsResults => _resultsOf('project');
  List<SearchResult> get notesResults => _resultsOf('note');
  List<SearchResult> get goalsResults => _resultsOf('goal');
  List<SearchResult> get diaryResults => _resultsOf('diary');
  List<SearchResult> get eventsResults => _resultsOf('event');
  List<SearchResult> get booksResults => _resultsOf('book');
  List<SearchResult> get mediaResults => _resultsOf('media');
  List<SearchResult> get gamesResults => _resultsOf('game');
  List<SearchResult> get tripsResults => _resultsOf('trip');
  List<SearchResult> get parkingResults => _resultsOf('parking');
  List<SearchResult> get medicationsResults => _resultsOf('medication');
  List<SearchResult> get gymResults => _resultsOf('gym');
  List<SearchResult> get financeResults => _resultsOf('finance');

  bool get hasTasks => _resultTypes.contains('task');
  bool get hasProjects => _resultTypes.contains('project');
  bool get hasNotes => _resultTypes.contains('note');
  bool get hasGoals => _resultTypes.contains('goal');
  bool get hasDiary => _resultTypes.contains('diary');
  bool get hasEvents => _resultTypes.contains('event');
  bool get hasBooks => _resultTypes.contains('book');
  bool get hasMedia => _resultTypes.contains('media');
  bool get hasGames => _resultTypes.contains('game');
  bool get hasTrips => _resultTypes.contains('trip');
  bool get hasParking => _resultTypes.contains('parking');
  bool get hasMedications => _resultTypes.contains('medication');
  bool get hasGym => _resultTypes.contains('gym');
  bool get hasFinance => _resultTypes.contains('finance');

  void setFilter(SearchFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    if (_query.isNotEmpty) {
      if (_pendingIndexInput != null) {
        _flushPendingSearch();
      } else {
        _results = _searchAll(_query);
        notifyListeners();
      }
    } else {
      notifyListeners();
    }
  }

  void _flushPendingSearch() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _runSearch(_query);
  }

  void _runSearch(String query) {
    final input = _pendingIndexInput;
    _pendingIndexInput = null;
    if (input != null) {
      _rebuildIndex(input);
      _indexReady = true;
    }

    _isSearching = false;
    _results = _searchAll(query);
    final parsed = _parseSearchQuery(query);
    // Operator-only queries and category browsing are not useful as text
    // recent searches; keep the history for natural-language queries.
    if (query.isNotEmpty &&
        parsed.text.isNotEmpty &&
        _results.isNotEmpty &&
        !_recentSearches.contains(query)) {
      _recentSearches.insert(0, query);
      if (_recentSearches.length > 10) _recentSearches.removeLast();
      _notifyRecentSearchesChanged();
    }
    notifyListeners();
  }

  static final _wordPattern = RegExp(r"[a-zA-ZáéíóúüñÁÉÍÓÚÜÑ0-9]+");

  List<String> _tokenize(String text) {
    return _wordPattern
        .allMatches(normalizeSearchText(text))
        .map((match) => match.group(0)!)
        .toSet()
        .toList();
  }

  String _boundedBodyText(Iterable<String> fields) {
    final buffer = StringBuffer();
    var itemBudget = _maxIndexedBodyCharsPerItem;
    for (final field in fields) {
      if (itemBudget <= 0 || _indexedBodyCharsRemaining <= 0) break;
      final limit = math.min(itemBudget, _indexedBodyCharsRemaining);
      final take = math.min(field.length, limit);
      buffer
        ..write(field.substring(0, take))
        ..write(' ');
      itemBudget -= take;
      _indexedBodyCharsRemaining -= take;
    }
    return buffer.toString();
  }

  String _indexKey(String type, String id) => '$type:$id';

  /// A single-line, bounded preview. [String.runes] avoids splitting a UTF-16
  /// surrogate pair; a grapheme cluster with ZWJ can still be split, which is
  /// acceptable for a truncated preview.
  String _boundedSnippet(String value) {
    // Normalise only a small prefix. Running the whitespace regex over a
    // multi-megabyte note just to display 240 characters doubled the corpus
    // memory at the moment the index was built.
    final bounded = value.length > _maxSnippetChars * 8
        ? String.fromCharCodes(value.runes.take(_maxSnippetChars * 8))
        : value;
    final clean = bounded.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.runes.length <= _maxSnippetChars) return clean;
    final cut = String.fromCharCodes(
      clean.runes.take(_maxSnippetChars),
    ).trimRight();
    return '$cut…';
  }

  void _indexItem({
    required String type,
    required String id,
    required String title,
    required String subtitle,
    required String emoji,
    required Iterable<String> fields,
    Iterable<String>? snippetFields,
    Iterable<String> tags = const [],
    Iterable<String> states = const [],
    Iterable<String> links = const [],
    DateTime? date,
  }) {
    final fieldList = fields.toList();
    final snippetCandidates = snippetFields?.toList() ?? fieldList.skip(1);
    final snippet = _boundedSnippet(
      snippetCandidates.firstWhere(
        (field) => field.trim().isNotEmpty,
        orElse: () => '',
      ),
    );
    _allItems.add(
      SearchResult(
        id: id,
        title: title,
        subtitle: subtitle,
        type: type,
        emoji: emoji,
        snippet: snippet,
      ),
    );
    final key = _indexKey(type, id);
    final bodyText = _boundedBodyText(fieldList);
    _searchableTextLower[key] = normalizeSearchText('$title $bodyText');
    _titleLower[key] = normalizeSearchText(title);
    // Items store tag ids; search operators and the filter receive names, so
    // index both.
    _itemTagsLower[key] = {
      for (final tag in tags)
        for (final value in [tag, _tagNames[tag]].whereType<String>())
          normalizeSearchText(value),
    };
    _itemStates[key] = states.toSet();
    _itemLinks[key] = links.toSet();
    _itemDates[key] = date;
  }

  void _rebuildIndex(_SearchIndexInput input) {
    final tasks = input.tasks;
    final projects = input.projects;
    final notes = input.notes;
    final goals = input.goals;
    final diaryEntries = input.diaryEntries;
    final events = input.events;
    final books = input.books;
    final mediaItems = input.mediaItems;
    final gameItems = input.gameItems;
    final trips = input.trips;
    final parkingRecords = input.parkingRecords;
    final medications = input.medications;
    final gymEntries = input.gymEntries;
    final financeTransactions = input.financeTransactions;
    _allItems = [];
    _searchableTextLower = {};
    _titleLower = {};
    _itemTagsLower = {};
    _itemStates = {};
    _itemLinks = {};
    _itemDates = {};
    _tokenPostings = {};
    _typePostings = {};
    _statePostings = {};
    _linkPostings = {};
    _anyLinkPostings = [];
    _tagPostings = {};
    _datePostings = [];
    _dayPostings = {};
    _indexedBodyCharsRemaining = _maxIndexedBodyCharsTotal;
    _tagNames = input.tagNames;
    final l10n = currentLocalizations();

    for (final task in tasks.where((t) => !t.isDeleted)) {
      _indexItem(
        type: 'task',
        id: task.id,
        title: task.title,
        subtitle: l10n.task,
        emoji: '✅',
        fields: [
          task.title,
          task.description,
          task.status.name,
          task.priority.name,
          task.tags.join(' '),
          if (task.dueDate != null) task.dueDate.toString(),
        ],
        snippetFields: [task.description],
        tags: task.tags,
        states: [task.status.name, if (task.isActive) 'active'],
        links: [
          if (task.linkedNoteIds.isNotEmpty) 'note',
          if (task.linkedGoalIds.isNotEmpty) 'goal',
          if (task.projectId != null) 'project',
        ],
        date: task.dueDate ?? task.updatedAt,
      );
    }

    for (final project in projects.where((p) => !p.isDeleted)) {
      _indexItem(
        type: 'project',
        id: project.id,
        title: project.title,
        subtitle: l10n.project,
        emoji: project.emoji,
        fields: [
          project.title,
          project.description,
          project.objective,
          project.status.name,
          project.priority.name,
          project.areas.join(' '),
          project.tags.join(' '),
        ],
        snippetFields: [project.description, project.objective],
        tags: project.tags,
        states: [
          project.status.name,
          if (project.status == ProjectStatus.active) 'active',
        ],
        links: [
          if (project.goalIds.isNotEmpty) 'goal',
          if (project.taskIds.isNotEmpty) 'task',
          if (project.noteIds.isNotEmpty) 'note',
        ],
        date: project.deadline ?? project.updatedAt,
      );
    }

    for (final note in notes.where((n) => !n.isDeleted)) {
      _indexItem(
        type: 'note',
        id: note.id,
        title: note.title,
        subtitle: l10n.noteWithNotebook(note.notebook),
        emoji: note.emoji,
        fields: [note.title, note.content, note.notebook, note.tags.join(' ')],
        snippetFields: [note.content],
        tags: note.tags,
        links: [
          if (note.projectId != null) 'project',
          if (note.linkedTaskIds.isNotEmpty) 'task',
          if (note.linkedNoteIds.isNotEmpty) 'note',
          if (note.linkedGoalIds.isNotEmpty) 'goal',
        ],
        date: note.updatedAt,
      );
    }

    for (final goal in goals.where((g) => !g.isDeleted)) {
      _indexItem(
        type: 'goal',
        id: goal.id,
        title: goal.title,
        subtitle: l10n.goalWithHorizon(_horizonLabel(l10n, goal.horizon)),
        emoji: '◎',
        fields: [
          goal.title,
          goal.description,
          goal.horizon.name,
          goal.metricLabel,
          goal.tags.join(' '),
        ],
        snippetFields: [goal.description, goal.metricLabel],
        tags: goal.tags,
        links: [if (goal.projectIds.isNotEmpty) 'project'],
        date: goal.updatedAt,
      );
    }

    for (final entry in diaryEntries.where((e) => !e.isDeleted)) {
      final title = entry.title.isEmpty ? l10n.untitled : entry.title;
      // Decoding a huge Quill delta just to keep 64 KiB of it is a memory
      // spike. Such a body is already far outside the searchable budget.
      final body = entry.content.length <= _maxIndexedBodyCharsPerItem * 8
          ? plainTextFromRichContent(entry.content)
          : '';
      _indexItem(
        type: 'diary',
        id: entry.id,
        title: title,
        subtitle: l10n.diary,
        emoji: entry.mood?.isNotEmpty == true ? entry.mood! : '📔',
        fields: [
          title,
          body,
          entry.mood ?? '',
          entry.date.toIso8601String(),
          entry.tags.join(' '),
          ...entry.linkedItemIds.values.expand((ids) => ids),
        ],
        snippetFields: [body],
        tags: entry.tags,
        links: entry.linkedItemIds.keys
            .map(_canonicalSearchLink)
            .whereType<String>(),
        date: entry.date,
      );
    }

    for (final event in events.where((e) => !e.isDeleted)) {
      _indexItem(
        type: 'event',
        id: event.id,
        title: event.title,
        subtitle: event.location.isEmpty ? l10n.events : event.location,
        emoji: event.eventType.icon,
        fields: [
          event.title,
          event.description,
          event.eventType.name,
          event.eventType.labelOf(l10n),
          event.location,
          event.url,
          event.tags.join(' '),
          event.startDate.toIso8601String(),
        ],
        snippetFields: [event.description, event.location],
        tags: event.tags,
        date: event.startDate,
      );
    }

    for (final book in books.where((b) => !b.isDeleted)) {
      _indexItem(
        type: 'book',
        id: book.id,
        title: book.title,
        subtitle: book.author?.isNotEmpty == true
            ? book.author!
            : l10n.booksSubtitle,
        emoji: '📚',
        fields: [
          book.title,
          book.author ?? '',
          book.isbn ?? '',
          book.description ?? '',
          book.notes,
          book.categories.join(' '),
          book.status.name,
          book.tags.join(' '),
        ],
        snippetFields: [book.description ?? '', book.notes],
        tags: book.tags,
        states: [book.status.name],
        date: book.updatedAt,
      );
    }

    for (final item in mediaItems.where((m) => !m.isDeleted)) {
      _indexItem(
        type: 'media',
        id: item.id,
        title: item.title,
        subtitle: item.mediaType == MediaType.movie ? l10n.movie : l10n.series,
        emoji: item.mediaType == MediaType.movie ? '🎬' : '📺',
        fields: [
          item.title,
          item.imdbId ?? '',
          item.externalId.toString(),
          item.overview ?? '',
          item.notes,
          item.genres.join(' '),
          item.status.name,
          item.tags.join(' '),
          if (item.releaseDate != null) item.releaseDate.toString(),
        ],
        snippetFields: [item.overview ?? '', item.notes],
        tags: item.tags,
        states: [item.status.name],
        date: item.releaseDate ?? item.updatedAt,
      );
    }

    for (final game in gameItems.where((g) => !g.isDeleted)) {
      _indexItem(
        type: 'game',
        id: game.id,
        title: game.title,
        subtitle: l10n.game,
        emoji: '🎮',
        fields: [
          game.title,
          game.externalId.toString(),
          game.overview ?? '',
          game.notes,
          game.platforms.join(' '),
          game.genres.join(' '),
          game.status.name,
          game.tags.join(' '),
          if (game.releaseDate != null) game.releaseDate.toString(),
        ],
        snippetFields: [game.overview ?? '', game.notes],
        tags: game.tags,
        states: [game.status.name],
        date: game.releaseDate ?? game.updatedAt,
      );
    }

    for (final trip in trips.where((t) => !t.isDeleted)) {
      _indexItem(
        type: 'trip',
        id: trip.id,
        title: trip.title,
        subtitle: trip.destination.isEmpty ? l10n.trip : trip.destination,
        emoji: '✈️',
        fields: [
          trip.title,
          trip.description,
          trip.destination,
          trip.notes,
          trip.companion ?? '',
          trip.status.name,
          trip.tags.join(' '),
          if (trip.startDate != null) trip.startDate.toString(),
          if (trip.endDate != null) trip.endDate.toString(),
        ],
        snippetFields: [trip.description, trip.destination, trip.notes],
        tags: trip.tags,
        states: [trip.status.name],
        date: trip.startDate ?? trip.updatedAt,
      );
    }

    for (final record in parkingRecords.where((p) => !p.isDeleted)) {
      _indexItem(
        type: 'parking',
        id: record.id,
        title: record.address.isEmpty ? l10n.parkingTitle : record.address,
        subtitle: record.spotLabel?.isNotEmpty == true
            ? record.spotLabel!
            : l10n.parkingTitle,
        emoji: '🅿️',
        fields: [
          record.address,
          record.notes ?? '',
          record.spotLabel ?? '',
          record.vehiclePlate ?? '',
          record.parkedAt.toIso8601String(),
        ],
        snippetFields: [record.notes ?? '', record.spotLabel ?? ''],
        date: record.parkedAt,
      );
    }

    for (final medication in medications.where((m) => !m.isDeleted)) {
      _indexItem(
        type: 'medication',
        id: medication.id,
        title: medication.name,
        subtitle: [
          if (medication.dose.isNotEmpty) medication.dose,
          medication.method.name,
        ].join(' · '),
        emoji: '💊',
        fields: [
          medication.name,
          medication.kind.name,
          medication.dose,
          medication.method.name,
          medication.notes,
          medication.takenAt.toIso8601String(),
        ],
        snippetFields: [medication.notes],
        date: medication.takenAt,
      );
    }

    for (final workout in gymEntries.where((g) => !g.isDeleted)) {
      final activity = switch (workout.activity) {
        GymActivity.strength => l10n.gymActivityStrength,
        GymActivity.cardio => l10n.gymActivityCardio,
        GymActivity.mobility => l10n.gymActivityMobility,
        GymActivity.other => l10n.gymActivityOther,
      };
      _indexItem(
        type: 'gym',
        id: workout.id,
        title: workout.title,
        subtitle: '$activity · ${workout.durationMinutes} ${l10n.gymMinutes}',
        emoji: '🏋️',
        fields: [
          workout.title,
          activity,
          workout.activity.name,
          workout.durationMinutes.toString(),
          workout.notes,
          workout.date.toIso8601String(),
        ],
        snippetFields: [workout.notes],
        date: workout.date,
      );
    }

    for (final transaction in financeTransactions.where((t) => !t.isDeleted)) {
      final direction = transaction.type == TransactionType.income
          ? l10n.financeIncome
          : l10n.financeExpense;
      final title = transaction.description.isEmpty
          ? transaction.category
          : transaction.description;
      _indexItem(
        type: 'finance',
        id: transaction.id,
        title: title,
        subtitle: '${transaction.category} · $direction',
        emoji: transaction.type == TransactionType.income ? '↗' : '↘',
        fields: [
          title,
          transaction.category,
          transaction.description,
          transaction.notes,
          transaction.type.name,
          transaction.amount.toString(),
          transaction.date.toIso8601String(),
          transaction.recurrenceId ?? '',
          transaction.tags.join(' '),
        ],
        snippetFields: [transaction.notes],
        tags: transaction.tags,
        date: transaction.date,
      );
    }

    // Relationships are stored on either side depending on the module. Add
    // backlinks to the index so `linked:` behaves consistently for converted
    // Inbox items and for manually linked projects, notes and goals.
    void addBacklink(String type, String id, String relation) {
      _itemLinks[_indexKey(type, id)]?.add(relation);
    }

    for (final note in notes) {
      if (note.projectId != null) {
        addBacklink('project', note.projectId!, 'note');
      }
      for (final taskId in note.linkedTaskIds) {
        addBacklink('task', taskId, 'note');
      }
      for (final goalId in note.linkedGoalIds) {
        addBacklink('goal', goalId, 'note');
      }
      for (final noteId in note.linkedNoteIds) {
        addBacklink('note', noteId, 'note');
      }
    }
    for (final task in tasks) {
      for (final noteId in task.linkedNoteIds) {
        addBacklink('note', noteId, 'task');
      }
      for (final goalId in task.linkedGoalIds) {
        addBacklink('goal', goalId, 'task');
      }
      if (task.projectId != null) {
        addBacklink('project', task.projectId!, 'task');
      }
    }
    for (final project in projects) {
      for (final taskId in project.taskIds) {
        addBacklink('task', taskId, 'project');
      }
      for (final noteId in project.noteIds) {
        addBacklink('note', noteId, 'project');
      }
      for (final goalId in project.goalIds) {
        addBacklink('goal', goalId, 'project');
      }
    }
    for (final goal in goals) {
      for (final projectId in goal.projectIds) {
        addBacklink('project', projectId, 'goal');
      }
    }

    _buildIndexStructures();
  }

  /// Builds the token and secondary postings once per corpus. All lists are
  /// appended while iterating items in order, so they stay sorted.
  void _buildIndexStructures() {
    _tokenPostings = {};
    _typePostings = {};
    _statePostings = {};
    _linkPostings = {};
    _anyLinkPostings = [];
    _tagPostings = {};
    _datePostings = [];
    _dayPostings = {};
    final dated = <(DateTime, int)>[];

    for (var index = 0; index < _allItems.length; index++) {
      final item = _allItems[index];
      final key = _indexKey(item.type, item.id);
      _typePostings.putIfAbsent(item.type, () => []).add(index);

      for (final state in _itemStates[key] ?? const <String>{}) {
        _statePostings.putIfAbsent(state, () => []).add(index);
      }
      final links = _itemLinks[key] ?? const <String>{};
      if (links.isNotEmpty) _anyLinkPostings.add(index);
      for (final link in links) {
        _linkPostings.putIfAbsent(link, () => []).add(index);
      }
      for (final tag in _itemTagsLower[key] ?? const <String>{}) {
        _tagPostings.putIfAbsent(tag, () => []).add(index);
      }
      final date = _itemDates[key];
      if (date != null) {
        final day = DateTime(date.year, date.month, date.day);
        dated.add((day, index));
        _dayPostings.putIfAbsent(_dayKey(day), () => []).add(index);
      }

      final text = _searchableTextLower[key] ?? '';
      if (text.isEmpty) continue;
      final tokens = _wordPattern
          .allMatches(text)
          .map((match) => match.group(0)!)
          .toSet();
      for (final token in tokens) {
        _tokenPostings.putIfAbsent(token, () => []).add(index);
      }
    }

    dated.sort((a, b) {
      final byDate = a.$1.compareTo(b.$1);
      return byDate != 0 ? byDate : a.$2.compareTo(b.$2);
    });
    _datePostings = dated;
  }

  static String _dayKey(DateTime day) => '${day.year}-${day.month}-${day.day}';

  List<String> _matchingTokens(String word) {
    if (word.isEmpty) return const [];
    return [
      for (final token in _tokenPostings.keys)
        if (token.contains(word)) token,
    ];
  }

  List<int>? _textCandidateIndices(List<String> words) {
    if (words.isEmpty) return null;
    final indices = <int>{};
    for (final word in words) {
      for (final token in _matchingTokens(word)) {
        final postings = _tokenPostings[token];
        if (postings != null) indices.addAll(postings);
      }
    }
    return indices.toList();
  }

  List<int>? _dateCandidateIndices(_ParsedSearchQuery parsed) {
    if (parsed.before == null && parsed.after == null && parsed.on == null) {
      return null;
    }
    if (parsed.on != null) {
      return _dayPostings[_dayKey(parsed.on!)] ?? const [];
    }
    final indices = <int>[];
    for (final entry in _datePostings) {
      final day = entry.$1;
      if (parsed.before != null && !day.isBefore(parsed.before!)) break;
      if (parsed.after != null && day.isBefore(parsed.after!)) continue;
      indices.add(entry.$2);
    }
    return indices;
  }

  List<int> _candidateIndices(
    _ParsedSearchQuery parsed,
    String queryLower,
    List<String> queryWords,
  ) {
    final candidateLists = <List<int>>[];

    if (parsed.types.isNotEmpty) {
      final union = <int>{};
      for (final type in parsed.types) {
        final postings = _typePostings[type];
        if (postings != null) union.addAll(postings);
      }
      candidateLists.add(union.toList());
    }
    final filterTypes = _filterTypes[_filter];
    if (filterTypes != null && filterTypes.isNotEmpty) {
      final union = <int>{};
      for (final type in filterTypes) {
        final postings = _typePostings[type];
        if (postings != null) union.addAll(postings);
      }
      candidateLists.add(union.toList());
    }
    if (parsed.statuses.isNotEmpty) {
      final union = <int>{};
      for (final status in parsed.statuses) {
        final postings = _statePostings[status];
        if (postings != null) union.addAll(postings);
      }
      candidateLists.add(union.toList());
    }
    if (parsed.links.isNotEmpty) {
      if (parsed.links.contains('any')) {
        candidateLists.add(_anyLinkPostings);
      } else {
        final union = <int>{};
        for (final link in parsed.links) {
          final postings = _linkPostings[link];
          if (postings != null) union.addAll(postings);
        }
        candidateLists.add(union.toList());
      }
    }
    if (parsed.tags.isNotEmpty) {
      // Every tag must match, so the shortest single-tag list is already a
      // valid superset; the loop below verifies the remaining tags.
      List<int>? smallest;
      for (final tag in parsed.tags) {
        final postings = _tagPostings[tag];
        if (postings == null) return const [];
        if (smallest == null || postings.length < smallest.length) {
          smallest = postings;
        }
      }
      if (smallest != null) candidateLists.add(smallest);
    }
    if (queryLower.isNotEmpty) {
      final textCandidates = _textCandidateIndices(queryWords);
      if (textCandidates != null) candidateLists.add(textCandidates);
    }
    final dateCandidates = _dateCandidateIndices(parsed);
    if (dateCandidates != null) candidateLists.add(dateCandidates);

    if (candidateLists.isEmpty) {
      return [for (var i = 0; i < _allItems.length; i++) i];
    }
    candidateLists.sort((a, b) => a.length.compareTo(b.length));
    return candidateLists.first;
  }

  static const Map<SearchFilter, Set<String>> _filterTypes = {
    SearchFilter.tasks: {'task'},
    SearchFilter.projects: {'project'},
    SearchFilter.notes: {'note'},
    SearchFilter.goals: {'goal'},
    SearchFilter.diary: {'diary'},
    SearchFilter.diaryNotes: {'diary', 'note'},
    SearchFilter.events: {'event'},
    SearchFilter.books: {'book'},
    SearchFilter.media: {'media'},
    SearchFilter.booksMedia: {'book', 'media'},
    SearchFilter.games: {'game'},
    SearchFilter.trips: {'trip'},
    SearchFilter.parking: {'parking'},
    SearchFilter.medications: {'medication'},
    SearchFilter.gym: {'gym'},
    SearchFilter.finance: {'finance'},
  };

  List<SearchResult> _searchAll(String query) {
    if (_allItems.isEmpty) return [];

    final parsed = _parseSearchQuery(query);
    if (parsed.hasInvalidOperator) return [];
    final filterTypes = _filterTypes[_filter];
    final hasFilter = filterTypes != null && filterTypes.isNotEmpty;
    if (!parsed.hasConstraints && !hasFilter) return [];

    final queryLower = normalizeSearchText(parsed.text);
    final queryWords = _tokenize(queryLower);
    final candidates = _candidateIndices(parsed, queryLower, queryWords);
    // Scores are discrete (exact/prefix/contains/token count), so bucket the
    // candidates and take the best 500 without sorting a huge match set.
    final buckets = <double, List<SearchResult>>{};

    for (final index in candidates) {
      final item = _allItems[index];
      if (filterTypes != null && !filterTypes.contains(item.type)) continue;
      final key = _indexKey(item.type, item.id);
      if (parsed.types.isNotEmpty && !parsed.types.contains(item.type)) {
        continue;
      }

      if (parsed.statuses.isNotEmpty) {
        final itemStates = _itemStates[key] ?? const <String>{};
        if (!parsed.statuses.any(itemStates.contains)) continue;
      }

      if (parsed.links.isNotEmpty) {
        final itemLinks = _itemLinks[key] ?? const <String>{};
        final asksForAny = parsed.links.contains('any');
        if (asksForAny
            ? itemLinks.isEmpty
            : !parsed.links.any(itemLinks.contains)) {
          continue;
        }
      }

      if (parsed.tags.isNotEmpty) {
        final itemTags = _itemTagsLower[key] ?? const <String>{};
        if (!parsed.tags.every(itemTags.contains)) continue;
      }

      if (parsed.before != null || parsed.after != null || parsed.on != null) {
        if (!_matchesSearchDate(_itemDates[key], parsed)) continue;
      }

      final text = _searchableTextLower[key] ?? '';
      if (text.isEmpty) continue;

      double score = 1;
      if (queryLower.isNotEmpty) {
        score = 0;
        final lowerTitle = _titleLower[key] ?? '';

        if (lowerTitle == queryLower) {
          score += 100;
        } else if (lowerTitle.startsWith(queryLower)) {
          score += 50;
        } else if (lowerTitle.contains(queryLower)) {
          score += 30;
        } else if (text.contains(queryLower)) {
          score += 10;
        } else if (queryWords.isNotEmpty) {
          int wordMatches = 0;
          for (final word in queryWords) {
            if (text.contains(word)) wordMatches++;
          }
          if (wordMatches > 0) {
            score = wordMatches * 5.0;
          }
        }
      }

      if (score > 0) {
        (buckets[score] ??= <SearchResult>[]).add(
          SearchResult(
            id: item.id,
            title: item.title,
            subtitle: item.subtitle,
            type: item.type,
            emoji: item.emoji,
            snippet: item.snippet,
            relevance: score,
          ),
        );
      }
    }

    final scores = buckets.keys.toList()..sort((a, b) => b.compareTo(a));
    final results = <SearchResult>[];
    for (final score in scores) {
      for (final result in buckets[score]!) {
        results.add(result);
        if (results.length >= _maxResults) break;
      }
      if (results.length >= _maxResults) break;
    }
    return results;
  }

  void search({
    required String query,
    required List<Task> tasks,
    required List<Project> projects,
    required List<Note> notes,
    required List<Goal> goals,
    List<DiaryEntry> diaryEntries = const [],
    List<Event> events = const [],
    List<Book> books = const [],
    List<MediaItem> mediaItems = const [],
    List<GameItem> gameItems = const [],
    List<Trip> trips = const [],
    List<ParkingRecord> parkingRecords = const [],
    List<Medication> medications = const [],
    List<GymEntry> gymEntries = const [],
    List<FinanceTransaction> financeTransactions = const [],
    Map<String, String> tagNames = const {},
  }) {
    final normalizedQuery = query.trim();
    _query = normalizedQuery;
    // An empty text query is only valid while browsing a category filter.
    if (normalizedQuery.isEmpty && _filter == SearchFilter.all) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _pendingIndexInput = null;
      _isSearching = false;
      _results = [];
      notifyListeners();
      return;
    }

    // The corpus is expensive to join and does not change between keystrokes.
    // Build it once, then reuse it until the screen explicitly invalidates it
    // (pull-to-refresh, re-entry) or releases it on close.
    if (!_indexReady) {
      _pendingIndexInput = _SearchIndexInput(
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

    _isSearching = true;
    notifyListeners();
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 100), () {
      _debounceTimer = null;
      _runSearch(normalizedQuery);
    });
  }

  void clearRecentSearches() {
    if (_recentSearches.isEmpty) return;
    _recentSearches.clear();
    _notifyRecentSearchesChanged();
    notifyListeners();
  }

  void removeRecentSearch(String query) {
    if (_recentSearches.remove(query)) {
      _notifyRecentSearchesChanged();
      notifyListeners();
    }
  }

  /// Clears the active query and results without losing recent searches or
  /// forcing the corpus index to be rebuilt on the next keystroke.
  void clearQuery() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pendingIndexInput = null;
    _query = '';
    _results = [];
    _filter = SearchFilter.all;
    _isSearching = false;
    notifyListeners();
  }

  /// Marks the current corpus as stale so the next search rebuilds it. Used by
  /// pull-to-refresh after the providers have reloaded.
  void invalidateIndex() {
    _indexReady = false;
    _pendingIndexInput = null;
  }

  /// Drops the full-text copy when the search screen closes. The corpus can be
  /// as large as all notes and diary entries, so keeping it for the rest of the
  /// session is wasted memory.
  void releaseIndex() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _clearIndex();
    _query = '';
    _results = [];
    _filter = SearchFilter.all;
  }

  void _clearIndex() {
    _allItems = [];
    _searchableTextLower = {};
    _titleLower = {};
    _itemTagsLower = {};
    _itemStates = {};
    _itemLinks = {};
    _itemDates = {};
    _tokenPostings = {};
    _typePostings = {};
    _statePostings = {};
    _linkPostings = {};
    _anyLinkPostings = [];
    _tagPostings = {};
    _datePostings = [];
    _dayPostings = {};
    _indexedBodyCharsRemaining = _maxIndexedBodyCharsTotal;
    _resultsByType = const {};
    _indexReady = false;
    _pendingIndexInput = null;
    _isSearching = false;
  }

  void clear() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _clearIndex();
    _query = '';
    _results = [];
    _filter = SearchFilter.all;
    if (_recentSearches.isNotEmpty) {
      _recentSearches.clear();
      _notifyRecentSearchesChanged();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _clearIndex();
    super.dispose();
  }
}

String _horizonLabel(AppLocalizations l10n, GoalHorizon horizon) {
  switch (horizon) {
    case GoalHorizon.monthly:
      return l10n.goalMonthly;
    case GoalHorizon.quarterly:
      return l10n.goalQuarterly;
    case GoalHorizon.yearly:
      return l10n.goalYearly;
  }
}
