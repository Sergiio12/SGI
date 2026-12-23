// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/time_block.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';
import 'tasks_provider.dart';

/// The plan of a single day: intention, reflection, planned tasks and the
/// time blocks. Every day is stored under its own key, so the dashboard can
/// show a future day while Today keeps showing today.
class DailyPlan {
  final String intention;
  final String reflection;
  final Set<String> plannedTaskIds;
  final List<TimeBlock> timeBlocks;

  const DailyPlan({
    this.intention = '',
    this.reflection = '',
    this.plannedTaskIds = const {},
    this.timeBlocks = const [],
  });

  DailyPlan copyWith({
    String? intention,
    String? reflection,
    Set<String>? plannedTaskIds,
    List<TimeBlock>? timeBlocks,
  }) => DailyPlan(
    intention: intention ?? this.intention,
    reflection: reflection ?? this.reflection,
    plannedTaskIds: plannedTaskIds ?? this.plannedTaskIds,
    timeBlocks: timeBlocks ?? this.timeBlocks,
  );
}

class DailyPlannerProvider extends ChangeNotifier with LoadGuard {
  final TasksProvider _tasksProvider;
  final IStorageService _storage;

  DailyPlannerProvider({
    required TasksProvider tasksProvider,
    required IStorageService storage,
  }) : _tasksProvider = tasksProvider,
       _storage = storage;

  /// The day the shared getters describe. It is "today" unless a screen
  /// explicitly moves the planner to another day.
  DateTime _selectedDate = DateTime.now();
  final Map<String, DailyPlan> _plans = {};

  /// In-flight day reads, so two actions racing on the same uncached day share
  /// one read instead of the second overwriting the first's applied edits.
  final Map<String, Future<DailyPlan>> _planReads = {};
  bool _isLoaded = false;
  bool _loadFailed = false;

  final _uuid = const Uuid();

  final List<Completer<void>> _saveQueue = [];
  final List<_PendingSave> _pendingSaves = [];
  bool _saveInProgress = false;
  Object? _lastSaveError;
  StackTrace? _lastSaveStack;
  bool _saveFailureNotified = false;
  final Map<String, Timer> _textSaveTimers = {};
  Timer? _dayRolloverTimer;
  bool _disposed = false;

  // ─── Getters ────────────────────────────────────────────────────────

  DailyPlan get activePlan => _plans[_dateKey] ?? const DailyPlan();
  String get intention => activePlan.intention;
  String get reflection => activePlan.reflection;
  DateTime get selectedDate => _selectedDate;
  Set<String> get plannedTaskIds => Set.unmodifiable(activePlan.plannedTaskIds);
  List<TimeBlock> get timeBlocks => List.unmodifiable(activePlan.timeBlocks);
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  String get _dateKey => _keyFor(_selectedDate);

  static String _keyFor(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  // ─── Data loading / saving ─────────────────────────────────────────

  Future<void> load() async {
    // `load()` runs inside `AppBootstrap`: letting the exception escape would
    // stop the whole app from starting over one unreadable day.
    final generation = beginLoad();
    try {
      // A restore replaces the stored documents: the cached days are stale.
      _plans.clear();
      _planReads.clear();
      final plan = await _readPlan(_keyFor(_selectedDate));
      if (!isCurrentLoad(generation)) return;
      _plans[_keyFor(_selectedDate)] = plan;
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'DailyPlannerProvider: loaded plan for $_dateKey',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'DailyPlannerProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) {
      _scheduleDayRollover();
      notifyListeners();
    }
  }

  /// Reads a day from storage and keeps it cached, so two screens can show
  /// two different days without fighting over the same state.
  Future<DailyPlan> planFor(DateTime date) async {
    final key = _keyFor(date);
    final cached = _plans[key];
    if (cached != null) return cached;
    final plan = await _ensurePlanLoaded(date);
    notifyListeners();
    return plan;
  }

  /// The cached plan of [date], or null when the day was never read.
  DailyPlan? cachedPlanFor(DateTime date) => _plans[_keyFor(date)];

  /// The cached plan of [date], or the read already in flight for it. Two
  /// concurrent callers share one read, so the second can no longer overwrite
  /// the plan the first already mutated and saved.
  Future<DailyPlan> _ensurePlanLoaded(DateTime date) {
    final key = _keyFor(date);
    final cached = _plans[key];
    if (cached != null) return Future.value(cached);
    return _planReads[key] ??= _readPlanAndCache(key);
  }

  Future<DailyPlan> _readPlanAndCache(String key) async {
    try {
      final plan = await _readPlan(key);
      _plans[key] = plan;
      return plan;
    } finally {
      _planReads.remove(key)?.ignore();
    }
  }

  /// Reads a day in the background before applying a change. A damaged day
  /// file or a failed read is reported here; letting it escape an unawaited
  /// future turns a normal date tap into an unhandled zone error.
  void _loadDayInBackground(
    DateTime date,
    void Function(DailyPlan plan) apply,
  ) {
    unawaited(
      _ensurePlanLoaded(date).then(apply).catchError((
        Object error,
        StackTrace stack,
      ) {
        _reportLoadError(error, stack);
      }),
    );
  }

  void _reportLoadError(Object error, StackTrace stack) {
    _loadFailed = true;
    AppLogger().error(
      'DailyPlannerProvider: could not read a daily plan',
      error: error,
      stack: stack,
      category: LogCategory.provider,
    );
    if (!_disposed) notifyListeners();
  }

  Future<DailyPlan> _readPlan(String key) async {
    final data = await _storage.loadDailyPlan(key);
    if (data == null) return const DailyPlan();

    final rawBlocks = data['timeBlocks'];
    final timeBlocks = <TimeBlock>[];
    if (rawBlocks is List) {
      for (final raw in rawBlocks) {
        if (raw is Map) {
          timeBlocks.add(TimeBlock.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return DailyPlan(
      intention: data['intention'] as String? ?? '',
      reflection: data['reflection'] as String? ?? '',
      plannedTaskIds:
          (data['plannedTaskIds'] as List?)?.whereType<String>().toSet() ??
          const <String>{},
      timeBlocks: timeBlocks,
    );
  }

  void _enqueueSave(String key, DailyPlan plan) {
    final completer = Completer<void>();
    _saveQueue.add(completer);
    // The snapshot keeps the day it belongs to: a later change of the
    // selected date must not move the text to another day.
    _pendingSaves.add(_PendingSave(key: key, plan: plan));
    if (!_saveInProgress) {
      _saveInProgress = true;
      unawaited(_processSaveQueue());
    }
  }

  Future<void> _processSaveQueue() async {
    while (_pendingSaves.isNotEmpty) {
      // A failed attempt keeps its snapshot but completes and removes every
      // waiter. Recreate the missing completers when the retry starts.
      while (_saveQueue.length < _pendingSaves.length) {
        _saveQueue.add(Completer<void>());
      }
      final pending = _pendingSaves.first;
      try {
        await _storage.saveDailyPlan(pending.key, {
          'intention': pending.plan.intention,
          'reflection': pending.plan.reflection,
          'plannedTaskIds': pending.plan.plannedTaskIds.toList(),
          'timeBlocks': pending.plan.timeBlocks
              .map((block) => block.toJson())
              .toList(),
        });
      } catch (e, st) {
        logError('DailyPlannerProvider', 'Save failed: $e', st);
        _lastSaveError = e;
        _lastSaveStack = st;
        if (!_saveFailureNotified) {
          _saveFailureNotified = true;
          showErrorDialog(currentLocalizations().dailyPlanSaveFailed);
        }
        // Keep the failed snapshot queued so a later edit or flush retries it.
        // Waiters complete normally: an error on a future nobody awaits would
        // escape to the zone. `flush()` rethrows `_lastSaveError` after the
        // queue settles, so an awaited flush still reports the failure.
        for (final completer in _saveQueue) {
          completer.complete();
        }
        _saveQueue.clear();
        _saveInProgress = false;
        return;
      }
      _pendingSaves.removeAt(0);
      _saveQueue.removeAt(0).complete();
    }
    _lastSaveError = null;
    _lastSaveStack = null;
    _saveFailureNotified = false;
    _saveInProgress = false;
  }

  void selectDate(DateTime date) {
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
    _loadDayInBackground(_selectedDate, (_) {});
  }

  /// Re-points the shared getters at today after midnight or a resume.
  ///
  /// Without this the dashboard keeps writing its intention to the plan of the
  /// day the process started on.
  void refreshDayIfNeeded() {
    final now = DateTime.now();
    if (_selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day) {
      return;
    }
    selectDate(now);
  }

  void _scheduleDayRollover() {
    _dayRolloverTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _dayRolloverTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        refreshDayIfNeeded();
        _scheduleDayRollover();
      },
    );
  }

  // ─── Editing ───────────────────────────────────────────────────────

  /// Applies [update] to the plan of [date] (today's plan by default) and
  /// queues the result for storage.
  void _updatePlan(
    DateTime date,
    DailyPlan Function(DailyPlan) update, {
    bool deferSave = false,
  }) {
    final key = _keyFor(date);
    final plan = _plans[key];
    if (plan == null) {
      // The day was never read: read it first, then apply the change to the
      // stored data instead of an empty plan.
      _loadDayInBackground(
        date,
        (loaded) => _applyPlan(
          key,
          update(_plans[key] ?? loaded),
          deferSave: deferSave,
        ),
      );
      return;
    }
    _applyPlan(key, update(plan), deferSave: deferSave);
  }

  void _applyPlan(String key, DailyPlan plan, {bool deferSave = false}) {
    if (_disposed) return;
    _plans[key] = plan;
    notifyListeners();
    if (deferSave) {
      _scheduleTextSave(key);
    } else {
      _textSaveTimers.remove(key)?.cancel();
      _enqueueSave(key, plan);
    }
  }

  /// Typing an intention or reflection should not write four encrypted files
  /// on every keystroke. Keep the in-memory value immediate and persist it
  /// after a short pause; `flush` still forces it out when the app leaves.
  void _scheduleTextSave(String key) {
    _textSaveTimers[key]?.cancel();
    _textSaveTimers[key] = Timer(const Duration(milliseconds: 500), () {
      _textSaveTimers.remove(key);
      final plan = _plans[key];
      if (plan != null) _enqueueSave(key, plan);
    });
  }

  void setIntention(String text, {DateTime? date}) {
    _updatePlan(
      date ?? _selectedDate,
      (plan) => plan.copyWith(intention: text.trim()),
      deferSave: true,
    );
  }

  void setReflection(String text, {DateTime? date}) {
    _updatePlan(
      date ?? _selectedDate,
      (plan) => plan.copyWith(reflection: text.trim()),
      deferSave: true,
    );
  }

  void addTaskToDay(String taskId, {DateTime? date}) {
    final target = date ?? _selectedDate;
    final key = _keyFor(target);
    final plan = _plans[key];
    if (plan == null) {
      _loadDayInBackground(target, (loaded) {
        final current = _plans[key] ?? loaded;
        if (current.plannedTaskIds.contains(taskId)) return;
        _applyPlan(
          key,
          current.copyWith(plannedTaskIds: {...current.plannedTaskIds, taskId}),
        );
      });
      return;
    }
    if (plan.plannedTaskIds.contains(taskId)) return;
    _applyPlan(
      key,
      plan.copyWith(plannedTaskIds: {...plan.plannedTaskIds, taskId}),
    );
  }

  void removeTaskFromDay(String taskId, {DateTime? date}) {
    final target = date ?? _selectedDate;
    _updatePlan(target, (plan) {
      final ids = {...plan.plannedTaskIds}..remove(taskId);
      return plan.copyWith(
        plannedTaskIds: ids,
        timeBlocks: plan.timeBlocks.where((b) => b.taskId != taskId).toList(),
      );
    });
  }

  bool isTaskPlanned(String taskId, {DateTime? date}) {
    final plan = _plans[_keyFor(date ?? _selectedDate)];
    return plan?.plannedTaskIds.contains(taskId) ?? false;
  }

  void toggleTaskInDay(String taskId, {DateTime? date}) {
    final target = date ?? _selectedDate;
    if (isTaskPlanned(taskId, date: target)) {
      removeTaskFromDay(taskId, date: target);
    } else {
      addTaskToDay(taskId, date: target);
    }
  }

  TimeBlock? getTimeBlockForTask(String taskId, {DateTime? date}) {
    final plan = _plans[_keyFor(date ?? _selectedDate)];
    if (plan == null) return null;
    for (final block in plan.timeBlocks) {
      if (block.taskId == taskId) return block;
    }
    return null;
  }

  void setTimeBlock(TimeBlock block, {DateTime? date}) {
    final target = date ?? _selectedDate;
    _updatePlan(target, (plan) {
      final blocks =
          plan.timeBlocks.where((b) => b.taskId != block.taskId).toList()
            ..add(block);
      return plan.copyWith(timeBlocks: blocks);
    });
  }

  void removeTimeBlock(String taskId, {DateTime? date}) {
    final target = date ?? _selectedDate;
    _updatePlan(
      target,
      (plan) => plan.copyWith(
        timeBlocks: plan.timeBlocks.where((b) => b.taskId != taskId).toList(),
      ),
    );
  }

  /// Assigns a task to an existing slot without creating an overlapping block.
  /// The task previously assigned to the slot stays planned for the day, but
  /// becomes unscheduled. Any previous slot for [taskId] is released.
  bool assignTaskToTimeBlock({
    required String taskId,
    required String targetTaskId,
    DateTime? date,
  }) {
    if (taskId == targetTaskId) return false;

    final task = _tasksProvider.getTaskById(taskId);
    final targetTask = _tasksProvider.getTaskById(targetTaskId);
    if (task == null ||
        !task.isActive ||
        task.isArchived ||
        task.isDeleted ||
        targetTask == null ||
        !targetTask.isActive ||
        targetTask.isArchived ||
        targetTask.isDeleted) {
      return false;
    }

    final target = date ?? _selectedDate;
    final key = _keyFor(target);
    final plan = _plans[key];
    if (plan == null) return false;

    final targetIndex = plan.timeBlocks.indexWhere(
      (b) => b.taskId == targetTaskId,
    );
    if (targetIndex == -1 || plan.timeBlocks[targetIndex].isCompleted) {
      return false;
    }

    final blocks = plan.timeBlocks.where((b) => b.taskId != taskId).toList();
    final updatedTargetIndex = blocks.indexWhere(
      (b) => b.taskId == targetTaskId,
    );
    if (updatedTargetIndex == -1) return false;

    blocks[updatedTargetIndex] = blocks[updatedTargetIndex].copyWith(
      taskId: taskId,
      isCompleted: false,
    );
    _applyPlan(
      key,
      plan.copyWith(
        timeBlocks: blocks,
        plannedTaskIds: {...plan.plannedTaskIds, taskId, targetTaskId},
      ),
    );
    return true;
  }

  void toggleTimeBlockCompleted(String taskId, {DateTime? date}) {
    final target = date ?? _selectedDate;
    _updatePlan(target, (plan) {
      final blocks = plan.timeBlocks.toList();
      final index = blocks.indexWhere((b) => b.taskId == taskId);
      if (index == -1) return plan;
      blocks[index] = blocks[index].copyWith(
        isCompleted: !blocks[index].isCompleted,
      );
      return plan.copyWith(timeBlocks: blocks);
    });
  }

  void createTimeBlock({
    required String taskId,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
    DateTime? date,
  }) {
    final block = TimeBlock(
      id: _uuid.v4(),
      taskId: taskId,
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
    );
    setTimeBlock(block, date: date);
  }

  Future<void> flush() async {
    for (final entry in _textSaveTimers.entries.toList()) {
      entry.value.cancel();
      final plan = _plans[entry.key];
      if (plan != null) _enqueueSave(entry.key, plan);
    }
    _textSaveTimers.clear();
    if (!_saveInProgress && _pendingSaves.isNotEmpty) {
      _saveInProgress = true;
      unawaited(_processSaveQueue());
    }
    // A queued entry is only removed after its writes complete, so work in
    // flight always means a non-empty queue; reading `.last` unconditionally
    // would throw the moment that invariant is ever broken.
    if (_saveQueue.isNotEmpty) {
      await _saveQueue.last.future;
    }
    final error = _lastSaveError;
    if (error != null) {
      _lastSaveError = null;
      final stack = _lastSaveStack;
      _lastSaveStack = null;
      Error.throwWithStackTrace(error, stack ?? StackTrace.empty);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _dayRolloverTimer?.cancel();
    for (final timer in _textSaveTimers.values) {
      timer.cancel();
    }
    _textSaveTimers.clear();
    super.dispose();
  }
}

/// A day waiting to be written to storage, with the data it had when the
/// change was made.
class _PendingSave {
  final String key;
  final DailyPlan plan;

  const _PendingSave({required this.key, required this.plan});
}
