// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:flutter/material.dart';

enum LockState { unlocked, locked }

class LockService extends ChangeNotifier with WidgetsBindingObserver {
  LockState _state = LockState.unlocked;
  DateTime? _pausedTime;
  int _lockTimeoutMinutes = 1;
  bool _autoLockEnabled = false;

  void setLockTimeout(int minutes) {
    _lockTimeoutMinutes = minutes;
  }

  void setAutoLockEnabled(bool enabled) {
    _autoLockEnabled = enabled;
  }

  LockState get state => _state;
  bool get isLocked => _state == LockState.locked;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_autoLockEnabled) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      _pausedTime ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedTime != null) {
        final elapsed = DateTime.now().difference(_pausedTime!);
        // A clock rollback makes `elapsed` negative; fail closed and lock.
        if (elapsed.isNegative || elapsed.inMinutes >= _lockTimeoutMinutes) {
          lock();
        }
        _pausedTime = null;
      }
    }
  }

  /// Arms the lock before the first widget build without notifying listeners
  /// during mount. LockGate calls this synchronously so the first Flutter frame
  /// is the lock screen, not the restored content.
  void lockBeforeFirstFrame() {
    _state = LockState.locked;
  }

  Future<void> lock() async {
    if (_state == LockState.locked) return;
    _state = LockState.locked;
    notifyListeners();
  }

  Future<void> unlock() async {
    _state = LockState.unlocked;
    _pausedTime = null;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
