// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/parking_record.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/storage/attachment_references.dart';
import '../utils/debouncer.dart';
import '../utils/localization.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class ParkingProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final Set<String>? Function()? _referencedAttachmentPaths;
  List<ParkingRecord> _records = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  ParkingProvider({
    required IStorageService storage,
    Set<String>? Function()? referencedAttachmentPaths,
  }) : _storage = storage,
       _referencedAttachmentPaths = referencedAttachmentPaths;

  List<ParkingRecord> get records => _records;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<ParkingRecord> get activeRecords =>
      _records.where((r) => r.isActive && !r.isDeleted).toList();

  List<ParkingRecord> get historyRecords =>
      _records.where((r) => !r.isActive && !r.isDeleted).toList();

  Future<void> loadRecords({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final records = await _storage.loadParkingRecords();
        if (!isCurrentLoad(generation)) return;
        _records = records;
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'ParkingProvider: loaded ${_records.length} parking records',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        // A failed reload must not leave the previous list usable: the next
        // whole-list save would write it over the store that failed to load.
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'ParkingProvider: load failed',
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
      if (!await maySave(who: 'ParkingProvider', isLoaded: _isLoaded)) return;
      await _storage.saveParkingRecords(_records);
    });
  }

  ParkingRecord? getRecordById(String id) {
    try {
      return _records.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<ParkingRecord>> addRecord({
    required double latitude,
    required double longitude,
    required String address,
    DateTime? parkedAt,
    String? notes,
    String? photoUrl,
    String? spotLabel,
    String? vehiclePlate,
  }) async {
    if (!ensureLoaded(who: 'ParkingProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'PARKING_NOT_LOADED',
        ),
      );
    }
    ParkingRecord? record;
    try {
      record = ParkingRecord(
        id: _uuid.v4(),
        latitude: latitude,
        longitude: longitude,
        address: address,
        parkedAt: parkedAt ?? DateTime.now(),
        notes: notes,
        photoUrl: photoUrl,
        spotLabel: spotLabel,
        vehiclePlate: vehiclePlate,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _records.add(record);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(record);
    } catch (e, s) {
      if (record != null) {
        _records.removeWhere((item) => item.id == record!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ParkingProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.parking,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorParkingCreate,
        code: 'ADD_PARKING',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<void> finishParking(String recordId) async {
    try {
      final index = _records.indexWhere((r) => r.id == recordId);
      if (index != -1) {
        _records[index] = _records[index].copyWith(
          isActive: false,
          leftAt: DateTime.now(),
        );
        _notifyAndScheduleSave();
        HapticHelper.light();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorParkingFinish,
        code: 'FINISH_PARKING',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorParkingFinish);
    }
  }

  Future<void> updateRecord(ParkingRecord record) async {
    final index = _records.indexWhere((r) => r.id == record.id);
    if (index == -1) return;
    final previous = _records[index];
    final previousPhoto = previous.photoUrl;
    try {
      _records[index] = record;
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
    } catch (e, s) {
      if (index < _records.length && _records[index].id == record.id) {
        _records[index] = previous;
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ParkingProvider: update rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.parking,
          );
        }
      }
      AppException(
        message: currentLocalizations().notificationErrorParkingUpdate,
        code: 'UPDATE_PARKING',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorParkingUpdate);
      return;
    }

    if (previousPhoto != null && previousPhoto != record.photoUrl) {
      final externalLive = _referencedAttachmentPaths?.call();
      if (_referencedAttachmentPaths == null || externalLive != null) {
        try {
          final referenced = await collectReferencedAttachmentPaths(
            _storage,
            livePaths: <String>{
              for (final item in _records)
                if (item.photoUrl != null) item.photoUrl!,
              ...?externalLive,
            },
          );
          if (!referenced.contains(previousPhoto)) {
            await _storage.deleteAttachment(previousPhoto);
          }
        } catch (error, stack) {
          AppLogger().warning(
            'ParkingProvider: could not clean the replaced photo',
            category: LogCategory.provider,
            zone: LogZone.parking,
            error: error,
            stack: stack,
          );
        }
      }
    }
  }

  Future<void> toggleFavorite(String recordId) async {
    final record = getRecordById(recordId);
    if (record == null) return;
    await updateRecord(record.copyWith(isFavorite: !record.isFavorite));
    HapticHelper.selection();
  }

  Future<bool> deleteRecord(String recordId) => batchDelete([recordId]);

  Future<bool> batchDelete(Iterable<String> recordIds) async {
    if (!await maySave(who: 'ParkingProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final ids = recordIds.toSet();
    final previousRecords = List<ParkingRecord>.from(_records);
    final removed = _records
        .where((record) => ids.contains(record.id))
        .toList();
    if (removed.isEmpty) return false;

    try {
      _records.removeWhere((record) => ids.contains(record.id));
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      for (final photo
          in removed
              .map((record) => record.photoUrl)
              .whereType<String>()
              .toSet()) {
        _scheduleAttachmentCleanup(photo);
      }
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _records = previousRecords;
      notifyListeners();
      try {
        await _storage.saveParkingRecords(_records);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'ParkingProvider: delete rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.parking,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppException(
        message: currentLocalizations().notificationErrorParkingDelete,
        code: 'DELETE_PARKING',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'ParkingProvider: record deletion failed',
        category: LogCategory.provider,
        zone: LogZone.parking,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorParkingDelete);
      return false;
    }
  }

  void _scheduleAttachmentCleanup(String photo) {
    unawaited(
      Future<void>.delayed(InAppNotification.actionDuration, () async {
        final externalLive = _referencedAttachmentPaths?.call();
        if (_referencedAttachmentPaths != null && externalLive == null) {
          return;
        }
        try {
          final referenced = await collectReferencedAttachmentPaths(
            _storage,
            livePaths: <String>{
              for (final record in _records)
                if (record.photoUrl != null) record.photoUrl!,
              ...?externalLive,
            },
          );
          if (referenced.contains(photo)) return;
          await _storage.deleteAttachment(photo);
        } catch (error, stack) {
          AppLogger().warning(
            'ParkingProvider: deleted-record photo cleanup failed',
            category: LogCategory.provider,
            zone: LogZone.parking,
            error: error,
            stack: stack,
          );
        }
      }),
    );
  }

  Future<bool> restoreRecord(ParkingRecord record) async {
    if (_records.any((item) => item.id == record.id)) return true;
    if (!await maySave(who: 'ParkingProvider', isLoaded: _isLoaded)) {
      return false;
    }

    _records.add(record);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _records.removeWhere((item) => item.id == record.id);
      notifyListeners();
      AppLogger().error(
        'ParkingProvider: record restore failed',
        category: LogCategory.provider,
        zone: LogZone.parking,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorParkingRestore);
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
