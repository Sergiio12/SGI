// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode, ValueNotifier;
import 'package:path_provider/path_provider.dart';

import 'error_log_store.dart';
import 'file_log_sink.dart';

// =====================================================================
// LOG LEVEL
// =====================================================================

enum LogLevel { debug, info, warning, error }

/// Stable functional areas used to filter in-memory diagnostics from Settings.
enum LogZone {
  general,
  home,
  today,
  tasks,
  projects,
  goals,
  notes,
  calendar,
  finance,
  diary,
  travel,
  parking,
  library,
  settings,
  trash,
  security,
  storage,
  notifications,
  sync,
  backup,
  debug,
}

const bool internalDiagnosticsEnabled = bool.fromEnvironment(
  'SGI_INTERNAL_DIAGNOSTICS',
);

bool get debugToolsAvailable => kDebugMode || internalDiagnosticsEnabled;

// =====================================================================
// LOG CATEGORY
// =====================================================================

class LogCategory {
  final String name;
  const LogCategory._(this.name);

  static const storage = LogCategory._('STORAGE');
  static const provider = LogCategory._('PROVIDER');
  static const ui = LogCategory._('UI');
  static const network = LogCategory._('NETWORK');
  static const auth = LogCategory._('AUTH');
  static const sync = LogCategory._('SYNC');
  static const backup = LogCategory._('BACKUP');
  static const notification = LogCategory._('NOTIFICATION');
  static const export_ = LogCategory._('EXPORT');
  static const lifecycle = LogCategory._('LIFECYCLE');
  static const system = LogCategory._('SYSTEM');
  static const unhandled = LogCategory._('UNHANDLED');

  @override
  String toString() => name;
}

// =====================================================================
// LOG ENTRY (structured)
// =====================================================================

class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final LogCategory category;
  final LogZone zone;
  final String message;
  final String? error;
  final String? stackTrace;
  final String? sourceFile;
  final int? sourceLine;

  LogEntry({
    required this.timestamp,
    required this.level,
    required this.category,
    required this.zone,
    required this.message,
    this.error,
    this.stackTrace,
    this.sourceFile,
    this.sourceLine,
  });

  // The logger runs before runApp, when the app locale may just have been
  // selected but flutter_localizations has not loaded its date symbols yet.
  // DateFormat would then throw and the log write itself would fail. A plain
  // fixed-format timestamp keeps startup logging independent of the locale.
  String get formattedTimestamp {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${timestamp.year}-${two(timestamp.month)}-${two(timestamp.day)} '
        '${two(timestamp.hour)}:${two(timestamp.minute)}:'
        '${two(timestamp.second)}.'
        '${timestamp.millisecond.toString().padLeft(3, '0')}';
  }

  /// Human readable line for the debug console and the diagnostics screen.
  ///
  /// The zone tag is only printed when it adds information: a zone resolved
  /// from its own category (e.g. `[BACKUP] [BACKUP]`) is redundant noise.
  String toConsoleString() {
    final ts = formattedTimestamp;
    final lvl = level.name.toUpperCase();
    final cat = category.name;
    final area = zone.name.toUpperCase();
    final zoneTag = area == cat ? '' : ' [$area]';
    final src = sourceFile != null ? ' ${sourceFile!}:${sourceLine ?? 0}' : '';
    final err = error != null ? '\n  └─ Error: $error' : '';
    final st = stackTrace != null ? '\n  └─ Stack:\n$stackTrace' : '';
    return '$ts [$lvl] [$cat]$zoneTag $message$src$err$st';
  }

  Map<String, dynamic> toJson() => {
    'ts': timestamp.toIso8601String(),
    'level': level.name,
    'category': category.name,
    'zone': zone.name,
    'message': message,
    if (error != null) 'error': error,
    if (stackTrace != null) 'stack': stackTrace,
    if (sourceFile != null) 'file': sourceFile,
    if (sourceLine != null) 'line': sourceLine,
  };
}

// =====================================================================
// LOGGER CORE
// =====================================================================

class AppLogger {
  static final AppLogger _instance = AppLogger._();
  factory AppLogger() => _instance;
  AppLogger._();

  final List<LogEntry> _buffer = [];
  final List<LogEntry> _errorBuffer = [];
  final ValueNotifier<int> changes = ValueNotifier<int>(0);
  bool _initialized = false;
  bool _consoleOutput = kDebugMode;
  bool _diagnosticsEnabled = debugToolsAvailable;
  LogLevel _minLevel = debugToolsAvailable ? LogLevel.debug : LogLevel.warning;

  bool get diagnosticsEnabled => _diagnosticsEnabled;

  static const int _maxBufferSize = 2000;
  static const int _maxErrorBuffer = 500;

  // ===================================================================
  // INIT
  // ===================================================================

  Future<void> init({
    bool consoleOutput = kDebugMode,
    LogLevel? minLevel,
  }) async {
    if (_initialized) return;
    _consoleOutput = consoleOutput;
    _minLevel =
        minLevel ?? (debugToolsAvailable ? LogLevel.debug : LogLevel.warning);
    _initialized = true;

    // Older builds could persist diagnostic logs as plaintext beside the
    // encrypted data root. Remove those legacy logs and keep future logs only
    // in the bounded in-memory buffer / debug console, plus the error-only
    // on-device report written by the [ErrorLogStore].
    try {
      final appDocuments = await getApplicationDocumentsDirectory();
      final legacyLogs = Directory('${appDocuments.path}/logs');
      if (await legacyLogs.exists()) await legacyLogs.delete(recursive: true);
    } catch (_) {
      // Logging must never block startup if the platform storage is unavailable.
    }
    try {
      await ErrorLogStore.instance.initialize();
    } catch (_) {
      // Persisting errors is best effort and must never delay startup.
    }
    // The readable session log only exists while diagnostics are available:
    // release builds keep the error-only report and nothing else on disk.
    try {
      await FileLogSink.instance.initialize(enabled: debugToolsAvailable);
    } catch (_) {
      // Writing the session log is best effort and must never delay startup.
    }
    info(
      'Logger initialized (in-memory diagnostics + local error report'
      '${debugToolsAvailable ? ' + readable file log' : ''})',
      category: LogCategory.system,
    );
  }

  // ===================================================================
  // CONFIG
  // ===================================================================

  void setMinLevel(LogLevel level) => _minLevel = level;
  void setConsoleOutput(bool enabled) => _consoleOutput = enabled;

  void setDiagnosticsEnabled(bool enabled) {
    if (!debugToolsAvailable || _diagnosticsEnabled == enabled) return;
    _diagnosticsEnabled = enabled;
    _minLevel = enabled ? LogLevel.debug : LogLevel.warning;
    changes.value++;
  }

  // ===================================================================
  // CORE WRITE
  // ===================================================================

  void _write(
    LogLevel level,
    LogCategory category,
    String message, {
    LogZone zone = LogZone.general,
    Object? error,
    StackTrace? stack,
    String? sourceFile,
    int? sourceLine,
    bool persist = true,
  }) {
    if (level.index < _minLevel.index) return;

    final resolvedZone = zone == LogZone.general
        ? switch (category) {
            LogCategory.storage => LogZone.storage,
            LogCategory.auth => LogZone.security,
            LogCategory.notification => LogZone.notifications,
            LogCategory.sync => LogZone.sync,
            LogCategory.backup => LogZone.backup,
            LogCategory.network => LogZone.sync,
            _ => LogZone.general,
          }
        : zone;
    // Captured before the entry is appended, so the persisted record of a
    // failure carries the trail that led to it instead of including itself.
    final breadcrumbs = level == LogLevel.error
        ? _breadcrumbs()
        : const <Map<String, dynamic>>[];
    final entry = LogEntry(
      timestamp: DateTime.now(),
      level: level,
      category: category,
      zone: resolvedZone,
      message: message,
      error: error?.toString(),
      stackTrace: stack?.toString(),
      sourceFile: sourceFile,
      sourceLine: sourceLine,
    );

    _buffer.add(entry);
    if (_buffer.length > _maxBufferSize) _buffer.removeAt(0);

    if (level == LogLevel.error) {
      _errorBuffer.add(entry);
      if (_errorBuffer.length > _maxErrorBuffer) _errorBuffer.removeAt(0);
    }
    changes.value++;

    if (level == LogLevel.error && persist) {
      // Only errors reach the bounded in-memory report. Nothing is written to
      // disk automatically; the readable debug sink is opt-in.
      ErrorLogStore.instance.enqueue(
        ErrorLogRecord(
          timestamp: entry.timestamp,
          level: entry.level.name,
          category: entry.category.name,
          zone: entry.zone.name,
          message: entry.message,
          errorType: error?.runtimeType.toString(),
          errorMessage: error?.toString(),
          stackTrace: stack?.toString(),
        ),
        breadcrumbs: breadcrumbs,
      );
    }

    if (_consoleOutput && kDebugMode) {
      // The formatted line already carries the message, the error and the
      // stack trace: emitting it once keeps the console free of duplicates.
      // ignore: avoid_print
      print(entry.toConsoleString());
    }

    // The readable file log gets the same formatted line, so opening the file
    // shows what the console would have shown, on any machine. Failures also
    // carry the breadcrumbs, which is what makes the file useful when the user
    // reports something that happened a moment earlier.
    FileLogSink.instance.append(_fileText(entry, breadcrumbs));
  }

  /// The console line plus, for a failure, the trail that led to it.
  static String _fileText(
    LogEntry entry,
    List<Map<String, dynamic>> breadcrumbs,
  ) {
    final base = entry.toConsoleString();
    if (entry.level != LogLevel.error || breadcrumbs.isEmpty) return base;
    final trail = breadcrumbs
        .map(
          (crumb) =>
              '    ${crumb['ts']} [${crumb['level']}] '
              '[${crumb['zone']}] ${crumb['message']}',
        )
        .join('\n');
    return '$base\n  └─ Breadcrumbs:\n$trail';
  }

  /// The most recent in-memory entries, formatted as compact breadcrumbs.
  List<Map<String, dynamic>> _breadcrumbs() {
    final maxBreadcrumbs = ErrorLogStore.maxBreadcrumbs;
    final recent = _buffer.length > maxBreadcrumbs
        ? _buffer.sublist(_buffer.length - maxBreadcrumbs)
        : List<LogEntry>.from(_buffer);
    return recent
        .map(
          (entry) => <String, dynamic>{
            'ts': entry.timestamp.toIso8601String(),
            'level': entry.level.name,
            'category': entry.category.name,
            'zone': entry.zone.name,
            'message': sanitizeLocalPaths(entry.message),
          },
        )
        .toList();
  }

  /// The same breadcrumbs, for callers that persist their own error record
  /// (the global exception manager) and still want the trail of the failure.
  List<Map<String, dynamic>> recentBreadcrumbs() => _breadcrumbs();

  // ===================================================================
  // PUBLIC API
  // ===================================================================

  void debug(
    String message, {
    LogCategory category = LogCategory.system,
    LogZone zone = LogZone.general,
    Object? error,
    StackTrace? stack,
    String? file,
    int? line,
  }) => _write(
    LogLevel.debug,
    category,
    message,
    zone: zone,
    error: error,
    stack: stack,
    sourceFile: file,
    sourceLine: line,
  );

  void info(
    String message, {
    LogCategory category = LogCategory.system,
    LogZone zone = LogZone.general,
    Object? error,
    StackTrace? stack,
    String? file,
    int? line,
  }) => _write(
    LogLevel.info,
    category,
    message,
    zone: zone,
    error: error,
    stack: stack,
    sourceFile: file,
    sourceLine: line,
  );

  void warning(
    String message, {
    LogCategory category = LogCategory.system,
    LogZone zone = LogZone.general,
    Object? error,
    StackTrace? stack,
    String? file,
    int? line,
  }) => _write(
    LogLevel.warning,
    category,
    message,
    zone: zone,
    error: error,
    stack: stack,
    sourceFile: file,
    sourceLine: line,
  );

  /// Logs a critical failure.
  ///
  /// The entry is kept in the in-memory diagnostics buffer and, unless
  /// [persist] is false, written to the on-device error report together with
  /// the error, its stack trace and the surrounding breadcrumbs. Callers that
  /// persist their own richer record (the global exception manager) pass
  /// `persist: false` so a single failure never lands on disk twice.
  void error(
    String message, {
    LogCategory category = LogCategory.system,
    LogZone zone = LogZone.general,
    Object? error,
    StackTrace? stack,
    String? file,
    int? line,
    bool persist = true,
  }) => _write(
    LogLevel.error,
    category,
    message,
    zone: zone,
    error: error,
    stack: stack,
    sourceFile: file,
    sourceLine: line,
    persist: persist,
  );

  // ===================================================================
  // CONVENIENCE: Provider / Operation wrappers
  // ===================================================================

  void logProviderCall(
    String provider,
    String method, {
    Object? error,
    StackTrace? stack,
    LogZone zone = LogZone.general,
  }) {
    if (error != null) {
      _write(
        LogLevel.error,
        LogCategory.provider,
        '$provider.$method() failed',
        zone: zone,
        error: error,
        stack: stack,
      );
    } else {
      _write(
        LogLevel.debug,
        LogCategory.provider,
        '$provider.$method()',
        zone: zone,
      );
    }
  }

  void logStorage(
    String operation,
    String entity, {
    Object? error,
    StackTrace? stack,
    LogZone zone = LogZone.storage,
  }) {
    if (error != null) {
      _write(
        LogLevel.error,
        LogCategory.storage,
        '$operation $entity failed',
        zone: zone,
        error: error,
        stack: stack,
      );
    } else {
      _write(
        LogLevel.info,
        LogCategory.storage,
        '$operation $entity',
        zone: zone,
      );
    }
  }

  void logCrud(
    String type,
    String action,
    String id, {
    Object? error,
    StackTrace? stack,
    LogZone zone = LogZone.general,
  }) {
    if (error != null) {
      _write(
        LogLevel.error,
        LogCategory.provider,
        '$type.$action($id) failed',
        zone: zone,
        error: error,
        stack: stack,
      );
    } else {
      _write(
        LogLevel.debug,
        LogCategory.provider,
        '$type.$action($id)',
        zone: zone,
      );
    }
  }

  // ===================================================================
  // QUERY
  // ===================================================================

  List<LogEntry> get buffer => List.unmodifiable(_buffer);
  List<LogEntry> get errorBuffer => List.unmodifiable(_errorBuffer);

  List<LogEntry> query({
    LogLevel? minLevel,
    LogCategory? category,
    LogZone? zone,
    String? search,
    int limit = 100,
  }) {
    var results = _buffer.reversed.toList();
    if (minLevel != null) {
      results = results
          .where((entry) => entry.level.index >= minLevel.index)
          .toList();
    }
    if (category != null) {
      results = results.where((entry) => entry.category == category).toList();
    }
    if (zone != null) {
      results = results.where((entry) => entry.zone == zone).toList();
    }
    if (search != null) {
      final q = search.toLowerCase();
      results = results
          .where(
            (entry) =>
                entry.message.toLowerCase().contains(q) ||
                entry.zone.name.toLowerCase().contains(q),
          )
          .toList();
    }
    return results.take(limit).toList();
  }

  /// Clears the in-memory diagnostics and the bounded error report.
  Future<void> clearLogs({LogZone? zone}) async {
    if (zone == null) {
      _buffer.clear();
      _errorBuffer.clear();
      // Deleting diagnostics means deleting them everywhere: the persisted
      // error report and the readable session log are part of the same
      // system the user just cleared.
      await ErrorLogStore.instance.clear();
      await FileLogSink.instance.clear();
    } else {
      _buffer.removeWhere((entry) => entry.zone == zone);
      _errorBuffer.removeWhere((entry) => entry.zone == zone);
      await ErrorLogStore.instance.deleteWhere(
        (record) => record['zone'] == zone.name,
      );
    }
    changes.value++;
  }

  /// Drops every in-memory entry accepted by [test].
  ///
  /// Used to remove the synthetic developer-probe failures and the debug-only
  /// layout assertions once their test is over, so nothing about them stays in
  /// the system.
  void removeEntries(bool Function(LogEntry entry) test) {
    final before = _buffer.length + _errorBuffer.length;
    _buffer.removeWhere(test);
    _errorBuffer.removeWhere(test);
    if (_buffer.length + _errorBuffer.length != before) changes.value++;
  }

  /// Approximate size of the in-memory error report.
  Future<int> logFileSize() => ErrorLogStore.instance.totalSize();

  /// Absolute path of the readable session log, when diagnostics enabled it.
  Future<String?> fileLogPath() => FileLogSink.instance.path();

  /// Critical errors kept in memory, newest first.
  Future<List<Map<String, dynamic>>> persistedErrors({int limit = 50}) =>
      ErrorLogStore.instance.readRecent(limit: limit);

  /// Every critical error kept in memory, newest first.
  Future<List<Map<String, dynamic>>> persistedErrorsAll() =>
      ErrorLogStore.instance.readAll();

  /// Removes one record from the in-memory report.
  Future<int> deletePersistedError(String id) =>
      ErrorLogStore.instance.deleteRecord(id);

  /// Deletes the in-memory error report and the readable debug session log.
  Future<void> clearPersistedErrors() async {
    await ErrorLogStore.instance.clear();
    await FileLogSink.instance.clear();
  }

  /// Waits until every queued record and debug log line is flushed.
  Future<void> flushPersistedErrors() async {
    await ErrorLogStore.instance.flush();
    await FileLogSink.instance.flush();
  }
}

// =====================================================================
// GLOBAL CONVENIENCE FUNCTIONS
// (Compatible with old positional calling convention)
// =====================================================================

void logDebug(String message, [Object? error, StackTrace? stack]) {
  AppLogger()._write(
    LogLevel.debug,
    LogCategory.system,
    message,
    error: error,
    stack: stack,
  );
}

void logInfo(String message) => AppLogger().info(message);

void logWarning(String message, [Object? error, StackTrace? stack]) {
  AppLogger()._write(
    LogLevel.warning,
    LogCategory.system,
    message,
    error: error,
    stack: stack,
  );
}

void logError(String message, [Object? error, StackTrace? stack]) {
  AppLogger()._write(
    LogLevel.error,
    LogCategory.system,
    message,
    error: error,
    stack: stack,
  );
}
