// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/diary_entry.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/storage/attachment_references.dart';
import '../utils/calendar_day.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/search_text.dart';
import '../utils/notification_service_v2.dart';

enum DiaryViewMode { year, month, week }

/// Week number used by the diary: week 1 is the partial week from 1 January
/// to the day before the first Monday; later weeks run Monday to Sunday.
int diaryWeekNumber(DateTime date) {
  final firstDayOfYear = DateTime(date.year, 1, 1);
  final day = DateTime(date.year, date.month, date.day);
  // Calendar days, not 24-hour periods: the DST shift must not pull the count
  // one day short from the spring change onwards.
  final daysPassed = calendarDaysBetween(firstDayOfYear, day);
  return ((daysPassed + firstDayOfYear.weekday - 1) ~/ 7) + 1;
}

class DiaryProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final Set<String>? Function()? _referencedAttachmentPaths;
  List<DiaryEntry> _entries = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  DiaryViewMode _viewMode = DiaryViewMode.month;
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  int _selectedWeek = diaryWeekNumber(DateTime.now());

  String? _selectedTag;
  int _wordGoal = 0;

  DiaryProvider({
    required IStorageService storage,
    Set<String>? Function()? referencedAttachmentPaths,
  }) : _storage = storage,
       _referencedAttachmentPaths = referencedAttachmentPaths;

  List<DiaryEntry> get entries => _entries;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;
  DiaryViewMode get viewMode => _viewMode;
  int get selectedYear => _selectedYear;
  int get selectedMonth => _selectedMonth;
  int get selectedWeek => _selectedWeek;
  String? get selectedTag => _selectedTag;
  int get wordGoal => _wordGoal;

  void setViewMode(DiaryViewMode mode) {
    _viewMode = mode;
    notifyListeners();
  }

  /// Applies the persisted default before the first build reads [viewMode].
  /// Deliberately skips [notifyListeners]: calling it while the screen is
  /// still in initState would notify during the build phase.
  void applyInitialViewMode(DiaryViewMode mode) {
    _viewMode = mode;
  }

  void setSelectedYear(int year) {
    _selectedYear = year;
    notifyListeners();
  }

  void setSelectedMonth(int month) {
    _selectedMonth = month;
    notifyListeners();
  }

  void setSelectedWeek(int week) {
    _selectedWeek = week;
    notifyListeners();
  }

  void setSelectedTag(String? tag) {
    _selectedTag = tag;
    notifyListeners();
  }

  void setWordGoal(int goal) {
    _wordGoal = goal;
    notifyListeners();
  }

  List<DiaryEntry> get pinnedEntries =>
      _entries.where((e) => e.isPinned).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  List<String> get allTags {
    final tags = <String>{};
    for (final e in _entries) {
      tags.addAll(e.tags);
    }
    return tags.toList()..sort();
  }

  List<DiaryEntry> get entriesForSelectedPeriod {
    var filtered = _entries;
    switch (_viewMode) {
      case DiaryViewMode.year:
        filtered = filtered.where((e) => e.date.year == _selectedYear).toList();
      case DiaryViewMode.month:
        filtered = filtered
            .where(
              (e) =>
                  e.date.year == _selectedYear &&
                  e.date.month == _selectedMonth,
            )
            .toList();
      case DiaryViewMode.week:
        filtered = filtered
            .where(
              (e) =>
                  _getWeekNumber(e.date) == _selectedWeek &&
                  e.date.year == _selectedYear,
            )
            .toList();
    }
    if (_selectedTag != null) {
      filtered = filtered.where((e) => e.tags.contains(_selectedTag)).toList();
    }
    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.date.compareTo(a.date);
    });
    return filtered;
  }

  List<DiaryEntry> getEntriesByDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return _entries
        .where(
          (e) =>
              e.date.year == normalized.year &&
              e.date.month == normalized.month &&
              e.date.day == normalized.day,
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<DiaryEntry> searchEntries(String query) {
    if (query.isEmpty) return entriesForSelectedPeriod;
    final q = normalizeSearchText(query.trim());
    return entriesForSelectedPeriod.where((e) {
      if (normalizeSearchText(e.title).contains(q)) return true;
      if (normalizeSearchText(
        plainTextFromRichContent(e.content),
      ).contains(q)) {
        return true;
      }
      if (e.mood != null && normalizeSearchText(e.mood!).contains(q)) {
        return true;
      }
      if (e.tags.any((t) => normalizeSearchText(t).contains(q))) return true;
      return false;
    }).toList();
  }

  int _getWeekNumber(DateTime date) => diaryWeekNumber(date);

  DateTime get _weekTwoStart {
    final firstDayOfYear = DateTime(_selectedYear, 1, 1);
    final daysUntilMonday = (DateTime.monday - firstDayOfYear.weekday + 7) % 7;
    final firstMonday = addCalendarDays(firstDayOfYear, daysUntilMonday);
    // When 1 January is a Monday, that day belongs to week 1 and the next
    // Monday opens week 2.
    return firstDayOfYear.weekday == DateTime.monday
        ? addCalendarDays(firstMonday, 7)
        : firstMonday;
  }

  DateTime get weekStart {
    if (_selectedWeek <= 1) return DateTime(_selectedYear, 1, 1);
    return addCalendarDays(_weekTwoStart, (_selectedWeek - 2) * 7);
  }

  DateTime get weekEnd {
    if (_selectedWeek <= 1) {
      return addCalendarDays(_weekTwoStart, -1);
    }
    return addCalendarDays(weekStart, 6);
  }

  Future<void> loadEntries({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final entries = await _storage.loadDiaryEntries();
        if (!isCurrentLoad(generation)) return;
        _entries = entries;
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'DiaryProvider: loaded ${_entries.length} entries',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        // A failed reload must not leave the previous list usable: the next
        // whole-list save would write it over the store that failed to load.
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'DiaryProvider: load failed',
          error: e,
          stack: st,
          category: LogCategory.provider,
        );
      }
      if (isCurrentLoad(generation)) notifyListeners();
    },
  );

  void _notifyAndScheduleSave() {
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'DiaryProvider', isLoaded: _isLoaded)) return;
      await _storage.saveDiaryEntries(_entries);
    });
  }

  DiaryEntry? getEntryById(String id) {
    try {
      return _entries.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<DiaryEntry>> addEntry({
    required String title,
    String content = '',
    required DateTime date,
    String? mood,
    int? rating,
    bool isPinned = false,
    List<String> imagePaths = const [],
    List<String> tags = const [],
    Map<String, List<String>> linkedItemIds = const {},
  }) async {
    if (!ensureLoaded(who: 'DiaryProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'DIARY_NOT_LOADED',
        ),
      );
    }
    DiaryEntry? entry;
    try {
      final now = DateTime.now();
      entry = DiaryEntry(
        id: _uuid.v4(),
        title: title,
        content: content,
        date: DateTime(date.year, date.month, date.day),
        mood: mood,
        rating: rating,
        isPinned: isPinned,
        imagePaths: imagePaths,
        linkedItemIds: linkedItemIds,
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
      _entries.add(entry);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(entry);
    } catch (e, s) {
      if (entry != null) {
        _entries.removeWhere((item) => item.id == entry!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'DiaryProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorDiaryCreate,
        code: 'ADD_DIARY_ENTRY',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<bool> updateEntry(DiaryEntry entry) async {
    final index = _entries.indexWhere((e) => e.id == entry.id);
    if (index == -1) return false;

    final previousEntry = _entries[index];
    final previousPaths = previousEntry.imagePaths.toSet();
    try {
      _entries[index] = entry;
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      final removedPaths = previousPaths.difference(entry.imagePaths.toSet());
      if (removedPaths.isNotEmpty) {
        final externalLive = _referencedAttachmentPaths?.call();
        if (_referencedAttachmentPaths == null || externalLive != null) {
          try {
            final referenced = await collectReferencedAttachmentPaths(
              _storage,
              livePaths: <String>{
                ..._entries.expand((item) => item.imagePaths),
                ...?externalLive,
              },
            );
            for (final path in removedPaths) {
              if (referenced.contains(path)) continue;
              await _storage.deleteAttachment(path);
            }
          } catch (error, stack) {
            // Keep the bytes when the reference check is incomplete.
            AppLogger().warning(
              'DiaryProvider: could not clean removed images',
              category: LogCategory.provider,
              zone: LogZone.diary,
              error: error,
              stack: stack,
            );
          }
        }
      }
      return true;
    } catch (_, s) {
      if (index < _entries.length && _entries[index].id == entry.id) {
        _entries[index] = previousEntry;
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'DiaryProvider: update rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
          );
        }
      }
      AppException(
        message: currentLocalizations().notificationErrorDiaryUpdate,
        code: 'UPDATE_DIARY_ENTRY',
        stackTrace: s,
      ).log();
      return false;
    }
  }

  Future<void> togglePin(String entryId) async {
    final index = _entries.indexWhere((e) => e.id == entryId);
    if (index != -1) {
      _entries[index] = _entries[index].copyWith(
        isPinned: !_entries[index].isPinned,
      );
      _notifyAndScheduleSave();
    }
  }

  Future<bool> deleteEntry(String entryId) => batchDelete([entryId]);

  Future<bool> batchDelete(Iterable<String> entryIds) async {
    if (!await maySave(who: 'DiaryProvider', isLoaded: _isLoaded)) return false;
    final ids = entryIds.toSet();
    final selected = _entries.where((entry) => ids.contains(entry.id)).toList();
    if (selected.isEmpty) return false;
    final previousEntries = List<DiaryEntry>.from(_entries);
    try {
      // Pending edits must reach disk before the move: the trash write deletes
      // the active document, and a queued full-list save would race it.
      await _saveDebouncer.flush();
      final trash = List<DiaryEntry>.from(
        await _storage.loadTrashDiaryEntries(),
      );
      for (final entry in selected) {
        if (!trash.any((item) => item.id == entry.id)) {
          trash.add(entry.copyWith());
        }
      }
      _entries.removeWhere((item) => ids.contains(item.id));
      notifyListeners();
      // Trash first: this writes the recoverable copies and removes the active
      // documents in one call, so an interruption cannot lose the entries.
      await _storage.saveTrashDiaryEntries(trash);
      HapticHelper.medium();
      AppLogger().info(
        'DiaryProvider: moved ${selected.length} entry(s) to trash',
        category: LogCategory.provider,
        zone: LogZone.diary,
      );
      return true;
    } catch (error, stack) {
      _entries = previousEntries;
      notifyListeners();
      try {
        await _storage.saveDiaryEntries(_entries);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'DiaryProvider: delete rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.diary,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppException(
        message: currentLocalizations().notificationErrorDiaryDelete,
        code: 'DELETE_DIARY_ENTRY',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'DiaryProvider: entry deletion failed',
        category: LogCategory.provider,
        zone: LogZone.diary,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorDiaryDelete);
      return false;
    }
  }

  Future<bool> restoreEntry(DiaryEntry entry) async {
    if (_entries.any((item) => item.id == entry.id)) return true;
    if (!await maySave(who: 'DiaryProvider', isLoaded: _isLoaded)) return false;

    try {
      await _storage.restoreDocumentFromTrash(
        entry.id,
        expectedType: 'diary_entry',
      );
      _entries.add(entry);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _entries.removeWhere((item) => item.id == entry.id);
      notifyListeners();
      AppLogger().error(
        'DiaryProvider: entry restore failed',
        category: LogCategory.provider,
        zone: LogZone.diary,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorDiaryRestore);
      return false;
    }
  }

  Future<bool> permanentDeleteEntry(String entryId) async {
    try {
      final trash = await _storage.loadTrashDiaryEntries();
      final index = trash.indexWhere((entry) => entry.id == entryId);
      if (index == -1) return true;

      final removed = trash.removeAt(index);
      // Commit the irreversible document removal before deleting attachments.
      await _storage.deleteTrashDocument(entryId);

      final externalLive = _referencedAttachmentPaths?.call();
      if (_referencedAttachmentPaths == null || externalLive != null) {
        try {
          final referenced = await collectReferencedAttachmentPaths(
            _storage,
            livePaths: <String>{
              ..._entries.expand((entry) => entry.imagePaths),
              ...?externalLive,
            },
          );
          for (final path in removed.imagePaths.toSet()) {
            if (referenced.contains(path)) continue;
            try {
              await _storage.deleteAttachment(path);
            } catch (_, stack) {
              AppLogger().warning(
                'DiaryProvider: permanent-delete attachment cleanup failed',
                category: LogCategory.provider,
                zone: LogZone.diary,
                stack: stack,
              );
            }
          }
        } catch (error, stack) {
          AppLogger().warning(
            'DiaryProvider: could not clean permanent-delete attachments',
            category: LogCategory.provider,
            zone: LogZone.diary,
            error: error,
            stack: stack,
          );
        }
      }
      return true;
    } catch (error, stack) {
      AppLogger().error(
        'DiaryProvider: permanent entry deletion failed',
        category: LogCategory.provider,
        zone: LogZone.diary,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorDiaryDelete);
      return false;
    }
  }

  int get todayWordCount {
    final today = DateTime.now();
    final todayEntries = _entries.where(
      (e) =>
          e.date.year == today.year &&
          e.date.month == today.month &&
          e.date.day == today.day,
    );
    return todayEntries.fold<int>(
      0,
      (sum, e) =>
          sum +
          plainTextFromRichContent(
            e.content,
          ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length,
    );
  }

  int get wordsThisMonth {
    final now = DateTime.now();
    return _entries
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold<int>(
          0,
          (sum, e) =>
              sum +
              plainTextFromRichContent(
                e.content,
              ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length,
        );
  }

  Future<void> flush() => _saveDebouncer.flush();

  /// Removes a deleted record from the diary's reverse-link map.
  Future<void> clearLinkedItem(String type, String id) async {
    if (!_isLoaded) return;
    var changed = false;
    _entries = _entries.map((entry) {
      final ids = entry.linkedItemIds[type];
      if (ids == null || !ids.contains(id)) return entry;
      changed = true;
      final next = <String, List<String>>{
        for (final item in entry.linkedItemIds.entries)
          item.key: List<String>.from(item.value),
      };
      next[type]!.remove(id);
      if (next[type]!.isEmpty) next.remove(type);
      return entry.copyWith(linkedItemIds: next);
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'DiaryProvider: could not clear a deleted-record link',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
    }
  }

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
