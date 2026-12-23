// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Central registry of the interface elements that float above a screen.
///
/// Fixed warnings and information messages must not compete with a selection
/// bar or an open popup. Every owner registers a stable source while it is
/// active; the message stack listens to [active] and gets out of the way.
/// Using a multiset (a set of source ids) means nested overlays work: closing
/// one popup does not reveal the messages while another one is still open.
abstract final class FloatingUiState {
  static final Set<String> _sources = <String>{};

  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static void setSource(String source, bool enabled) {
    if (source.isEmpty) return;
    final changed = enabled ? _sources.add(source) : _sources.remove(source);
    if (!changed) return;
    _publish();
  }

  /// Drops every source. Used when a new root is mounted so a popup that was
  /// open in the previous tree cannot leave messages hidden forever.
  static void clear() {
    if (_sources.isEmpty) return;
    _sources.clear();
    _publish();
  }

  static bool _publishScheduled = false;

  /// Publishes the current state without dirtying a listener mid-frame.
  ///
  /// Selection scaffolds sync from [State.didUpdateWidget], and a collection
  /// screen can be rebuilt by an ancestor LayoutBuilder while that frame is
  /// still being laid out. Notifying there would mark an already-built
  /// ValueListenableBuilder dirty and abort the selection with
  /// "setState() called during build". The notification lands right after the
  /// frame instead; the same frame still renders the previous state.
  static void _publish() {
    final value = _sources.isNotEmpty;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_publishScheduled) return;
      _publishScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _publishScheduled = false;
        active.value = _sources.isNotEmpty;
      });
      return;
    }
    if (active.value != value) active.value = value;
  }

  @visibleForTesting
  static void resetForTest() => clear();
}

/// Marks modal, dialog, action-sheet and popup routes as floating UI.
///
/// Full page routes are navigation, not a floating layer: their own screens
/// may legitimately show fixed messages, so they are not tracked.
class FloatingUiRouteObserver extends NavigatorObserver {
  final Map<Route<dynamic>, String> _routes = <Route<dynamic>, String>{};

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _track(route);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _untrack(route);
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _untrack(route);
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _untrack(oldRoute);
    if (newRoute != null) _track(newRoute);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  void _track(Route<dynamic> route) {
    if (route is! PopupRoute) return;
    final source = 'route-${identityHashCode(route)}';
    _routes[route] = source;
    FloatingUiState.setSource(source, true);
  }

  void _untrack(Route<dynamic> route) {
    final source = _routes.remove(route);
    if (source == null) return;
    FloatingUiState.setSource(source, false);
  }
}
