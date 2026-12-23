// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/trip.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/localization.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class TripsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<Trip> _trips = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  List<Trip>? _pendingTrips;
  List<Trip>? _inProgressTrips;
  List<Trip>? _completedTrips;
  List<Trip>? _cancelledTrips;
  List<Trip>? _upcomingTrips;

  TripsProvider({required IStorageService storage}) : _storage = storage;

  List<Trip> get trips => _trips;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Trip> get pendingTrips => _pendingTrips ??= _trips
      .where((t) => t.status == TripStatus.pending && !t.isArchived)
      .toList();

  List<Trip> get inProgressTrips => _inProgressTrips ??= _trips
      .where((t) => t.status == TripStatus.inProgress && !t.isArchived)
      .toList();

  List<Trip> get completedTrips => _completedTrips ??= _trips
      .where((t) => t.status == TripStatus.completed && !t.isArchived)
      .toList();

  List<Trip> get cancelledTrips => _cancelledTrips ??= _trips
      .where((t) => t.status == TripStatus.cancelled && !t.isArchived)
      .toList();

  List<Trip> get upcomingTrips => _upcomingTrips ??= _trips
      .where((t) => t.isUpcoming && !t.isArchived)
      .toList();

  List<Trip> get activeTrips =>
      _trips.where((t) => t.isActive && !t.isArchived).toList();

  Future<void> loadTrips({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final trips = await _storage.loadTrips();
        if (!isCurrentLoad(generation)) return;
        _trips = trips;
        _markDirty();
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'TripsProvider: loaded ${_trips.length} trips',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        // A failed reload must not leave the previous list usable: the next
        // whole-list save would write it over the store that failed to load.
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'TripsProvider: load failed',
          error: e,
          stack: st,
          category: LogCategory.provider,
        );
      }
      if (isCurrentLoad(generation)) notifyListeners();
    },
  );

  void _markDirty() {
    _pendingTrips = null;
    _inProgressTrips = null;
    _completedTrips = null;
    _cancelledTrips = null;
    _upcomingTrips = null;
  }

  void _notifyAndScheduleSave() {
    _markDirty();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'TripsProvider', isLoaded: _isLoaded)) return;
      await _storage.saveTrips(_trips);
    });
  }

  Trip? getTripById(String id) {
    try {
      return _trips.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<Trip>> addTrip({
    required String title,
    String description = '',
    String destination = '',
    double? latitude,
    double? longitude,
    DateTime? startDate,
    DateTime? endDate,
    TripStatus status = TripStatus.pending,
    List<String> photos = const [],
    String notes = '',
    String? companion,
    int? rating,
  }) async {
    if (!ensureLoaded(who: 'TripsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'TRIPS_NOT_LOADED',
        ),
      );
    }
    Trip? trip;
    try {
      trip = Trip(
        id: _uuid.v4(),
        title: title,
        description: description,
        destination: destination,
        latitude: latitude,
        longitude: longitude,
        startDate: startDate,
        endDate: endDate,
        status: status,
        photos: photos,
        notes: notes,
        companion: companion,
        rating: rating,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _trips.add(trip);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(trip);
    } catch (e, s) {
      if (trip != null) {
        _trips.removeWhere((existing) => existing.id == trip!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorTripCreate,
        code: 'ADD_TRIP',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<void> updateTrip(Trip trip) async {
    final index = _trips.indexWhere((t) => t.id == trip.id);
    if (index == -1) return;
    final previous = _trips[index];
    _trips[index] = trip;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (e, s) {
      _trips[index] = previous;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppException(
        message: currentLocalizations().notificationErrorTripUpdate,
        code: 'UPDATE_TRIP',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTripUpdate);
    }
  }

  Future<void> toggleTripStatus(String tripId) async {
    try {
      final index = _trips.indexWhere((t) => t.id == tripId);
      if (index != -1) {
        final trip = _trips[index];
        final newStatus = trip.status == TripStatus.completed
            ? TripStatus.pending
            : TripStatus.completed;
        _trips[index] = trip.copyWith(status: newStatus);
        _notifyAndScheduleSave();
        HapticHelper.light();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTripStatus,
        code: 'TOGGLE_TRIP',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTripStatus);
    }
  }

  Future<void> toggleFavorite(String tripId) async {
    final trip = getTripById(tripId);
    if (trip == null) return;
    await updateTrip(trip.copyWith(isFavorite: !trip.isFavorite));
    if (getTripById(tripId)?.isFavorite == !trip.isFavorite) {
      HapticHelper.selection();
    }
  }

  Future<bool> deleteTrip(String tripId) => batchDelete([tripId]);

  Future<bool> batchDelete(Iterable<String> tripIds) async {
    if (!await maySave(who: 'TripsProvider', isLoaded: _isLoaded)) return false;
    final ids = tripIds.toSet();
    final previousTrips = List<Trip>.from(_trips);
    if (!_trips.any((trip) => ids.contains(trip.id))) return false;

    try {
      _trips.removeWhere((trip) => ids.contains(trip.id));
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _trips = previousTrips;
      notifyListeners();
      try {
        await _storage.saveTrips(_trips);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TripsProvider: delete rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.travel,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppException(
        message: currentLocalizations().notificationErrorTripDelete,
        code: 'DELETE_TRIP',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TripsProvider: trip deletion failed',
        category: LogCategory.provider,
        zone: LogZone.travel,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTripDelete);
      return false;
    }
  }

  Future<bool> restoreTrip(Trip trip) async {
    if (_trips.any((item) => item.id == trip.id)) return true;
    if (!await maySave(who: 'TripsProvider', isLoaded: _isLoaded)) return false;

    _trips.add(trip);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _trips.removeWhere((item) => item.id == trip.id);
      _markDirty();
      notifyListeners();
      AppLogger().error(
        'TripsProvider: trip restore failed',
        category: LogCategory.provider,
        zone: LogZone.travel,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTripRestore);
      return false;
    }
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }

  int get totalTrips => _trips.length;
  int get completedCount =>
      _trips.where((t) => t.status == TripStatus.completed).length;
  int get pendingCount => _trips
      .where((t) => t.status == TripStatus.pending && !t.isArchived)
      .length;
  int get activeCount =>
      _trips.where((t) => t.isActive && !t.isArchived).length;
}
