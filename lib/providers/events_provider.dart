// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/event.dart';
import '../models/recurrence_rule.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/notification_service.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/event_type_labels.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';
import 'event_type_configs_provider.dart';

class EventsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<Event> _events = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));
  EventTypeConfigsProvider? _configsProvider;

  EventsProvider({required IStorageService storage}) : _storage = storage;

  set configsProvider(EventTypeConfigsProvider? value) =>
      _configsProvider = value;

  List<Event> get events => _events;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Event> get activeEvents => _events.where((e) => !e.isDeleted).toList();

  List<Event> getEventsForDate(DateTime date) {
    return _events.where((e) => e.occursOn(date) && !e.isDeleted).toList()
      ..sort(compareEventsOnDay);
  }

  Event? getEventById(String id) {
    try {
      return _events.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  List<Event> filterEvents(
    List<Event> source, {
    String searchQuery = '',
    Set<EventType>? typeFilters,
    DateTime? startDate,
    DateTime? endDate,
    bool favoritesOnly = false,
  }) {
    var filtered = source.toList();

    if (favoritesOnly) {
      filtered = filtered.where((e) => e.isFavorite).toList();
    }

    if (searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase().trim();
      filtered = filtered.where((e) {
        return e.title.toLowerCase().contains(q) ||
            e.description.toLowerCase().contains(q) ||
            e.eventType.label.toLowerCase().contains(q) ||
            e.eventType.name.toLowerCase().contains(q) ||
            e.eventType
                .labelOf(currentLocalizations())
                .toLowerCase()
                .contains(q) ||
            e.location.toLowerCase().contains(q);
      }).toList();
    }

    if (typeFilters != null && typeFilters.isNotEmpty) {
      filtered = filtered
          .where((e) => typeFilters.contains(e.eventType))
          .toList();
    }

    if (startDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      filtered = filtered.where((e) {
        // A recurring series that started before the range can still have
        // occurrences inside it: compare against the series end, not the
        // first occurrence.
        final rule = e.recurrence;
        if (rule != null) {
          final seriesEnd = rule.endDate ?? rule.lastOccurrence(e.startDate);
          return seriesEnd == null || !seriesEnd.isBefore(start);
        }
        final compare = e.endDate ?? e.startDate;
        return !compare.isBefore(start);
      }).toList();
    }
    if (endDate != null) {
      final end = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );
      filtered = filtered.where((e) => !e.startDate.isAfter(end)).toList();
    }

    filtered.sort((a, b) => a.startDate.compareTo(b.startDate));
    return filtered;
  }

  Future<void> loadEvents({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final loaded = await _storage.loadEvents();
        if (!isCurrentLoad(generation)) return;
        final active = loaded.where((event) => !event.isDeleted).toList();
        _events = active;
        // The undo action only lives in memory. Once the app restarts there is
        // no screen that can restore a soft-deleted event, so keep the document
        // from growing the store forever.
        if (active.length != loaded.length) {
          try {
            await _storage.saveEvents(active);
          } catch (error, stack) {
            AppLogger().warning(
              'EventsProvider: could not remove deleted events',
              category: LogCategory.provider,
              zone: LogZone.calendar,
              error: error,
              stack: stack,
            );
          }
        }
        if (!isCurrentLoad(generation)) return;
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'EventsProvider: loaded ${_events.length} events',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        // A failed reload must not leave the previous list usable: the next
        // whole-list save would write it over the store that failed to load.
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'EventsProvider: load failed',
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
      if (!await maySave(who: 'EventsProvider', isLoaded: _isLoaded)) return;
      await _storage.saveEvents(_events);
    });
  }

  Future<void> _cancelEventRemindersSafely(String eventId) async {
    try {
      await NotificationService.cancelEventReminders(eventId);
    } catch (error, stack) {
      AppLogger().warning(
        'EventsProvider: could not cancel deleted-event reminders',
        error: error,
        stack: stack,
        category: LogCategory.notification,
        zone: LogZone.calendar,
      );
    }
  }

  Future<void> _syncRemindersForEvent(Event event) async {
    if (event.reminderMinutesBefore == kEventNoReminder) {
      await NotificationService.cancelEventReminders(event.id);
      return;
    }
    final configs = _configsProvider;
    if (configs == null) return;
    final config = configs.getConfigForEventType(event.eventType);
    if (!config.notificationsEnabled) {
      await NotificationService.cancelEventReminders(event.id);
      return;
    }
    await NotificationService.scheduleEventReminders(
      event: event,
      defaultReminderMinutes: config.defaultReminderMinutes,
      additionalReminders: config.additionalReminders,
      remindOnDay: config.remindOnDay,
      remindOnDayHour: config.remindOnDayHour,
      respectQuietHours: config.respectQuietHours,
      notificationSound: config.notificationSound,
    );
  }

  Future<void> rescheduleAllEventReminders() async {
    final configs = _configsProvider;
    if (configs == null) return;
    await NotificationService.rescheduleAllEvents(
      activeEvents,
      configs.getConfigForEventType,
    );
  }

  Future<Result<Event>> addEvent({
    required String title,
    String description = '',
    required DateTime startDate,
    DateTime? endDate,
    bool allDay = false,
    EventType eventType = EventType.other,
    String location = '',
    double? latitude,
    double? longitude,
    String url = '',
    int colorValue = 0xFF000000,
    int? reminderMinutesBefore,
    RecurrenceRule? recurrence,
    List<String> tags = const [],
  }) async {
    if (!ensureLoaded(who: 'EventsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'EVENTS_NOT_LOADED',
        ),
      );
    }
    Event? event;
    try {
      final now = DateTime.now();
      event = Event(
        id: _uuid.v4(),
        title: title,
        description: description,
        startDate: startDate,
        endDate: endDate,
        allDay: allDay,
        eventType: eventType,
        location: location,
        latitude: latitude,
        longitude: longitude,
        url: url,
        colorValue: colorValue,
        reminderMinutesBefore: reminderMinutesBefore,
        recurrence: recurrence,
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
      _events.add(event);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
    } catch (e, s) {
      if (event != null) {
        _events.removeWhere((item) => item.id == event!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'EventsProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.calendar,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorEventCreate,
        code: 'ADD_EVENT',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
    HapticHelper.light();
    try {
      await _syncRemindersForEvent(event);
    } catch (e, s) {
      AppLogger().error(
        'EventsProvider: event reminder scheduling failed',
        error: e,
        stack: s,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
    }
    return Result.success(event);
  }

  Future<Result<Event>> duplicateEvent(String eventId) async {
    final original = getEventById(eventId);
    if (original == null) {
      return Result.failure(
        AppException(
          message: currentLocalizations().eventNotFound,
          code: 'DUPLICATE_EVENT',
        ),
      );
    }
    return addEvent(
      title: currentLocalizations().eventCopyTitle(original.title),
      description: original.description,
      startDate: original.startDate,
      endDate: original.endDate,
      allDay: original.allDay,
      eventType: original.eventType,
      location: original.location,
      latitude: original.latitude,
      longitude: original.longitude,
      url: original.url,
      colorValue: original.colorValue,
      reminderMinutesBefore: original.reminderMinutesBefore,
      recurrence: original.recurrence,
      tags: original.tags,
    );
  }

  Future<Result<Event>> updateEvent(Event event) async {
    final index = _events.indexWhere((e) => e.id == event.id);
    if (index == -1) {
      return Result.failure(
        AppException(
          message: currentLocalizations().eventNotFound,
          code: 'EVENT_NOT_FOUND',
        ),
      );
    }

    final previous = _events[index];
    _events[index] = event;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _events[index] = previous;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventsProvider: update rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventsProvider: update failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      final failure = AppException(
        message: currentLocalizations().notificationErrorEventUpdate,
        code: 'UPDATE_EVENT',
        stackTrace: stack,
      );
      failure.log();
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }

    try {
      await _syncRemindersForEvent(event);
    } catch (error, stack) {
      AppLogger().error(
        'EventsProvider: event reminder scheduling failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
    }
    return Result.success(event);
  }

  Future<void> toggleFavorite(String eventId) async {
    try {
      final index = _events.indexWhere((e) => e.id == eventId);
      if (index != -1) {
        final event = _events[index];
        _events[index] = event.copyWith(isFavorite: !event.isFavorite);
        _notifyAndScheduleSave();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorEventFavorite,
        code: 'TOGGLE_FAVORITE_EVENT',
        stackTrace: s,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorEventFavorite,
      );
    }
  }

  Future<bool> deleteEvent(String eventId) async {
    final index = _events.indexWhere((event) => event.id == eventId);
    if (index == -1) return false;
    final original = _events[index];
    if (original.isDeleted) return true;

    _events[index] = original.copyWith(isDeleted: true);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _events[index] = original;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventsProvider: delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventsProvider: delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      AppException(
        message: currentLocalizations().notificationErrorEventDelete,
        code: 'DELETE_EVENT',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorEventDelete,
      );
      return false;
    }

    await _cancelEventRemindersSafely(eventId);
    HapticHelper.medium();
    return true;
  }

  Future<bool> batchDelete(List<String> eventIds) async {
    final ids = eventIds.toSet();
    final before = List<Event>.from(_events);
    final removedIds = _events
        .where((event) => ids.contains(event.id) && !event.isDeleted)
        .map((event) => event.id)
        .toList();
    if (removedIds.isEmpty) return false;

    _events = _events
        .map(
          (event) =>
              ids.contains(event.id) ? event.copyWith(isDeleted: true) : event,
        )
        .toList();
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _events = before;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventsProvider: batch-delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventsProvider: batch delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      AppException(
        message: currentLocalizations().notificationErrorEventDelete,
        code: 'BATCH_DELETE_EVENT',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorEventDelete,
      );
      return false;
    }

    for (final id in removedIds) {
      await _cancelEventRemindersSafely(id);
    }
    HapticHelper.medium();
    return true;
  }

  Future<bool> restoreEvent(String eventId) async {
    final index = _events.indexWhere((event) => event.id == eventId);
    if (index == -1) return false;
    final deleted = _events[index];
    if (!deleted.isDeleted) return true;

    _events[index] = deleted.copyWith(isDeleted: false);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _events[index] = deleted;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventsProvider: restore rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventsProvider: restore failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      AppException(
        message: currentLocalizations().notificationErrorEventRestore,
        code: 'RESTORE_EVENT',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorEventRestore,
      );
      return false;
    }

    final restored = _events[index];
    try {
      await _syncRemindersForEvent(restored);
    } catch (error, stack) {
      AppLogger().warning(
        'EventsProvider: could not reschedule restored-event reminders',
        error: error,
        stack: stack,
        category: LogCategory.notification,
        zone: LogZone.calendar,
      );
    }
    HapticHelper.light();
    return true;
  }

  Future<bool> permanentDeleteEvent(String eventId) async {
    final index = _events.indexWhere((event) => event.id == eventId);
    if (index == -1) return false;
    final removed = _events.removeAt(index);
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _events.insert(index, removed);
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventsProvider: permanent-delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventsProvider: permanent delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      AppException(
        message: currentLocalizations().notificationErrorEventDeletePermanent,
        code: 'PERM_DELETE_EVENT',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorEventDeletePermanent,
      );
      return false;
    }

    try {
      await NotificationService.cancelEventReminders(eventId);
    } catch (error, stack) {
      AppLogger().warning(
        'EventsProvider: could not cancel permanently deleted-event reminders',
        error: error,
        stack: stack,
        category: LogCategory.notification,
        zone: LogZone.calendar,
      );
    }
    return true;
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
