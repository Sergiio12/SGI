// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'error_log_store.dart' show sanitizeLocalPaths;

/// Human readable diagnostic trail, kept in a bounded local file.
///
/// [ErrorLogStore] holds the structured, error-only report consumed by the
/// in-app screen. This sink holds the readable session log instead: every
/// accepted log line (with its error and stack trace) appended to one file a
/// developer can open on the machine to follow what the app did right before
/// a failure.
///
/// The file only exists while diagnostics are available (debug builds, or a
/// build made with `--dart-define=SGI_INTERNAL_DIAGNOSTICS=true`), never
/// leaves the device, is bounded by rotation, and swallows every internal
/// failure: writing a log must never become a second error.
class FileLogSink {
  FileLogSink._();

  static final FileLogSink instance = FileLogSink._();

  static const String directoryName = 'sgi_logs';
  static const String fileName = 'app.log';

  /// Rotates the active file once it passes this size. Mutable so a test can
  /// exercise rotation without writing megabytes.
  @visibleForTesting
  static int maxFileSizeBytes = 2 * 1024 * 1024;

  static const int maxRotatedFiles = 3;
  static const int maxLineChars = 12000;
  static const int maxResolveAttempts = 5;

  Directory? _directory;
  int _resolveAttempts = 0;
  bool _enabled = false;
  Future<void> _queue = Future<void>.value();

  /// Whether the sink is accepting lines for this session.
  bool get enabled => _enabled;

  /// Absolute path of the active file, or null while diagnostics are off or
  /// the location is unavailable.
  Future<String?> path() async {
    if (!_enabled) return null;
    final directory = await _resolveDirectory();
    return directory == null ? null : '${directory.path}/$fileName';
  }

  // ===================================================================
  // LIFECYCLE
  // ===================================================================

  /// Enables the sink and resolves its directory as early as possible, so the
  /// first line of a session does not pay for it. Never throws.
  Future<void> initialize({bool enabled = true}) async {
    _enabled = enabled;
    if (!enabled) return;
    _resolveAttempts = 0;
    try {
      final directory = await _resolveDirectory();
      if (directory != null) {
        // Separates sessions, so a fresh run is easy to find in the file.
        _enqueue('=== SGI log session started '
            '${DateTime.now().toIso8601String()} ===');
      }
    } catch (_) {
      // Logging must never block startup.
    }
  }

  /// Points the sink at a directory owned by a test.
  @visibleForTesting
  void overrideDirectoryForTesting(Directory directory) {
    _directory = directory;
    _resolveAttempts = 0;
  }

  /// Drops a test directory override and forgets the resolved location.
  @visibleForTesting
  void resetDirectoryOverride() {
    _directory = null;
    _resolveAttempts = 0;
  }

  Future<Directory?> _resolveDirectory() async {
    if (_directory != null) return _directory;
    if (_resolveAttempts >= maxResolveAttempts) return null;
    _resolveAttempts++;
    try {
      final base = await getApplicationDocumentsDirectory();
      final directory = Directory('${base.path}/$directoryName');
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      _directory = directory;
    } catch (_) {
      // path_provider is unavailable before the binding is ready (and in
      // plain unit tests). Retries are bounded, then the sink stays silent.
    }
    return _directory;
  }

  // ===================================================================
  // WRITE
  // ===================================================================

  /// Queues one formatted line for the file. Never throws, never blocks.
  void append(String text) {
    if (!_enabled || text.isEmpty) return;
    final line = sanitizeLocalPaths(text);
    _enqueue(line.length > maxLineChars
        ? '${line.substring(0, maxLineChars)}… [truncated]'
        : line);
  }

  /// Awaits every queued write. Intended for tests and clean shutdowns.
  Future<void> flush() => _queue;

  void _enqueue(String line) {
    _queue = _queue.then((_) async {
      try {
        await _append(line);
      } catch (_) {
        // A broken log file must not surface as another application error.
      }
    });
  }

  Future<void> _append(String line) async {
    final directory = await _resolveDirectory();
    if (directory == null) return;

    final text = '$line\n';
    final file = File('${directory.path}/$fileName');
    final currentSize = await file.exists() ? await file.length() : 0;
    if (currentSize > 0 && currentSize + text.length > maxFileSizeBytes) {
      await _rotate(file, directory);
    }
    await file.writeAsString(text, mode: FileMode.append, flush: true);
  }

  Future<void> _rotate(File file, Directory directory) async {
    var target = '${directory.path}/app_${_stamp(DateTime.now())}.log';
    var suffix = 1;
    while (await File(target).exists()) {
      target = '${directory.path}/'
          'app_${_stamp(DateTime.now())}_${suffix++}.log';
    }
    try {
      await file.rename(target);
    } catch (_) {
      // A failed rotation must not stop the current line from landing.
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Best-effort: the rename already failed, so this is a last
        // attempt to free the name. Nothing else depends on it.
      }
    }
    await _trimRotatedFiles(directory);
  }

  Future<void> _trimRotatedFiles(Directory directory) async {
    try {
      final rotated = <File>[];
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.startsWith('app_') && name.endsWith('.log')) {
          rotated.add(entity);
        }
      }
      // The stamp is lexicographically ordered, so the oldest sorts first.
      rotated.sort((a, b) => a.uri.pathSegments.last
          .compareTo(b.uri.pathSegments.last));
      while (rotated.length > maxRotatedFiles) {
        await rotated.removeAt(0).delete();
      }
    } catch (_) {
      // Best-effort: trimming is housekeeping. A file that cannot be
      // deleted now is retried on the next rotation.
    }
  }

  // ===================================================================
  // READ / MAINTENANCE
  // ===================================================================

  /// Total size in bytes of the active and rotated logs.
  Future<int> totalSize() async {
    var total = 0;
    for (final file in await _files()) {
      try {
        total += await file.length();
      } catch (_) {
        // Best-effort: a file that cannot be measured counts as zero
        // bytes. The figure shown in Settings is indicative, not a quota.
      }
    }
    return total;
  }

  /// Names of the active and rotated logs, oldest first.
  Future<List<String>> listFiles() async {
    final names = <String>[];
    for (final file in await _files()) {
      names.add(file.uri.pathSegments.last);
    }
    names.sort();
    return names;
  }

  /// The active log content, or an empty string when it is unavailable.
  Future<String> readContent() async {
    try {
      final directory = await _resolveDirectory();
      if (directory == null) return '';
      final file = File('${directory.path}/$fileName');
      if (!await file.exists()) return '';
      return await file.readAsString();
    } catch (_) {
      return '';
    }
  }

  /// Removes the active log and every rotated one. Never throws.
  Future<void> clear() async {
    for (final file in await _files()) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Best-effort: `clear()` is documented as never throwing, so a
        // file that resists deletion is left for the next attempt.
      }
    }
  }

  Future<List<File>> _files() async {
    final directory = await _resolveDirectory();
    if (directory == null) return const [];
    final files = <File>[];
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name == fileName ||
            (name.startsWith('app_') && name.endsWith('.log'))) {
          files.add(entity);
        }
      }
    } catch (_) {
      return const [];
    }
    files.sort((a, b) =>
        a.uri.pathSegments.last.compareTo(b.uri.pathSegments.last));
    return files;
  }

  // ===================================================================
  // HELPERS
  // ===================================================================

  static String _stamp(DateTime timestamp) {
    String pad(int value, int width) =>
        value.toString().padLeft(width, '0');
    return '${pad(timestamp.year, 4)}${pad(timestamp.month, 2)}'
        '${pad(timestamp.day, 2)}_${pad(timestamp.hour, 2)}'
        '${pad(timestamp.minute, 2)}${pad(timestamp.second, 2)}';
  }
}
