// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'logging.dart';

class Debouncer {
  final Duration delay;
  Timer? _timer;
  FutureOr<void> Function()? _pendingAction;
  Future<void>? _runningAction;

  Debouncer({this.delay = const Duration(milliseconds: 300)});

  void call(FutureOr<void> Function() action) {
    _pendingAction = action;
    _timer?.cancel();
    _timer = Timer(delay, () {
      _timer = null;
      // A debounced save has no caller to receive the error. The action is
      // re-queued by _runPending, so log it instead of surfacing a global
      // "unexpected error" dialog on a transient disk failure.
      unawaited(
        _runPending().catchError((Object error, StackTrace stack) {
          AppLogger().warning(
            'Debouncer: background save failed; retrying on the next change',
            category: LogCategory.storage,
            zone: LogZone.storage,
            error: error,
            stack: stack,
          );
        }),
      );
    });
  }

  Future<void> _runPending() async {
    final runningAction = _runningAction;
    if (runningAction != null) await runningAction;

    final action = _pendingAction;
    if (action == null) return;
    _pendingAction = null;

    final operation = Future<void>.sync(action);
    _runningAction = operation;
    try {
      await operation;
    } catch (_) {
      // Keep the failed action for the next flush. A newer action queued while
      // this one ran wins because it persists the latest full snapshot.
      _pendingAction ??= action;
      rethrow;
    } finally {
      if (identical(_runningAction, operation)) _runningAction = null;
    }
  }

  /// Runs pending work immediately and waits for both queued and in-flight
  /// asynchronous actions. This is used before multi-document transactions.
  /// A failed action stays queued for the next flush and its error is rethrown.
  Future<void> flush() async {
    while (true) {
      _timer?.cancel();
      _timer = null;

      final runningAction = _runningAction;
      if (runningAction != null) {
        await runningAction;
        continue;
      }
      if (_pendingAction == null) return;
      await _runPending();
    }
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _pendingAction = null;
  }

  void dispose() {
    cancel();
  }
}
