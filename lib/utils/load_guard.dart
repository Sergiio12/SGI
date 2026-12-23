// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Guards a provider's load result against a newer load.
///
/// A restore replaces the files while a background load may still be running.
/// Only the result of the newest load is allowed to reach the in-memory list;
/// older results must not overwrite it.
mixin LoadGuard {
  int _loadGeneration = 0;
  Future<void>? _loadInFlight;

  int beginLoad() => ++_loadGeneration;

  bool isCurrentLoad(int generation) => generation == _loadGeneration;

  /// Runs [load] once unless it is already running. A forced load starts a new
  /// read, while the generation check in the provider still discards the older
  /// result. Callers that receive the same future share one disk read.
  Future<void> runLoad({
    required bool force,
    required bool isLoaded,
    required Future<void> Function() load,
  }) {
    if (isLoaded && !force) return Future<void>.value();
    if (!force) {
      final inFlight = _loadInFlight;
      if (inFlight != null) return inFlight;
    }
    late final Future<void> result;
    result = load().whenComplete(() {
      if (identical(_loadInFlight, result)) _loadInFlight = null;
    });
    _loadInFlight = result;
    return result;
  }
}
