// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import '../../utils/logging.dart';
import 'engine/storage_engine.dart';
import 'storage_config.dart';
import 'storage_recovery_exception.dart';

class SettingsStorage {
  final StorageEngine _engine;
  Map<String, dynamic> _cache = {};
  Future<void> _writeTail = Future<void>.value();

  SettingsStorage(this._engine);

  String get _path =>
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';

  bool get isEmpty => _cache.isEmpty;

  Future<void> load() async {
    final data = await _engine.readString(_path);
    if (data == null) {
      _cache = {};
    } else {
      try {
        final decoded = jsonDecode(data);
        if (decoded is! Map) {
          throw const FormatException('Stored settings must be a JSON object.');
        }
        _cache = Map<String, dynamic>.from(decoded);
      } on Object catch (error, stack) {
        AppLogger().warning(
          'Stored settings could not be decoded; backup recovery is required',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
        Error.throwWithStackTrace(
          StorageRecoveryRequiredException(
            'Stored settings are malformed.',
            path: _path,
            cause: error,
          ),
          stack,
        );
      }
    }
    AppLogger().info(
      'Settings loaded (${_cache.length} keys)',
      category: LogCategory.storage,
    );
  }

  Future<void> save() {
    // Several callers share this cache (SettingsProvider, TagsProvider and the
    // onboarding screen). Serialise whole-file writes so an older snapshot
    // cannot finish after a newer one and drop the newer keys.
    final next = _writeTail.then((_) async {
      await _engine.writeString(_path, jsonEncode(_cache));
      AppLogger().info(
        'Settings saved (${_cache.length} keys)',
        category: LogCategory.storage,
      );
    });
    _writeTail = next.then((_) {}, onError: (_) {});
    return next;
  }

  String? getString(String key) {
    final value = _cache[key];
    return value is String ? value : null;
  }

  bool getBool(String key, {bool defaultValue = false}) {
    final value = _cache[key];
    return value is bool ? value : defaultValue;
  }

  int getInt(String key, {int defaultValue = 0}) {
    final value = _cache[key];
    if (value is int) return value;
    if (value is double && !value.isNaN && !value.isInfinite) {
      return value.round();
    }
    return defaultValue;
  }

  double getDouble(String key, {double defaultValue = 0.0}) {
    final value = _cache[key];
    if (value is num && !value.isNaN && !value.isInfinite) {
      return value.toDouble();
    }
    return defaultValue;
  }

  List<String> getStringList(String key) {
    final value = _cache[key];
    if (value is! List) return [];
    return [
      for (final item in value)
        if (item is String) item,
    ];
  }

  Future<void> setString(String key, String value) async {
    _cache[key] = value;
    await save();
  }

  Future<void> setBool(String key, bool value) async {
    _cache[key] = value;
    await save();
  }

  Future<void> setInt(String key, int value) async {
    _cache[key] = value;
    await save();
  }

  Future<void> setDouble(String key, double value) async {
    _cache[key] = value;
    await save();
  }

  Future<void> setStringList(String key, List<String> value) async {
    _cache[key] = value;
    await save();
  }

  Future<void> setAll(Map<String, dynamic> entries) async {
    for (final entry in entries.entries) {
      _cache[entry.key] = entry.value;
    }
    await save();
  }

  Future<void> remove(String key) async {
    _cache.remove(key);
    await save();
  }

  Future<void> removeAll(Iterable<String> keys) async {
    for (final key in keys) {
      _cache.remove(key);
    }
    await save();
    AppLogger().info(
      'Settings removed ${keys.length} keys',
      category: LogCategory.storage,
    );
  }

  Future<void> clear() async {
    _cache.clear();
    await save();
    AppLogger().info('Settings cache cleared', category: LogCategory.storage);
  }
}
