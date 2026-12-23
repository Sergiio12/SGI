// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/services.dart';

import 'logging.dart';

/// Narrow settings contract read by the haptic feedback bridge.
abstract class HapticSettingsSource {
  bool get hapticFeedback;
  String get hapticIntensity;
}

HapticSettingsSource? _hapticSettings;

void setHapticSettings(HapticSettingsSource settings) {
  _hapticSettings = settings;
}

class HapticHelper {
  static bool get _isEnabled => _hapticSettings?.hapticFeedback ?? true;

  static String get _intensity => _hapticSettings?.hapticIntensity ?? 'medium';

  static void light() => _impact(0);

  static void medium() => _impact(1);

  static void heavy() => _impact(2);

  static void selection() {
    if (!_isEnabled) return;
    // Selection clicks are already subtle. At the strongest preference, use a
    // light impact so the user's chosen intensity remains perceptible.
    _safeHaptic(
      _intensity == 'high'
          ? HapticFeedback.lightImpact
          : HapticFeedback.selectionClick,
    );
  }

  static void _impact(int requestedStrength) {
    if (!_isEnabled) return;

    // Preserve each call site's semantic strength at the default setting,
    // while allowing the preference to soften or strengthen it consistently.
    final effectiveStrength = switch (_intensity) {
      'low' => 0,
      'high' => requestedStrength < 2 ? requestedStrength + 1 : 2,
      _ => requestedStrength,
    };
    final feedback = switch (effectiveStrength) {
      0 => HapticFeedback.lightImpact,
      1 => HapticFeedback.mediumImpact,
      _ => HapticFeedback.heavyImpact,
    };
    _safeHaptic(feedback);
  }

  static void _safeHaptic(Future<void> Function() feedback) {
    try {
      unawaited(feedback().catchError((error, stack) {
        logError('Haptic feedback failed', error, stack);
      }));
    } catch (error, stack) {
      logError('Haptic feedback execution failed', error, stack);
    }
  }
}
