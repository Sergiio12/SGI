// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/gym_entry.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/calendar_day.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class GymProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<GymEntry> _entries = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  GymProvider({required IStorageService storage}) : _storage = storage;

  List<GymEntry> get entries => _entries;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  /// Most recent workout, used to start a new session from the last one.
  GymEntry? get mostRecentEntry => _entries.isEmpty ? null : _entries.first;

  /// Latest values for each exercise, newest first. Feeding these into the
  /// form makes logging a familiar routine a few taps instead of retyping
  /// every set and weight.
  List<GymExercise> get recentExercises {
    final seen = <String>{};
    final result = <GymExercise>[];
    for (final entry in _entries) {
      for (final exercise in entry.exercises) {
        final name = exercise.name.trim();
        if (name.isEmpty) continue;
        final key = name.toLowerCase();
        if (!seen.add(key)) continue;
        result.add(exercise);
        if (result.length >= 8) return result;
      }
    }
    return result;
  }

  /// Best weight ever used for each exercise, highest first. Only exercises
  /// with an actual weight are records; bodyweight reps are still visible in
  /// the session history.
  List<MapEntry<String, double>> get topPersonalRecords {
    final records = <String, double>{};
    for (final entry in _entries) {
      for (final exercise in entry.exercises) {
        final name = exercise.name.trim();
        if (name.isEmpty || exercise.weightKg <= 0) continue;
        final previous = records[name] ?? 0;
        if (exercise.weightKg > previous) records[name] = exercise.weightKg;
      }
    }
    return records.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  Future<void> loadEntries({bool force = false}) async {
    if (_isLoaded && !force) return;
    final generation = beginLoad();
    try {
      final entries = await _storage.loadGymEntries();
      if (!isCurrentLoad(generation)) return;
      _entries = entries;
      _sortEntries();
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'GymProvider: loaded ${_entries.length} gym entries',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // A failed reload must not leave the previous list usable: the next
      // whole-list save would write it over the store that failed to load.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'GymProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  void _sortEntries() {
    _entries.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      return b.createdAt.compareTo(a.createdAt);
    });
  }

  void _notifyAndScheduleSave() {
    notifyListeners();
    _saveDebouncer.call(() async {
      if (!await maySave(who: 'GymProvider', isLoaded: _isLoaded)) return;
      await _storage.saveGymEntries(_entries);
    });
  }

  List<GymEntry> get thisWeekEntries {
    final now = DateTime.now();
    final start = startOfWeek(now);
    return _entries.where((entry) => !entry.date.isBefore(start)).toList();
  }

  int get minutesThisWeek =>
      thisWeekEntries.fold<int>(0, (sum, entry) => sum + entry.durationMinutes);

  double get totalVolume =>
      _entries.fold<double>(0, (sum, entry) => sum + entry.totalVolume);

  double get volumeThisWeek =>
      thisWeekEntries.fold<double>(0, (sum, entry) => sum + entry.totalVolume);

  int get currentStreak {
    if (_entries.isEmpty) return 0;
    final today = DateTime.now();
    final days = _entries
        .map(
          (entry) =>
              DateTime(entry.date.year, entry.date.month, entry.date.day),
        )
        .toSet();
    var cursor = DateTime(today.year, today.month, today.day);
    if (!days.contains(cursor)) {
      cursor = addCalendarDays(cursor, -1);
      if (!days.contains(cursor)) return 0;
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = addCalendarDays(cursor, -1);
    }
    return streak;
  }

  /// Session count for each of the last seven days, oldest first.
  List<int> get lastSevenDayCounts {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(7, (index) {
      final day = addCalendarDays(today, index - 6);
      return _entries.where((entry) {
        return entry.date.year == day.year &&
            entry.date.month == day.month &&
            entry.date.day == day.day;
      }).length;
    });
  }

  Map<GymActivity, int> get activityCounts {
    final counts = {for (final activity in GymActivity.values) activity: 0};
    for (final entry in _entries) {
      counts[entry.activity] = (counts[entry.activity] ?? 0) + 1;
    }
    return counts;
  }

  List<MapEntry<String, double>> get topExercisesByVolume {
    final volumes = <String, double>{};
    for (final entry in _entries) {
      for (final exercise in entry.exercises) {
        if (exercise.name.trim().isEmpty || exercise.volume <= 0) continue;
        volumes[exercise.name] =
            (volumes[exercise.name] ?? 0) + exercise.volume;
      }
    }
    return volumes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  GymEntry? getById(String id) {
    try {
      return _entries.firstWhere((entry) => entry.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<GymEntry>> addEntry({
    required String title,
    GymActivity activity = GymActivity.strength,
    required DateTime date,
    int durationMinutes = 60,
    int intensity = 3,
    List<GymExercise> exercises = const [],
    String notes = '',
  }) async {
    if (!ensureLoaded(who: 'GymProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'GYM_NOT_LOADED',
        ),
      );
    }
    GymEntry? entry;
    try {
      final now = DateTime.now();
      entry = GymEntry(
        id: _uuid.v4(),
        title: title,
        activity: activity,
        date: DateTime(date.year, date.month, date.day),
        durationMinutes: durationMinutes,
        intensity: intensity,
        exercises: exercises,
        notes: notes,
        createdAt: now,
        updatedAt: now,
      );
      _entries.add(entry);
      _sortEntries();
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(entry);
    } catch (e, s) {
      if (entry != null) {
        _entries.removeWhere((existing) => existing.id == entry!.id);
        _sortEntries();
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().errorOccurred,
        code: 'ADD_GYM_ENTRY',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<void> updateEntry(GymEntry entry) async {
    final index = _entries.indexWhere((candidate) => candidate.id == entry.id);
    if (index == -1) return;
    final previous = _entries[index];
    _entries[index] = entry;
    _sortEntries();
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (e, s) {
      final restoreIndex = _entries.indexWhere((item) => item.id == entry.id);
      if (restoreIndex != -1) _entries[restoreIndex] = previous;
      _sortEntries();
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppException(
        message: currentLocalizations().errorOccurred,
        code: 'UPDATE_GYM_ENTRY',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  Future<void> toggleFavorite(String id) async {
    final entry = getById(id);
    if (entry == null) return;
    await updateEntry(entry.copyWith(isFavorite: !entry.isFavorite));
    HapticHelper.selection();
  }

  Future<bool> deleteEntry(String id) => batchDelete([id]);

  Future<bool> batchDelete(Iterable<String> ids) async {
    if (!await maySave(who: 'GymProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final selectedIds = ids.toSet();
    if (!_entries.any((entry) => selectedIds.contains(entry.id))) return false;
    final previous = List<GymEntry>.from(_entries);
    _entries.removeWhere((entry) => selectedIds.contains(entry.id));
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _entries = previous;
      _sortEntries();
      notifyListeners();
      try {
        await _storage.saveGymEntries(_entries);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'GymProvider: delete rollback failed',
          category: LogCategory.provider,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        'GymProvider: delete failed',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
      return false;
    }
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
