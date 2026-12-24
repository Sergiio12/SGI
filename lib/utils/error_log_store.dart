// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show kDebugMode, kProfileMode, kReleaseMode;
import 'package:package_info_plus/package_info_plus.dart';

/// Removes local absolute paths and credentials from diagnostic text.
///
/// Error logs must say where a failure happened inside the app without
/// recording where the user keeps their files or leaking API keys that a
/// network exception copied from a request URL.
String sanitizeLocalPaths(String text) {
  // Redact the whole home path, not only the first word: Windows usernames can
  // contain spaces, and leaving the tail exposes the rest of the path.
  final localPath = RegExp(
    r'(?:/home/[^\r\n]+|/Users/[^\r\n]+|[A-Za-z]:\\Users\\[^\r\n]+)',
  );
  // Credentials, coordinates and free-text queries (places, catalogues,
  // search boxes) must not survive in copied diagnostics or support emails.
  final sensitiveQuery = RegExp(
    r'([?&](?:api_key|key|cx|token|access_token|auth|q|query|search|gsrsearch|searchtext|text|address|latlng)=)[^&\s)]+',
    caseSensitive: false,
  );
  final bearerToken = RegExp(
    r'(Bearer\s+)[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );
  return text
      .replaceAll(localPath, '<local-path>')
      .replaceAllMapped(
        sensitiveQuery,
        (match) => '${match.group(1)}<redacted>',
      )
      .replaceAllMapped(bearerToken, (match) => '${match.group(1)}<redacted>');
}

/// One critical error, fully described, ready to be inspected in memory.
class ErrorLogRecord {
  const ErrorLogRecord({
    required this.timestamp,
    required this.level,
    required this.category,
    required this.zone,
    required this.message,
    this.id,
    this.errorType,
    this.errorMessage,
    this.stackTrace,
    this.reference,
    this.source,
  });

  final String? id;
  final DateTime timestamp;
  final String level;
  final String category;
  final String zone;
  final String message;
  final String? errorType;
  final String? errorMessage;
  final String? stackTrace;

  /// Generated reference of a global (unexpected) error, e.g. `E-0001`.
  final String? reference;

  /// Where the error reached the global safety net, e.g. `flutterFramework`.
  final String? source;
}

/// Keeps critical errors in a bounded in-memory report.
///
/// Nothing is written automatically to disk. A local-first app should not
/// leave a plaintext trail of user-visible messages, titles or query strings
/// that outlives the session. The report is available to the diagnostics
/// screen while the app runs and can be copied explicitly by the user.
///
/// Debug builds (or builds with `SGI_INTERNAL_DIAGNOSTICS=true`) additionally
/// use [FileLogSink] for a readable session log. That sink is opt-in, bounded
/// and never active in a normal release build.
class ErrorLogStore {
  ErrorLogStore._();

  static final ErrorLogStore instance = ErrorLogStore._();

  /// Keeps the report bounded without hiding the most recent failures.
  static const int maxRecords = 500;
  static const int maxMessageChars = 2000;
  static const int maxStackChars = 8000;
  static const int maxBreadcrumbs = 20;
  static const String redactedValue = '<redacted>';

  final List<Map<String, dynamic>> _records = [];
  Future<void> _queue = Future<void>.value();
  Map<String, String>? _appContext;

  /// Resolves the app context early so the first failure does not pay for it.
  Future<void> initialize() async {
    await _appInfo();
  }

  /// Queues [record] in memory. Never throws, never blocks the caller.
  void enqueue(
    ErrorLogRecord record, {
    List<Map<String, dynamic>> breadcrumbs = const [],
  }) {
    _queue = _queue.then((_) async {
      try {
        final built = await _buildRecord(record, breadcrumbs);
        _records.add(built);
        if (_records.length > maxRecords) {
          _records.removeAt(0);
        }
      } catch (_) {
        // Reporting an error must never become a second application error.
      }
    });
  }

  /// Awaits every queued record. Intended for tests and clean shutdowns.
  Future<void> flush() => _queue;

  /// Approximate size of the in-memory report, for the diagnostics screen.
  Future<int> totalSize() async {
    await _queue;
    return _records.fold<int>(
      0,
      (total, record) => total + jsonEncode(record).length,
    );
  }

  /// Kept for the diagnostics screen. In-memory reports have no files.
  Future<List<String>> listFiles() async => const [];

  /// Newest first, limited to [limit] records.
  Future<List<Map<String, dynamic>>> readRecent({int limit = 50}) async {
    final records = await readAll();
    return records.take(limit).toList();
  }

  /// Every record, newest first.
  Future<List<Map<String, dynamic>>> readAll() async {
    await _queue;
    final records = _records
        .map((record) => Map<String, dynamic>.from(record))
        .toList();
    records.sort(
      (a, b) =>
          (b['epochMs'] as int? ?? 0).compareTo(a['epochMs'] as int? ?? 0),
    );
    return records;
  }

  /// Removes every record accepted by [predicate]. Returns how many were
  /// removed. Never throws.
  Future<int> deleteWhere(
    bool Function(Map<String, dynamic> record) predicate,
  ) async {
    await _queue;
    final before = _records.length;
    _records.removeWhere(predicate);
    return before - _records.length;
  }

  /// Removes the single record with [id]. Returns 1 when removed.
  Future<int> deleteRecord(String id) =>
      deleteWhere((record) => record['id'] == id);

  /// Removes every record from memory.
  Future<void> clear() async {
    await _queue;
    _records.clear();
  }

  Future<Map<String, dynamic>> _buildRecord(
    ErrorLogRecord record,
    List<Map<String, dynamic>> breadcrumbs,
  ) async {
    final rawStack = record.stackTrace;
    final stack = rawStack == null || rawStack.isEmpty
        ? null
        : _truncate(sanitizeLocalPaths(rawStack), maxStackChars);
    final message = _truncate(
      sanitizeLocalPaths(record.message),
      maxMessageChars,
    );
    final errorMessage = record.errorMessage == null
        ? null
        : _truncate(sanitizeLocalPaths(record.errorMessage!), maxMessageChars);
    final origin = _originOf(rawStack);

    return <String, dynamic>{
      'id': record.id ?? _newId(record.timestamp),
      'ts': record.timestamp.toIso8601String(),
      'epochMs': record.timestamp.millisecondsSinceEpoch,
      'level': record.level,
      'category': record.category,
      'zone': record.zone,
      'message': message,
      if (record.errorType != null) 'errorType': record.errorType,
      if (errorMessage != null && errorMessage.isNotEmpty)
        'errorMessage': errorMessage,
      'stack': ?stack,
      'origin': ?origin,
      if (record.reference != null) 'reference': record.reference,
      if (record.source != null) 'source': record.source,
      'context': <String, dynamic>{
        'app': await _appInfo(),
        'device': <String, dynamic>{
          'os': Platform.operatingSystem,
          'osVersion': Platform.operatingSystemVersion,
          'localeName': Platform.localeName,
        },
        'memory': <String, dynamic>{
          'rssBytes': _safeRss(),
          'maxRssBytes': _safeMaxRss(),
        },
        'breadcrumbs': breadcrumbs,
      },
    };
  }

  // ===================================================================
  // CONTEXT
  // ===================================================================

  Future<Map<String, String>> _appInfo() async {
    final cached = _appContext;
    if (cached != null) return cached;
    final context = <String, String>{'buildMode': _buildMode()};
    try {
      final info = await PackageInfo.fromPlatform();
      context['appVersion'] = info.version;
      context['buildNumber'] = info.buildNumber;
      context['packageName'] = info.packageName;
    } catch (_) {
      // No platform channels (tests, early startup): keep the build mode.
      context['appVersion'] = redactedValue;
      context['buildNumber'] = redactedValue;
    }
    _appContext = context;
    return context;
  }

  static String _buildMode() {
    if (kReleaseMode) return 'release';
    if (kProfileMode) return 'profile';
    if (kDebugMode) return 'debug';
    return 'unknown';
  }

  static int? _safeRss() {
    try {
      return ProcessInfo.currentRss;
    } catch (_) {
      return null;
    }
  }

  static int? _safeMaxRss() {
    try {
      return ProcessInfo.maxRss;
    } catch (_) {
      return null;
    }
  }

  /// The first app frame of the stack trace: the place the error came from.
  static Map<String, dynamic>? _originOf(String? stack) {
    if (stack == null || stack.isEmpty) return null;
    final frames = stack
        .split('\n')
        .map((frame) => frame.trim())
        .where((frame) => frame.isNotEmpty)
        .toList();
    if (frames.isEmpty) return null;
    final appFrame = frames.firstWhere(
      (frame) =>
          frame.contains('package:second_brain/') || frame.contains('lib/'),
      orElse: () => frames.first,
    );
    final location = RegExp(r'\(([^()]+):(\d+):\d+\)').firstMatch(appFrame);
    final member = RegExp(r'^#\d+\s+(.+?)\s+\(').firstMatch(appFrame);
    if (location == null && member == null) return null;
    return <String, dynamic>{
      if (member != null) 'member': member.group(1),
      if (location != null) 'file': location.group(1),
      if (location != null) 'line': int.tryParse(location.group(2) ?? ''),
    };
  }

  // ===================================================================
  // HELPERS
  // ===================================================================

  static String _truncate(String value, int maxChars) {
    if (value.length <= maxChars) return value;
    return '${value.substring(0, maxChars)}… [truncated]';
  }

  static int _idSequence = 0;

  static String _newId(DateTime timestamp) {
    final utc = timestamp.toUtc();
    // Two errors can share a millisecond; the counter keeps their ids distinct
    // so deleting one record does not delete both.
    final sequence = _idSequence = (_idSequence + 1) % 1000;
    return '${_pad(utc.year, 4)}${_pad(utc.month, 2)}${_pad(utc.day, 2)}'
        '${_pad(utc.hour, 2)}${_pad(utc.minute, 2)}${_pad(utc.second, 2)}'
        '${_pad(utc.millisecond, 3)}${_pad(sequence, 3)}';
  }

  static String _pad(int value, int width) =>
      value.toString().padLeft(width, '0');
}
