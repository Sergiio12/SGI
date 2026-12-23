// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/// Narrow settings contract read by helpers outside the widget tree.
abstract class GlobalSettingsSource {
  bool get shimmerEnabled;
  int get toastDurationSeconds;
  bool get showSuccessMessages;
}

GlobalSettingsSource? _settings;

/// Publishes the live settings to helpers that sit outside the widget tree
/// (skeleton placeholders, in-app toast timings). Mirrors the way haptics are
/// bridged through [setHapticSettings].
void setGlobalSettings(GlobalSettingsSource settings) {
  _settings = settings;
}

/// Returns every preference to its built-in default. Tests use it to avoid
/// leaking one provider into the next case.
void clearGlobalSettings() {
  _settings = null;
}

/// Whether placeholder cards animate their loading sheen.
bool get shimmerAnimationsEnabled => _settings?.shimmerEnabled ?? true;

/// How long a toast stays on screen before it auto-dismisses.
Duration get toastDuration =>
    Duration(seconds: _settings?.toastDurationSeconds ?? 4);

/// Success confirmations can be turned off from settings. Warnings, errors
/// and plain information are always shown.
bool get showSuccessMessages => _settings?.showSuccessMessages ?? true;
