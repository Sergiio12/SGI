// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/diary_entry.dart';
import '../models/finance_transaction.dart';
import '../models/game_item.dart';
import '../models/goal.dart';
import '../models/media_item.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/calendar_day.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';

enum TrashItemType {
  task,
  project,
  note,
  goal,
  finance,
  book,
  media,
  game,
  diary,
}

enum TrashDateGroup { today, yesterday, thisWeek, thisMonth, older }

class TrashBundle {
  final TrashItemType type;
  final Task? task;
  final Project? project;
  final Note? note;
  final Goal? goal;
  final FinanceTransaction? financeTransaction;
  final Book? book;
  final MediaItem? mediaItem;
  final GameItem? gameItem;
  final DiaryEntry? diaryEntry;
  final DateTime deletedAt;

  TrashBundle({
    required this.type,
    this.task,
    this.project,
    this.note,
    this.goal,
    this.financeTransaction,
    this.book,
    this.mediaItem,
    this.gameItem,
    this.diaryEntry,
    required this.deletedAt,
  });

  String get id {
    switch (type) {
      case TrashItemType.task:
        return task!.id;
      case TrashItemType.project:
        return project!.id;
      case TrashItemType.note:
        return note!.id;
      case TrashItemType.goal:
        return goal!.id;
      case TrashItemType.finance:
        return financeTransaction!.id;
      case TrashItemType.book:
        return book!.id;
      case TrashItemType.media:
        return mediaItem!.id;
      case TrashItemType.game:
        return gameItem!.id;
      case TrashItemType.diary:
        return diaryEntry!.id;
    }
  }

  String get title {
    switch (type) {
      case TrashItemType.task:
        return task!.title;
      case TrashItemType.project:
        return project!.title;
      case TrashItemType.note:
        return note!.title;
      case TrashItemType.goal:
        return goal!.title;
      case TrashItemType.finance:
        final transaction = financeTransaction!;
        return transaction.description.isNotEmpty
            ? transaction.description
            : transaction.category;
      case TrashItemType.book:
        return book!.title;
      case TrashItemType.media:
        return mediaItem!.title;
      case TrashItemType.game:
        return gameItem!.title;
      case TrashItemType.diary:
        final entry = diaryEntry!;
        return entry.title.isNotEmpty
            ? entry.title
            : entry.date.toIso8601String().split('T').first;
    }
  }

  IconData get icon {
    switch (type) {
      case TrashItemType.task:
        return Icons.checklist_rounded;
      case TrashItemType.project:
        return Icons.folder_open_outlined;
      case TrashItemType.note:
        return Icons.sticky_note_2_outlined;
      case TrashItemType.goal:
        return Icons.track_changes_outlined;
      case TrashItemType.finance:
        return Icons.account_balance_wallet_rounded;
      case TrashItemType.book:
        return Icons.menu_book_rounded;
      case TrashItemType.media:
        return Icons.tv_rounded;
      case TrashItemType.game:
        return Icons.sports_esports_rounded;
      case TrashItemType.diary:
        return Icons.auto_stories_rounded;
    }
  }

  Color get color {
    switch (type) {
      case TrashItemType.task:
        return const Color(0xFFF59E0B);
      case TrashItemType.project:
        return const Color(0xFF3B82F6);
      case TrashItemType.note:
        return const Color(0xFF10B981);
      case TrashItemType.goal:
        return const Color(0xFF8B5CF6);
      case TrashItemType.finance:
        return const Color(0xFFEF4444);
      case TrashItemType.book:
        return const Color(0xFF0EA5E9);
      case TrashItemType.media:
        return const Color(0xFFEC4899);
      case TrashItemType.game:
        return const Color(0xFF8B5CF6);
      case TrashItemType.diary:
        return const Color(0xFF06B6D4);
    }
  }

  TrashDateGroup get dateGroup {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deletedDate = DateTime(
      deletedAt.year,
      deletedAt.month,
      deletedAt.day,
    );

    final days = calendarDaysBetween(deletedDate, today);
    if (days <= 0) return TrashDateGroup.today;
    if (days == 1) return TrashDateGroup.yesterday;
    if (days < 7) return TrashDateGroup.thisWeek;
    if (days < 30) return TrashDateGroup.thisMonth;
    return TrashDateGroup.older;
  }
}

class TrashProvider extends ChangeNotifier {
  static const int retentionDays = 30;

  /// A forward wall-clock jump larger than the retention window plus this
  /// slack is not trusted to expire items: the clock may have been changed
  /// by hand. The purge stays skipped until the next clock observation.
  static const Duration maxTrustedClockJump = Duration(
    days: retentionDays,
    hours: 1,
  );

  final IStorageService _storage;
  final Set<String>? Function()? _referencedAttachmentPaths;
  final Duration Function()? _forwardClockJump;

  /// Lets the app run the same reverse-link cleanup as a manual permanent
  /// delete when an expired item is removed automatically.
  Future<void> Function(TrashItemType type, String id)? onPermanentDelete;

  List<TrashBundle> _items = [];
  bool _isLoaded = false;
  bool _loadFailed = false;
  bool _disposed = false;
  bool _reloadRequested = false;
  bool _purging = false;
  Future<void>? _loadInFlight;

  /// Reload requests observed during the current `_load`. The purge's own
  /// permanent deletes notify this provider once per deleted document, so
  /// comparing this count against the number of deletes tells the purge apart
  /// from changes coming from outside it.
  int _trashChangeRequests = 0;

  late final Future<void> Function() _trashChangedListener = _onTrashChanged;

  TrashProvider({
    required IStorageService storage,
    Set<String>? Function()? referencedAttachmentPaths,
    Duration Function()? forwardClockJump,
  }) : _storage = storage,
       _referencedAttachmentPaths = referencedAttachmentPaths,
       _forwardClockJump = forwardClockJump;

  List<TrashBundle> get items => _items;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;
  int get totalItems => _items.length;

  int get countTasks =>
      _items.where((i) => i.type == TrashItemType.task).length;
  int get countProjects =>
      _items.where((i) => i.type == TrashItemType.project).length;
  int get countNotes =>
      _items.where((i) => i.type == TrashItemType.note).length;
  int get countGoals =>
      _items.where((i) => i.type == TrashItemType.goal).length;
  int get countFinance =>
      _items.where((i) => i.type == TrashItemType.finance).length;
  int get countBooks =>
      _items.where((i) => i.type == TrashItemType.book).length;
  int get countMedia =>
      _items.where((i) => i.type == TrashItemType.media).length;
  int get countGames =>
      _items.where((i) => i.type == TrashItemType.game).length;
  int get countDiary =>
      _items.where((i) => i.type == TrashItemType.diary).length;

  Map<TrashDateGroup, List<TrashBundle>> get groupedItems {
    final map = <TrashDateGroup, List<TrashBundle>>{};
    for (final group in TrashDateGroup.values) {
      map[group] = [];
    }
    for (final item in _items) {
      map[item.dateGroup]!.add(item);
    }
    for (final group in map.keys) {
      map[group]!.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    }
    return map;
  }

  List<TrashBundle> sortedItems({
    TrashItemType? typeFilter,
    String searchQuery = '',
  }) {
    var filtered = _items.toList();
    if (typeFilter != null) {
      filtered = filtered.where((i) => i.type == typeFilter).toList();
    }
    if (searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      filtered = filtered
          .where((i) => i.title.toLowerCase().contains(q))
          .toList();
    }
    filtered.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return filtered;
  }

  Future<void> loadTrash() {
    if (_disposed) return Future<void>.value();
    if (_purging) {
      // A permanent delete notifies the storage listener from inside the
      // purge. Waiting for the in-flight load here would deadlock the purge.
      _trashChangeRequests++;
      _reloadRequested = true;
      return Future<void>.value();
    }
    final inFlight = _loadInFlight;
    if (inFlight != null) {
      _trashChangeRequests++;
      _reloadRequested = true;
      return inFlight;
    }

    final future = _loadUntilStable();
    _loadInFlight = future;
    return future.whenComplete(() => _loadInFlight = null);
  }

  Future<void> _loadUntilStable() async {
    do {
      _reloadRequested = false;
      try {
        await _load();
      } catch (error, stack) {
        // Keep `isLoaded` false on the initial failure: an empty trash screen
        // would suggest there is nothing to recover, and emptying it would be
        // destructive. A later refresh may still recover from a transient I/O
        // error without losing the last successful view.
        _loadFailed = true;
        AppLogger().error(
          'TrashProvider: load failed',
          error: error,
          stack: stack,
          category: LogCategory.provider,
          zone: LogZone.trash,
        );
      }
      if (!_disposed) notifyListeners();
    } while (_reloadRequested && !_disposed);
  }

  Future<void> _load() async {
    _trashChangeRequests = 0;
    final bundle = await _storage.loadTrashBundle();
    final tasks = bundle.tasks;
    final projects = bundle.projects;
    final notes = bundle.notes;
    final goals = bundle.goals;
    final financeTransactions = bundle.financeTransactions;
    final books = bundle.books;
    final mediaItems = bundle.mediaItems;
    final gameItems = bundle.gameItems;
    final diaryEntries = bundle.diaryEntries;

    _items = [
      ...tasks.map(
        (t) => TrashBundle(
          type: TrashItemType.task,
          task: t,
          deletedAt: t.updatedAt,
        ),
      ),
      ...projects.map(
        (p) => TrashBundle(
          type: TrashItemType.project,
          project: p,
          deletedAt: p.deletedAt ?? p.updatedAt,
        ),
      ),
      ...notes.map(
        (n) => TrashBundle(
          type: TrashItemType.note,
          note: n,
          deletedAt: n.updatedAt,
        ),
      ),
      ...goals.map(
        (g) => TrashBundle(
          type: TrashItemType.goal,
          goal: g,
          deletedAt: g.updatedAt,
        ),
      ),
      ...financeTransactions.map(
        (t) => TrashBundle(
          type: TrashItemType.finance,
          financeTransaction: t,
          deletedAt: t.updatedAt,
        ),
      ),
      ...books.map(
        (b) => TrashBundle(
          type: TrashItemType.book,
          book: b,
          deletedAt: b.updatedAt,
        ),
      ),
      ...mediaItems.map(
        (m) => TrashBundle(
          type: TrashItemType.media,
          mediaItem: m,
          deletedAt: m.updatedAt,
        ),
      ),
      ...gameItems.map(
        (g) => TrashBundle(
          type: TrashItemType.game,
          gameItem: g,
          deletedAt: g.updatedAt,
        ),
      ),
      ...diaryEntries.map(
        (e) => TrashBundle(
          type: TrashItemType.diary,
          diaryEntry: e,
          deletedAt: e.updatedAt,
        ),
      ),
    ];

    _purging = true;
    try {
      final purged = await _purgeExpired();
      // Every document the purge deleted notified this provider once, and
      // `_items` above already reflects each of those deletions. When no
      // other request came in, the notification count matches the deletes
      // exactly and the reload they scheduled would only re-read trash the
      // purge itself had just cleaned up. A different count means the trash
      // was changed from outside the purge and the reload must still run.
      if (_trashChangeRequests == purged) _reloadRequested = false;
    } finally {
      _purging = false;
    }

    _isLoaded = true;
    _loadFailed = false;
    AppLogger().info(
      'TrashProvider: loaded ${_items.length} item(s)',
      category: LogCategory.provider,
    );
  }

  /// Returns the number of items successfully deleted.
  Future<int> _purgeExpired() async {
    final jump = _forwardClockJump?.call();
    if (jump != null && jump > maxTrustedClockJump) {
      AppLogger().warning(
        'TrashProvider: skipped expired purge after a '
        '${jump.inDays}-day clock jump',
        category: LogCategory.provider,
        zone: LogZone.trash,
      );
      return 0;
    }
    final cutoff = DateTime.now().subtract(const Duration(days: retentionDays));
    final expired = _items
        .where((item) => item.deletedAt.isBefore(cutoff))
        .toList();
    if (expired.isEmpty) return 0;

    final remaining = _items.where((item) => !expired.contains(item)).toList();
    final referenced = <String>{};
    final live = _referencedAttachmentPaths?.call();
    final attachmentsKnown = live != null;
    if (live != null) referenced.addAll(live);
    for (final item in remaining) {
      final note = item.note;
      if (note != null) {
        referenced.addAll(note.attachments.map((a) => a.path));
      }
      final diaryEntry = item.diaryEntry;
      if (diaryEntry != null) {
        referenced.addAll(diaryEntry.imagePaths);
      }
    }

    final deleted = <TrashBundle>[];
    for (final item in expired) {
      try {
        final callback = onPermanentDelete;
        if (callback != null) {
          await callback(item.type, item.id);
        } else {
          await _storage.deleteTrashDocument(item.id);
        }
        deleted.add(item);
      } catch (error, stack) {
        AppLogger().warning(
          'TrashProvider: expired item could not be deleted',
          category: LogCategory.provider,
          zone: LogZone.trash,
          error: error,
          stack: stack,
        );
        remaining.add(item);
      }
    }
    // When the live list is unknown, keep the bytes: deleting a file that a
    // live note or diary entry still references is worse than an orphan.
    if (attachmentsKnown) {
      await _deleteAttachmentsFor(deleted, referenced: referenced);
    }
    _items = remaining;
    AppLogger().info(
      'TrashProvider: purged ${deleted.length} expired item(s)',
      category: LogCategory.provider,
      zone: LogZone.trash,
    );
    return deleted.length;
  }

  Future<void> _deleteAttachmentsFor(
    Iterable<TrashBundle> items, {
    required Set<String> referenced,
  }) async {
    for (final item in items) {
      final paths = <String>[
        ...?item.note?.attachments.map((attachment) => attachment.path),
        ...?item.diaryEntry?.imagePaths,
      ];
      for (final path in paths.toSet()) {
        if (referenced.contains(path)) continue;
        try {
          await _storage.deleteAttachment(path);
        } catch (_, stack) {
          AppLogger().warning(
            'TrashProvider: attachment cleanup failed',
            category: LogCategory.provider,
            zone: LogZone.trash,
            stack: stack,
          );
        }
      }
    }
  }

  Future<void> _onTrashChanged() => loadTrash();

  void register() {
    _storage.onTrashChanged = _trashChangedListener;
  }

  void unregister() {
    if (identical(_storage.onTrashChanged, _trashChangedListener)) {
      _storage.onTrashChanged = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unregister();
    super.dispose();
  }

  Future<void> reload() async {
    await loadTrash();
  }

  Future<void> emptyAll() async {
    _purging = true;
    try {
      final itemsToClear = List<TrashBundle>.of(_items);
      // Use the same per-item path as a manual permanent delete so project,
      // task and note backlinks are cleaned. `emptyTrash` below still removes
      // unreadable leftover documents that never reached `_items`.
      final callback = onPermanentDelete;
      if (callback != null) {
        for (final item in itemsToClear) {
          try {
            await callback(item.type, item.id);
          } catch (error, stack) {
            AppLogger().warning(
              'TrashProvider: could not clean links for ${item.type} ${item.id}',
              category: LogCategory.provider,
              zone: LogZone.trash,
              error: error,
              stack: stack,
            );
          }
        }
      }
      // Remove document envelopes first. If storage refuses, attachment bytes
      // remain available with the still-recoverable notes.
      await _storage.emptyTrash();
      // A duplicated note shares its attachment paths with the original. The
      // original can be in this trash while the copy is still live, so never
      // delete a file that a live record still points to. A null set means the
      // live list is unknown (for example it failed to load): keep the bytes.
      final stillReferenced = _referencedAttachmentPaths?.call();
      if (stillReferenced != null) {
        await _deleteAttachmentsFor(itemsToClear, referenced: stillReferenced);
      }
      _items = [];
      _loadFailed = false;
      _purging = false;
      if (!_disposed) notifyListeners();
      showSuccessNotification(currentLocalizations().notificationTrashEmptied);
    } catch (error, stack) {
      _purging = false;
      AppLogger().error(
        'TrashProvider: could not empty trash',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.trash,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
      await loadTrash();
    }
  }
}
