// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

import '../platform/platform_channel.dart';

/// Applies the `secureScreen` preference to the Android window.
///
/// The first application happens in [AppBootstrap] before `runApp`, so the
/// first Flutter frame cannot reach the recents snapshot. Later changes are
/// applied from the app widget.
abstract final class SecureScreenService {
  static bool? _lastApplied;
  static int _captureAllowedDepth = 0;
  static Future<void> _applyQueue = Future<void>.value();

  @visibleForTesting
  static Future<bool> Function(bool enabled)? debugSetSecureFlag;

  @visibleForTesting
  static void resetForTest() {
    _lastApplied = null;
    _captureAllowedDepth = 0;
    _applyQueue = Future<void>.value();
    debugSetSecureFlag = null;
  }

  static Future<void> apply(bool enabled, {bool force = false}) {
    // Some screens intentionally allow screenshots even when the privacy
    // preference protects the rest of the app.
    final effective = enabled && _captureAllowedDepth == 0;
    final next = _applyQueue.then((_) async {
      if (!force && _lastApplied == effective) return;
      final applied =
          await (debugSetSecureFlag ?? PlatformChannel.setSecureFlag)(
            effective,
          );
      // Cache only a confirmed native result. A transient failure or a new
      // Android window must not leave the setting looking applied forever.
      _lastApplied = applied ? effective : null;
    });
    _applyQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Temporarily clears FLAG_SECURE while a screen that allows screenshots is
  /// visible. Pair every call with [restoreCapture].
  static Future<void> allowCapture() {
    _captureAllowedDepth++;
    return apply(false);
  }

  /// Leaving a capture-allowed screen restores the privacy preference unless
  /// another screen still holds an allowance.
  static Future<void> restoreCapture(bool enabled) {
    if (_captureAllowedDepth > 0) _captureAllowedDepth--;
    return apply(enabled);
  }
}
