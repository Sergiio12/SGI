// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/medication.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/calendar_day.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class MedicationsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<Medication> _items = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  MedicationsProvider({required IStorageService storage}) : _storage = storage;

  List<Medication> get items => _items;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Medication> get intakes => _items.where((item) => !item.isPlan).toList();

  List<Medication> get plans {
    final result = _items.where((item) => item.isPlan).toList();
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  Medication? get mostRecentIntake => intakes.isEmpty ? null : intakes.first;

  /// Latest intake for each distinct medication name, newest first. Used for
  /// one-tap logging of the medicines a person takes every day.
  List<Medication> get recentIntakes {
    final seen = <String>{};
    final result = <Medication>[];
    for (final item in _items) {
      if (item.isPlan) continue;
      final key = item.name.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      result.add(item);
      if (result.length >= 8) break;
    }
    return result;
  }

  List<Medication> entriesForDay(DateTime day) {
    return _items.where((item) {
      if (item.isPlan) return false;
      return item.takenAt.year == day.year &&
          item.takenAt.month == day.month &&
          item.takenAt.day == day.day;
    }).toList()..sort((a, b) => b.takenAt.compareTo(a.takenAt));
  }

  /// Planned doses for [day], with the linked intake when one was logged.
  List<ScheduledMedicationDose> scheduledDosesForDay(DateTime day) {
    final result = <ScheduledMedicationDose>[];
    for (final plan in plans) {
      if (!plan.occursOn(day)) continue;
      for (final time in plan.scheduleTimes) {
        final at = plan.doseAt(day, time);
        if (at == null) continue;
        result.add(
          ScheduledMedicationDose(
            plan: plan,
            at: at,
            time: time,
            intake: _intakeForDose(plan.id, time, day),
          ),
        );
      }
    }
    result.sort((a, b) => a.at.compareTo(b.at));
    return result;
  }

  Medication? _intakeForDose(String planId, String time, DateTime day) {
    for (final item in _items) {
      if (item.isPlan || item.planId != planId || item.scheduledTime != time) {
        continue;
      }
      if (item.takenAt.year == day.year &&
          item.takenAt.month == day.month &&
          item.takenAt.day == day.day) {
        return item;
      }
    }
    return null;
  }

  Future<bool> markDoseTaken(Medication plan, String time, DateTime day) async {
    if (!plan.isPlan) return false;
    if (_intakeForDose(plan.id, time, day) != null) return true;
    final at = plan.doseAt(day, time);
    if (at == null) return false;
    final result = await addIntake(
      name: plan.name,
      kind: plan.kind,
      dose: plan.dose,
      method: plan.method,
      takenAt: at,
      notes: plan.notes,
      planId: plan.id,
      scheduledTime: time,
    );
    return result.isSuccess;
  }

  Future<void> clearDose(Medication plan, String time, DateTime day) async {
    final intake = _intakeForDose(plan.id, time, day);
    if (intake != null) await deleteIntake(intake.id);
  }

  List<DateTime> get daysWithEntries {
    final days = <DateTime>{};
    for (final item in _items) {
      if (item.isPlan) continue;
      days.add(
        DateTime(item.takenAt.year, item.takenAt.month, item.takenAt.day),
      );
    }
    return days.toList()..sort((a, b) => b.compareTo(a));
  }

  int get todayCount => entriesForDay(DateTime.now()).length;
  int get thisWeekCount {
    final now = DateTime.now();
    final start = startOfWeek(now);
    return _items
        .where((item) => !item.isPlan && !item.takenAt.isBefore(start))
        .length;
  }

  Future<void> loadItems({bool force = false}) async {
    if (_isLoaded && !force) return;
    final generation = beginLoad();
    try {
      final items = await _storage.loadMedications();
      if (!isCurrentLoad(generation)) return;
      _items = items;
      _sortItems();
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'MedicationsProvider: loaded ${_items.length} intake entries',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // A failed reload must not leave the previous list usable: the next
      // whole-list save would write it over the store that failed to load.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'MedicationsProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  void _sortItems() {
    _items.sort((a, b) => b.takenAt.compareTo(a.takenAt));
  }

  void _notifyAndScheduleSave() {
    notifyListeners();
    _saveDebouncer.call(() async {
      if (!await maySave(who: 'MedicationsProvider', isLoaded: _isLoaded)) {
        return;
      }
      await _storage.saveMedications(_items);
    });
  }

  Medication? getById(String id) {
    try {
      return _items.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<Medication>> addIntake({
    required String name,
    MedicationKind kind = MedicationKind.medication,
    String dose = '',
    MedicationMethod method = MedicationMethod.oral,
    required DateTime takenAt,
    String notes = '',
    String? planId,
    String? scheduledTime,
  }) async {
    if (!ensureLoaded(who: 'MedicationsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'MEDICATIONS_NOT_LOADED',
        ),
      );
    }
    Medication? item;
    try {
      final now = DateTime.now();
      item = Medication(
        id: _uuid.v4(),
        name: name,
        kind: kind,
        dose: dose,
        method: method,
        takenAt: takenAt,
        notes: notes,
        planId: planId,
        scheduledTime: scheduledTime,
        createdAt: now,
        updatedAt: now,
      );
      _items.add(item);
      _sortItems();
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(item);
    } catch (e, s) {
      if (item != null) {
        _items.removeWhere((existing) => existing.id == item!.id);
        _sortItems();
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().errorOccurred,
        code: 'ADD_MEDICATION',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<Result<Medication>> addPlan({
    required String name,
    MedicationKind kind = MedicationKind.medication,
    String dose = '',
    MedicationMethod method = MedicationMethod.oral,
    required List<String> times,
    List<int> weekdays = const [],
    String notes = '',
    bool active = true,
  }) async {
    if (!ensureLoaded(who: 'MedicationsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'MEDICATIONS_NOT_LOADED',
        ),
      );
    }
    final cleanTimes =
        times
            .map((time) => time.trim())
            .where((time) => time.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    if (cleanTimes.isEmpty) {
      final failure = AppException(
        message: currentLocalizations().medicationPlanNoTimes,
        code: 'ADD_MEDICATION_PLAN',
      );
      failure.log();
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }
    Medication? plan;
    try {
      final now = DateTime.now();
      plan = Medication(
        id: _uuid.v4(),
        name: name,
        kind: kind,
        dose: dose,
        method: method,
        takenAt: now,
        notes: notes,
        isPlan: true,
        scheduleTimes: cleanTimes,
        scheduleWeekdays: weekdays.toSet().toList()..sort(),
        planActive: active,
        createdAt: now,
        updatedAt: now,
      );
      _items.add(plan);
      _sortItems();
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(plan);
    } catch (e, s) {
      if (plan != null) {
        _items.removeWhere((existing) => existing.id == plan!.id);
        _sortItems();
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().errorOccurred,
        code: 'ADD_MEDICATION_PLAN',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<void> updatePlan(Medication plan) => updateIntake(plan);

  Future<bool> deletePlan(String id) => deleteIntake(id);

  Future<void> togglePlanActive(Medication plan) async {
    final index = _items.indexWhere((item) => item.id == plan.id);
    if (index == -1) return;
    final previous = _items[index];
    _items[index] = previous.copyWith(planActive: !previous.planActive);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      final restoreIndex = _items.indexWhere((item) => item.id == plan.id);
      if (restoreIndex != -1) _items[restoreIndex] = previous;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppLogger().error(
        'MedicationsProvider: plan toggle failed',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  Future<void> updateIntake(Medication item) async {
    final index = _items.indexWhere((candidate) => candidate.id == item.id);
    if (index == -1) return;
    final previous = _items[index];
    _items[index] = item;
    _sortItems();
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (e, s) {
      final restoreIndex = _items.indexWhere(
        (candidate) => candidate.id == item.id,
      );
      if (restoreIndex != -1) _items[restoreIndex] = previous;
      _sortItems();
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppException(
        message: currentLocalizations().errorOccurred,
        code: 'UPDATE_MEDICATION',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  Future<void> toggleFavorite(String id) async {
    final item = getById(id);
    if (item == null) return;
    await updateIntake(item.copyWith(isFavorite: !item.isFavorite));
    HapticHelper.selection();
  }

  Future<bool> deleteIntake(String id) => batchDelete([id]);

  Future<bool> batchDelete(Iterable<String> ids) async {
    if (!await maySave(who: 'MedicationsProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final selectedIds = ids.toSet();
    if (!_items.any((item) => selectedIds.contains(item.id))) return false;
    final previous = List<Medication>.from(_items);
    _items.removeWhere((item) => selectedIds.contains(item.id));
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _items = previous;
      _sortItems();
      notifyListeners();
      try {
        await _storage.saveMedications(_items);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'MedicationsProvider: delete rollback failed',
          category: LogCategory.provider,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        'MedicationsProvider: delete failed',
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

/// One planned dose and the intake that satisfies it, if any.
class ScheduledMedicationDose {
  const ScheduledMedicationDose({
    required this.plan,
    required this.at,
    required this.time,
    required this.intake,
  });

  final Medication plan;
  final DateTime at;
  final String time;
  final Medication? intake;

  bool get taken => intake != null;
}
