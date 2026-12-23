// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/goal.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class GoalsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<Goal> _goals = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  /// Cleans reverse links after a goal leaves the trash for good.
  Future<void> Function(String goalId)? onPermanentlyDeleted;

  GoalsProvider({required IStorageService storage}) : _storage = storage;

  List<Goal>? __monthlyGoals;
  List<Goal>? __quarterlyGoals;
  List<Goal>? __yearlyGoals;

  List<Goal> get goals => _goals;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Goal> get monthlyGoals => __monthlyGoals ??= _goals
      .where((g) => g.horizon == GoalHorizon.monthly)
      .toList();
  List<Goal> get quarterlyGoals => __quarterlyGoals ??= _goals
      .where((g) => g.horizon == GoalHorizon.quarterly)
      .toList();
  List<Goal> get yearlyGoals => __yearlyGoals ??= _goals
      .where((g) => g.horizon == GoalHorizon.yearly)
      .toList();

  Goal? getGoalById(String id) {
    try {
      return _goals.firstWhere((g) => g.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadGoals({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final goals = await _storage.loadGoals();
        if (!isCurrentLoad(generation)) return;
        _goals = goals;
        _markDirty();
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'GoalsProvider: loaded ${_goals.length} goals',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'GoalsProvider: load failed',
          error: e,
          stack: st,
          category: LogCategory.provider,
        );
      }
      if (isCurrentLoad(generation)) notifyListeners();
    },
  );

  void _markDirty() {
    __monthlyGoals = null;
    __quarterlyGoals = null;
    __yearlyGoals = null;
  }

  void _notifyAndScheduleSave() {
    _markDirty();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'GoalsProvider', isLoaded: _isLoaded)) return;
      await _storage.saveGoals(_goals);
    });
  }

  Future<Result<Goal>> addGoal({
    required String title,
    String description = '',
    GoalHorizon horizon = GoalHorizon.quarterly,
    List<String> projectIds = const [],
    String? metricLabel,
    double targetValue = 100,
    double currentValue = 0,
    int colorValue = 0xFF8B5CF6,
    List<String> tags = const [],
  }) async {
    if (!ensureLoaded(who: 'GoalsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'GOALS_NOT_LOADED',
        ),
      );
    }
    Goal? goal;
    try {
      final now = DateTime.now();
      goal = Goal(
        id: _uuid.v4(),
        title: title,
        description: description,
        horizon: horizon,
        projectIds: projectIds,
        metricLabel: metricLabel ?? currentLocalizations().progress,
        targetValue: targetValue,
        currentValue: currentValue,
        colorValue: colorValue,
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
      _goals.add(goal);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(goal);
    } catch (e, s) {
      if (goal != null) {
        _goals.removeWhere((item) => item.id == goal!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'GoalsProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.goals,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorGoalCreate,
        code: 'ADD_GOAL',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<Result<Goal>> duplicateGoal(String goalId) async {
    final original = getGoalById(goalId);
    if (original == null) {
      // Without this the toast said "duplicado" and nothing else happened: the
      // caller only shows its success message when the Result is a success.
      final error = AppException(
        message: currentLocalizations().goalNotFound,
        code: 'DUPLICATE_GOAL',
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
    return addGoal(
      title: currentLocalizations().goalCopyTitle(original.title),
      description: original.description,
      horizon: original.horizon,
      projectIds: original.projectIds,
      metricLabel: original.metricLabel,
      targetValue: original.targetValue,
      currentValue: 0,
      colorValue: original.colorValue,
      tags: original.tags,
    );
  }

  /// Applies several goal edits and saves the collection once.
  Future<bool> updateGoals(Iterable<Goal> updated) async {
    if (!_isLoaded) return false;
    final previous = List<Goal>.from(_goals);
    var changed = false;
    for (final goal in updated) {
      final index = _goals.indexWhere((item) => item.id == goal.id);
      if (index == -1) continue;
      _goals[index] = goal;
      changed = true;
    }
    if (!changed) return true;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _goals = previous;
      _notifyAndScheduleSave();
      AppLogger().error(
        'GoalsProvider: batch update persistence failed',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  Future<bool> updateGoal(Goal goal) async {
    try {
      final index = _goals.indexWhere((g) => g.id == goal.id);
      if (index == -1) return false;
      final previous = _goals[index];
      _goals[index] = goal;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (error, stack) {
        _goals[index] = previous;
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'GoalsProvider: update rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.goals,
          );
        }
        AppLogger().error(
          'GoalsProvider: goal update persistence failed',
          error: error,
          stack: stack,
          category: LogCategory.provider,
          zone: LogZone.goals,
        );
        showErrorDialog(currentLocalizations().notificationErrorGoalUpdate);
        return false;
      }
      AppLogger().info(
        'GoalsProvider: goal updated: ${goal.id}',
        category: LogCategory.provider,
      );
      return true;
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorGoalUpdate,
        code: 'UPDATE_GOAL',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorGoalUpdate);
      return false;
    }
  }

  Future<void> toggleFavorite(String goalId) async {
    try {
      final index = _goals.indexWhere((g) => g.id == goalId);
      if (index != -1) {
        final goal = _goals[index];
        _goals[index] = goal.copyWith(isFavorite: !goal.isFavorite);
        _notifyAndScheduleSave();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorGoalFavorite,
        code: 'TOGGLE_FAVORITE_GOAL',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorGoalFavorite);
    }
  }

  Future<bool> batchDelete(List<String> goalIds) async {
    try {
      final ids = goalIds.toSet();
      final selected = _goals.where((goal) => ids.contains(goal.id)).toList();
      if (selected.isEmpty) return false;

      final trash = await _storage.loadTrashGoals();
      for (final goal in selected) {
        if (!trash.any((item) => item.id == goal.id)) {
          trash.add(goal.copyWith());
        }
      }
      // Pending edits must reach disk before the move: the full-list save
      // deletes documents missing from its list, so if it ran during the trash
      // write it would destroy the active document before the recoverable
      // copy exists.
      await _saveDebouncer.flush();
      final previousGoals = List<Goal>.from(_goals);
      // Remove the live entries before the trash write so a queued full-list
      // save cannot recreate them while they are being moved.
      _goals.removeWhere((goal) => ids.contains(goal.id));
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashGoals(trash);
      } catch (_) {
        _goals = previousGoals;
        _markDirty();
        notifyListeners();
        try {
          await _storage.saveGoals(_goals);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'GoalsProvider: batch delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.goals,
          );
        }
        rethrow;
      }
      HapticHelper.medium();
      AppLogger().info(
        'GoalsProvider: moved ${selected.length} goal(s) to trash',
        category: LogCategory.provider,
        zone: LogZone.goals,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorGoalDelete,
        code: 'BATCH_DELETE_GOALS',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'GoalsProvider: batch deletion failed',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorGoalDelete);
      return false;
    }
  }

  Future<bool> deleteGoal(String goalId) async {
    try {
      final index = _goals.indexWhere((goal) => goal.id == goalId);
      if (index == -1) return false;
      final goal = _goals[index];
      final trash = await _storage.loadTrashGoals();
      if (!trash.any((item) => item.id == goalId)) {
        trash.add(goal.copyWith());
      }
      // Pending edits must reach disk before the move: the full-list save
      // deletes documents missing from its list, so if it ran during the trash
      // write it would destroy the active document before the recoverable
      // copy exists.
      await _saveDebouncer.flush();

      final previousGoals = List<Goal>.from(_goals);
      // Remove the live entry before the trash write so a queued full-list save
      // cannot recreate it while it is being moved.
      _goals.removeWhere((item) => item.id == goalId);
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashGoals(trash);
      } catch (_) {
        _goals = previousGoals;
        _markDirty();
        notifyListeners();
        try {
          await _storage.saveGoals(_goals);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'GoalsProvider: delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.goals,
          );
        }
        rethrow;
      }
      HapticHelper.medium();
      AppLogger().info(
        'GoalsProvider: goal moved to trash: $goalId',
        category: LogCategory.provider,
        zone: LogZone.goals,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorGoalDelete,
        code: 'DELETE_GOAL',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'GoalsProvider: goal deletion failed',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorGoalDelete);
      return false;
    }
  }

  Future<bool> restoreGoal(String goalId) async {
    try {
      final trash = await _storage.loadTrashGoals();
      final index = trash.indexWhere((goal) => goal.id == goalId);
      if (index == -1) return false;

      final goal = trash[index];
      await _storage.restoreDocumentFromTrash(goalId, expectedType: 'goal');
      if (!_goals.any((item) => item.id == goalId)) _goals.add(goal);
      _markDirty();
      notifyListeners();
      HapticHelper.light();
      AppLogger().info(
        'GoalsProvider: goal restored: $goalId',
        category: LogCategory.provider,
        zone: LogZone.goals,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorGoalRestore,
        code: 'RESTORE_GOAL',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'GoalsProvider: goal restore failed',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorGoalRestore);
      return false;
    }
  }

  Future<bool> permanentDeleteGoal(String goalId) async {
    try {
      await _storage.deleteTrashDocument(goalId);
      try {
        await onPermanentlyDeleted?.call(goalId);
      } catch (error, stack) {
        AppLogger().warning(
          'GoalsProvider: permanent-delete link cleanup failed',
          category: LogCategory.provider,
          zone: LogZone.goals,
          error: error,
          stack: stack,
        );
      }
      return true;
    } catch (_, stack) {
      AppException(
        message: currentLocalizations().notificationErrorGoalPermanentDelete,
        code: 'PERM_DELETE_GOAL',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorGoalDelete);
      return false;
    }
  }

  Future<void> clearProjectLink(String projectId) async {
    if (!_isLoaded) return;
    var changed = false;
    _goals = _goals.map((goal) {
      if (!goal.projectIds.contains(projectId)) return goal;
      changed = true;
      return goal.copyWith(
        projectIds: List<String>.from(goal.projectIds)..remove(projectId),
      );
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'GoalsProvider: could not persist a deleted-project link cleanup',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> clearTag(String tagId) async {
    if (!_isLoaded) return;
    var changed = false;
    _goals = _goals.map((goal) {
      if (!goal.tags.contains(tagId)) return goal;
      changed = true;
      return goal.copyWith(tags: List<String>.from(goal.tags)..remove(tagId));
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'GoalsProvider: could not persist a deleted-tag cleanup',
        category: LogCategory.provider,
        zone: LogZone.goals,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
