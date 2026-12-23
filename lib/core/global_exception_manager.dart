// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../utils/error_log_store.dart';
import '../utils/file_log_sink.dart';
import '../utils/logging.dart';
import 'safe_error_fallback.dart';

/// Where an unexpected error reached the global safety net.
enum GlobalErrorSource {
  flutterFramework,
  widgetBuild,
  platformDispatcher,
  zone,
  startup,
  handledOperation,
}

/// A deliberately low-detail diagnostic for the UI and in-memory history.
/// The dialog and the report list show a type name only, because exception
/// messages may contain user data, paths, or secrets.
///
/// The full detail (message and sanitized stack trace) is kept by
/// [ErrorLogStore] in a bounded in-memory report that never leaves the phone
/// and only ever contains critical errors.
@immutable
class GlobalErrorReport {
  const GlobalErrorReport({
    required this.id,
    required this.timestamp,
    required this.source,
    required this.errorType,
    required this.stackTrace,
    required this.fingerprint,
    this.isTransient = false,
  });

  final String id;
  final DateTime timestamp;
  final GlobalErrorSource source;
  final String errorType;

  /// Included only in debug builds and stripped of local absolute paths.
  final String stackTrace;

  /// Opaque identity of the failure (type plus the first stack frames). Two
  /// reports of the same failure share it even when the dedupe window has
  /// already forgotten the earlier record, and it is what the modal
  /// suppression is keyed on.
  final String fingerprint;

  /// Debug-only layout-assertion failures.
  ///
  /// They are visible while their test runs and are then dropped from every
  /// store: the error history, the in-memory diagnostics and the critical
  /// error report all stay free of them.
  final bool isTransient;
}

/// Installs the process-wide Flutter, platform and zone error hooks once.
///
/// The in-memory reports keep only a short type name, a source, a timestamp
/// and a generated reference, plus a sanitized stack trace in debug builds.
/// The full detail of every critical error is kept by [ErrorLogStore] in a
/// bounded in-memory report. Nothing is ever sent off-device.
class GlobalExceptionManager extends ChangeNotifier {
  GlobalExceptionManager({bool? includeDebugStackTrace})
    : _includeDebugStackTrace = kDebugMode && (includeDebugStackTrace ?? true);

  static final GlobalExceptionManager instance = GlobalExceptionManager();

  static const int _maxReports = 100;
  static const Duration _dedupeWindow = Duration(seconds: 2);

  /// How long a layout assertion stays in the history.
  static const Duration _transientLifetime = Duration(seconds: 15);

  /// Distinct failures whose modal the user already closed. Their repeats are
  /// still recorded and logged, but they never open the modal again during
  /// this session: a broken subtree that keeps rebuilding must not bring the
  /// dialog back every time the short dedupe window forgets it.
  static const int _maxDismissedFingerprints = 50;

  /// Failures waiting for their modal turn while one is on screen. The cap
  /// keeps a burst of failures from turning into a modal gauntlet; the
  /// dropped ones stay in the report history and the email attachment.
  static const int _maxQueuedDialogs = 5;

  final bool _includeDebugStackTrace;
  final List<GlobalErrorReport> _reports = [];
  final Map<String, GlobalErrorReport> _recentFingerprints = {};
  final Map<String, DateTime> _dismissedFingerprints = {};

  int _nextId = 0;
  bool _installed = false;
  bool _disposed = false;
  bool _notificationScheduled = false;
  Timer? _transientTimer;

  /// The failure whose modal is on screen.
  GlobalErrorReport? _activeDialog;

  /// Distinct failures waiting for the active modal to close, oldest first.
  final List<GlobalErrorReport> _dialogQueue = [];

  bool get isInstalled => _installed;
  GlobalErrorReport? get currentDialog =>
      _activeDialog ?? (_dialogQueue.isEmpty ? null : _dialogQueue.first);

  /// Kept as a source-compatible alias for older diagnostics tests.
  GlobalErrorReport? get currentBanner => currentDialog;
  List<GlobalErrorReport> get reports => List.unmodifiable(_reports);

  /// Hands the next report to the error modal, promoting the queued one.
  ///
  /// The modal is the only surface that asks for reports, so at most one is
  /// ever displayed: while one is open this returns null and the queued
  /// failures wait for [closeDialog].
  GlobalErrorReport? takeDialog() {
    if (_activeDialog != null || _dialogQueue.isEmpty) return null;
    final next = _dialogQueue.removeAt(0);
    _activeDialog = next;
    return next;
  }

  /// Marks the modal of [report] as seen: repeats of the same failure are
  /// recorded and logged but never reopen the modal during this session.
  void closeDialog(GlobalErrorReport report) {
    _rememberDismissed(report);
    if (identical(_activeDialog, report)) _activeDialog = null;
    _dialogQueue.remove(report);
    _scheduleNotification();
  }

  /// Installs handlers exactly once. Call after WidgetsFlutterBinding is ready
  /// and before the first runApp.
  void install() {
    if (_installed) return;
    _installed = true;

    final previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      try {
        record(
          details.exception,
          details.stack ?? StackTrace.current,
          source: GlobalErrorSource.flutterFramework,
        );
      } catch (_) {
        // Reporting must never turn into a second failure on this path.
      }

      // Keep the normal IDE/debug-console diagnostics for developers. This is
      // intentionally not used to populate the UI or the in-app report list.
      if (kDebugMode) {
        try {
          previousFlutterHandler?.call(details);
        } catch (_) {
          // A diagnostic callback must not become a second app failure.
        }
      }
    };

    final previousPlatformHandler = ui.PlatformDispatcher.instance.onError;
    ui.PlatformDispatcher.instance.onError = (error, stack) {
      // Preserve an existing platform error hook where one was installed by a
      // host integration, but do not let it prevent our local safe fallback.
      try {
        previousPlatformHandler?.call(error, stack);
      } catch (_) {
        // Keep the global handler fail-safe even if a chained hook throws.
      }
      try {
        record(error, stack, source: GlobalErrorSource.platformDispatcher);
      } catch (_) {
        // Keep the global handler fail-safe even if recording throws.
      }
      return true;
    };

    ErrorWidget.builder = (details) {
      GlobalErrorReport? report;
      try {
        report = record(
          details.exception,
          details.stack ?? StackTrace.current,
          source: GlobalErrorSource.widgetBuild,
          showBanner: true,
        );
      } catch (_) {
        // Fall through to the minimal placeholder below.
      }
      try {
        return SafeErrorFallback(reportId: report?.id);
      } catch (_) {
        // The placeholder must build even in a broken subtree: the user only
        // ever gets the small error modal, never the framework red box.
        return const SizedBox.shrink();
      }
    };
  }

  /// Records an error without retaining its message or exception object.
  /// `showBanner` is false for failures already handled by a dedicated screen.
  GlobalErrorReport record(
    Object error,
    StackTrace? stack, {
    required GlobalErrorSource source,
    bool showBanner = true,
  }) {
    final now = DateTime.now();
    final type = _safeTypeName(error);
    final stackText = stack?.toString() ?? '';
    final transient = _isTransient(error);
    final fingerprint = _fingerprint(type, stackText);
    final prior = _recentFingerprints[fingerprint];

    if (prior != null &&
        (now.difference(prior.timestamp) <= _dedupeWindow ||
            (prior.isTransient && _reports.contains(prior)))) {
      // A layout overflow is a visual diagnostic, not a failed operation: the
      // framework already paints the affected box, and a broken subtree keeps
      // re-reporting it on every rebuild. Opening a modal for each repeat turns
      // one clipped row into an unusable app, so it is recorded and logged but
      // never raised to the user.
      if (showBanner && !_isLayoutOverflow(error)) {
        _queueDialog(prior);
        _scheduleNotification();
      }
      return prior;
    }

    final report = GlobalErrorReport(
      id: 'E-${(++_nextId).toString().padLeft(4, '0')}',
      timestamp: now,
      source: source,
      errorType: type,
      stackTrace: _includeDebugStackTrace ? _sanitizeStack(stackText) : '',
      fingerprint: fingerprint,
      isTransient: transient,
    );

    _recentFingerprints[fingerprint] = report;
    _reports.add(report);
    if (_reports.length > _maxReports) _reports.removeAt(0);
    _recentFingerprints.removeWhere(
      (_, value) =>
          now.difference(value.timestamp) > const Duration(seconds: 8),
    );

    if (showBanner && !_isLayoutOverflow(error)) _queueDialog(report);

    final zone = switch (source) {
      GlobalErrorSource.startup => LogZone.storage,
      GlobalErrorSource.flutterFramework ||
      GlobalErrorSource.widgetBuild => LogZone.general,
      GlobalErrorSource.platformDispatcher ||
      GlobalErrorSource.zone ||
      GlobalErrorSource.handledOperation => LogZone.general,
    };
    final summary = 'Unexpected error ${report.id} (${source.name}, $type)';

    // The logger receives only the generated reference, source and safe type.
    // No exception text or user data is passed to it, so the diagnostics
    // screen can never render it. The local report below carries the detail
    // needed to reproduce the failure, on this device only.
    AppLogger().error(
      summary,
      category: LogCategory.unhandled,
      zone: zone,
      persist: false,
    );
    if (transient) {
      // Layout assertions are shown while their test runs and are then
      // removed from every store: they are diagnostics of a clipped widget,
      // never a record of a real application failure.
      _scheduleTransientPurge();
    } else {
      final breadcrumbs = AppLogger().recentBreadcrumbs();
      ErrorLogStore.instance.enqueue(
        ErrorLogRecord(
          timestamp: now,
          level: LogLevel.error.name,
          category: LogCategory.unhandled.name,
          zone: zone.name,
          message: summary,
          errorType: type,
          errorMessage: sanitizeLocalPaths(error.toString()),
          stackTrace: stackText,
          reference: report.id,
          source: source.name,
        ),
        breadcrumbs: breadcrumbs,
      );
      // The in-memory logger only receives the safe summary above, but the
      // readable file log is written for the developer who must reproduce the
      // failure: it gets the sanitized detail directly, never the UI buffer.
      FileLogSink.instance.append(
        '${now.toIso8601String()} [ERROR] [${LogCategory.unhandled.name}] '
        '$summary\n'
        '  └─ Error: ${sanitizeLocalPaths(error.toString())}\n'
        '  └─ Stack:\n'
        '${stackText.isEmpty ? '  (no stack trace)' : sanitizeLocalPaths(stackText)}\n'
        '  └─ Breadcrumbs:\n'
        '${breadcrumbs.map((crumb) => '      ${crumb['ts']} [${crumb['level']}] '
            '[${crumb['zone']}] ${crumb['message']}').join('\n')}',
      );
    }

    _scheduleNotification();
    return report;
  }

  /// Zone callback suitable for `runZonedGuarded`.
  void handleZoneError(Object error, StackTrace stack) {
    record(error, stack, source: GlobalErrorSource.zone);
  }

  /// Clears the visible modal while retaining the bounded history.
  ///
  /// Legacy no-argument entry point kept for diagnostics integrations; the
  /// error modal calls [closeDialog] with the exact report it displayed.
  void dismissDialog() {
    if (_activeDialog == null && _dialogQueue.isEmpty) return;
    _rememberDismissed(_activeDialog ?? _dialogQueue.first);
    _activeDialog = null;
    _dialogQueue.clear();
    _scheduleNotification();
  }

  /// Discards a pending modal the user never saw, without silencing its
  /// repeats.
  void dropDialog() {
    if (_activeDialog == null && _dialogQueue.isEmpty) return;
    _activeDialog = null;
    _dialogQueue.clear();
    _scheduleNotification();
  }

  /// Backwards-compatible name retained for diagnostics integrations.
  void dismissBanner() => dismissDialog();

  /// Clears all in-memory diagnostics. No user content is affected.
  void clearHistory() {
    clearTransientReports();
    _activeDialog = null;
    _dialogQueue.clear();
    _dismissedFingerprints.clear();
    _reports.clear();
    _recentFingerprints.clear();
    _scheduleNotification();
  }

  /// Drops every debug-only layout assertion from the history, the modal and
  /// the in-memory diagnostics.
  ///
  /// Called a moment after the last one, so a test can never leave traces
  /// behind.
  void clearTransientReports() {
    _transientTimer?.cancel();
    _transientTimer = null;

    final transientIds = _reports
        .where((report) => report.isTransient)
        .map((report) => report.id)
        .toSet();
    final dialogIsTransient = _activeDialog?.isTransient ?? false;
    if (transientIds.isEmpty && !dialogIsTransient) return;

    _reports.removeWhere((report) => report.isTransient);
    _recentFingerprints.removeWhere((_, report) => report.isTransient);
    if (dialogIsTransient) _activeDialog = null;
    if (transientIds.isNotEmpty) {
      AppLogger().removeEntries(
        (entry) => transientIds.any(entry.message.contains),
      );
    }
    _scheduleNotification();
  }

  void _scheduleTransientPurge() {
    _transientTimer?.cancel();
    _transientTimer = Timer(_transientLifetime, clearTransientReports);
  }

  /// Debug-only layout assertions: shown while their test runs, then removed
  /// from every store and never written to disk.
  static bool _isTransient(Object error) => _isLayoutOverflow(error);

  /// True for the framework's `RenderFlex overflowed by N pixels` family.
  ///
  /// These are diagnostics about a clipped widget, not failures of an
  /// operation: they have no user action attached and they repeat on every
  /// layout pass while the widget stays on screen.
  static bool _isLayoutOverflow(Object error) =>
      error.toString().contains('overflowed by');

  void _queueDialog(GlobalErrorReport report) {
    if (_dismissedFingerprints.containsKey(report.fingerprint)) return;
    // One modal at a time. A repeat of the failure already on screen (or
    // already waiting for its turn) adds nothing.
    if (_activeDialog?.fingerprint == report.fingerprint) return;
    if (_dialogQueue.any(
      (queued) => queued.fingerprint == report.fingerprint,
    )) {
      return;
    }
    _dialogQueue.add(report);
    while (_dialogQueue.length > _maxQueuedDialogs) {
      _dialogQueue.removeAt(0);
    }
    _scheduleNotification();
  }

  void _rememberDismissed(GlobalErrorReport report) {
    final fingerprint = report.fingerprint;
    if (fingerprint.isEmpty) return;
    // Re-inserting moves the entry last, so the oldest one is always the
    // first key and the cap evicts the least recently seen failure.
    _dismissedFingerprints.remove(fingerprint);
    _dismissedFingerprints[fingerprint] = DateTime.now();
    while (_dismissedFingerprints.length > _maxDismissedFingerprints) {
      _dismissedFingerprints.remove(_dismissedFingerprints.keys.first);
    }
  }

  void _scheduleNotification() {
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    try {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notificationScheduled = false;
        if (!_disposed) notifyListeners();
      });
      // A post-frame callback only runs on a real frame. If the app is idle
      // when the previous modal closes, without this the notification would
      // stay scheduled forever and later failures would never reach the UI.
      SchedulerBinding.instance.scheduleFrame();
    } catch (_) {
      _notificationScheduled = false;
      // Errors can arrive while the framework is starting up. The record is
      // still retained and will be visible on the first app build.
    }
  }

  static String _safeTypeName(Object error) {
    final typeName = error.runtimeType.toString();
    final safeName = typeName.replaceAll(RegExp(r'[^A-Za-z0-9_.$<>]'), '');
    if (safeName.isEmpty) return 'UnexpectedError';
    return safeName.length > 80 ? safeName.substring(0, 80) : safeName;
  }

  static String _fingerprint(String type, String stack) {
    final frames = stack.split('\n').skip(1).take(3).join('|');
    // Keep only an opaque in-process fingerprint, never a second raw copy of
    // stack paths in the deduplication map.
    return '${type.hashCode}_${frames.hashCode}';
  }

  static String _sanitizeStack(String stack) {
    return stack.split('\n').take(30).map(sanitizeLocalPaths).join('\n');
  }

  @override
  void dispose() {
    _disposed = true;
    _transientTimer?.cancel();
    _transientTimer = null;
    super.dispose();
  }
}
