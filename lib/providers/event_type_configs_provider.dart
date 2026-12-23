// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../core/result.dart';
import '../models/event.dart';
import '../models/event_type_config.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';
import '../utils/save_guard.dart';

class EventTypeConfigsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  List<EventTypeConfig> _configs = [];
  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  EventTypeConfigsProvider({required IStorageService storage})
    : _storage = storage;

  VoidCallback? onConfigsChanged;

  List<EventTypeConfig> get configs => _configs;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  EventTypeConfig? getConfigById(String id) {
    try {
      return _configs.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  EventTypeConfig getConfigForEventType(EventType type) {
    final id = 'builtin_${type.name}';
    return _configs.firstWhere(
      (c) => c.id == id,
      orElse: () => EventTypeConfig.fromBuiltIn(type),
    );
  }

  EventTypeConfig? getConfigByBuiltInType(EventType type) {
    try {
      return _configs.firstWhere((c) => c.builtInType == type);
    } catch (_) {
      return null;
    }
  }

  List<EventTypeConfig> get allConfigs => _configs;

  List<EventType> get availableEventTypes {
    final available = <EventType>[];
    for (final config in _configs) {
      if (config.builtInType != null &&
          !available.contains(config.builtInType)) {
        available.add(config.builtInType!);
      }
    }
    if (available.isEmpty) return EventType.values;
    return available;
  }

  Future<bool> restoreDefaults() async {
    if (!_isLoaded) return false;
    final previous = List<EventTypeConfig>.from(_configs);
    _configs = EventType.values
        .map((type) => EventTypeConfig.fromBuiltIn(type))
        .toList();
    return _persistConfigMutation(
      previous,
      message: currentLocalizations().notificationErrorEventTypeReset,
      code: 'RESET_EVENT_TYPES',
    );
  }

  Future<void> loadConfigs({bool force = false}) async {
    if (_isLoaded && !force) return;
    final generation = beginLoad();
    try {
      final configs = await _storage.loadEventTypeConfigs();
      if (!isCurrentLoad(generation)) return;
      _configs = configs;
      if (_configs.isEmpty) {
        _configs = EventType.values
            .map((t) => EventTypeConfig.fromBuiltIn(t))
            .toList();
      }
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'EventTypeConfigsProvider: loaded ${_configs.length} configs',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // Keep `isLoaded` false and do NOT seed the built-ins: saving them now
      // would replace the stored configs. Readers already fall back to the
      // built-ins through `getConfigForEventType`, so the app keeps working.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'EventTypeConfigsProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  void _notifyAndScheduleSave() {
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // replace every stored config with this session's handful.
      if (!await maySave(
        who: 'EventTypeConfigsProvider',
        isLoaded: _isLoaded,
      )) {
        return;
      }
      await _storage.saveEventTypeConfigs(_configs);
    });
    onConfigsChanged?.call();
  }

  Future<bool> updateConfig(EventTypeConfig config) async {
    if (!_isLoaded) return false;
    final index = _configs.indexWhere((item) => item.id == config.id);
    if (index == -1) return false;
    final previous = List<EventTypeConfig>.from(_configs);
    _configs[index] = config;
    return _persistConfigMutation(
      previous,
      message: currentLocalizations().notificationErrorEventTypeSave,
      code: 'UPDATE_EVENT_TYPE',
    );
  }

  Future<bool> deleteConfig(String configId) async {
    if (!_isLoaded || _configs.length <= 1) return false;
    final index = _configs.indexWhere((config) => config.id == configId);
    if (index == -1) return false;
    final config = _configs[index];
    if (config.isBuiltIn &&
        _configs.where((item) => item.isBuiltIn).length <= 1) {
      return false;
    }
    final previous = List<EventTypeConfig>.from(_configs);
    _configs.removeAt(index);
    final deleted = await _persistConfigMutation(
      previous,
      message: currentLocalizations().notificationErrorEventTypeDelete,
      code: 'DELETE_EVENT_TYPE',
    );
    if (deleted) HapticHelper.medium();
    return deleted;
  }

  Future<bool> restoreConfig(EventTypeConfig config) async {
    if (!_isLoaded) return false;
    if (_configs.any((existing) => existing.id == config.id)) return true;
    final previous = List<EventTypeConfig>.from(_configs);
    _configs.add(config);
    return _persistConfigMutation(
      previous,
      message: currentLocalizations().notificationErrorEventTypeRestore,
      code: 'RESTORE_EVENT_TYPE',
    );
  }

  Future<bool> restoreConfigurations(List<EventTypeConfig> configs) async {
    if (!_isLoaded) return false;
    final previous = List<EventTypeConfig>.from(_configs);
    _configs = List<EventTypeConfig>.from(configs);
    return _persistConfigMutation(
      previous,
      message: currentLocalizations().notificationErrorEventTypeReset,
      code: 'RESTORE_EVENT_TYPES',
    );
  }

  Future<bool> _persistConfigMutation(
    List<EventTypeConfig> previous, {
    required String message,
    required String code,
  }) async {
    _notifyAndScheduleSave();
    try {
      await flush();
      return true;
    } catch (error, stack) {
      _configs = previous;
      _notifyAndScheduleSave();
      try {
        await flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'EventTypeConfigsProvider: rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.calendar,
        );
      }
      AppLogger().error(
        'EventTypeConfigsProvider: mutation failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.calendar,
      );
      AppException(message: message, code: code, stackTrace: stack).log();
      showErrorDialog(message);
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
