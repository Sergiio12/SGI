// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../services/lock_service.dart';

/// Keeps [LockService] in sync with the app-lock settings.
///
/// The service is created before the settings screen exists, so without this
/// bridge enabling a PIN at runtime would leave auto-lock disabled until the
/// next launch (and removing it would leave a lock with no credential).
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  late final LockService _lock;
  late final SettingsProvider _settings;

  @override
  void initState() {
    super.initState();
    _lock = context.read<LockService>();
    _settings = context.read<SettingsProvider>()..addListener(_applySettings);
    WidgetsBinding.instance.addObserver(_lock);
    _applySettings();
    if (_lockEnabled) {
      // Lock before the first build. A post-frame callback let the content
      // reach the first frame and the app-switcher snapshot.
      _lock.lockBeforeFirstFrame();
    }
  }

  bool get _lockEnabled =>
      _settings.pinLockEnabled || _settings.biometricLockEnabled;

  void _applySettings() {
    _lock.setLockTimeout(_settings.lockTimeoutMinutes);
    _lock.setAutoLockEnabled(_lockEnabled);
    if (!_lockEnabled && _lock.isLocked) {
      _lock.unlock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_lock);
    _settings.removeListener(_applySettings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
