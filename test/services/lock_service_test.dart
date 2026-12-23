// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart' hide LockState;
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/lock_service.dart';

/// Auto-lock is a security control: if it fails open the app stays unlocked
/// while it sits in the background. These tests pin the state machine that
/// decides it — states, notifications, and the two ways it can be defeated
/// (auto-lock disabled, or a timeout that never elapses).
void main() {
  // `LockService.dispose` unregisters itself from the platform binding, so the
  // test binding has to exist before any service is torn down.
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  group('LockService state', () {
    test('starts unlocked and notifies on every transition', () {
      final service = LockService();
      addTearDown(service.dispose);
      var notifications = 0;
      service.addListener(() => notifications++);

      expect(service.state, LockState.unlocked);
      expect(service.isLocked, isFalse);

      service.lock();
      expect(service.state, LockState.locked);
      expect(service.isLocked, isTrue);
      expect(notifications, 1);

      service.unlock();
      expect(service.state, LockState.unlocked);
      expect(service.isLocked, isFalse);
      expect(notifications, 2);
    });

    test('locking twice notifies once', () async {
      final service = LockService();
      addTearDown(service.dispose);
      var notifications = 0;
      service.addListener(() => notifications++);

      await service.lock();
      await service.lock();

      expect(service.isLocked, isTrue);
      expect(notifications, 1);
    });

    test('unlock clears the paused timestamp', () async {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(0);

      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      await service.unlock();
      // With no pause on record, a later resume must not lock anything.
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isFalse);
    });
  });

  group('auto-lock', () {
    test('is off by default, so backgrounding never locks', () {
      final service = LockService();
      addTearDown(service.dispose);

      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isFalse);
    });

    test('locks on resume once the timeout has elapsed', () {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(0);

      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isTrue);
    });

    test('does not lock on resume before the timeout', () {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(60);

      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isFalse);
    });

    test('a second resume without a new pause does not re-lock', () async {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(0);

      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(service.isLocked, isTrue);

      await service.unlock();
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isFalse);
    });

    test('inactive and detached states do not lock', () {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(0);

      service.didChangeAppLifecycleState(AppLifecycleState.inactive);
      service.didChangeAppLifecycleState(AppLifecycleState.detached);

      expect(service.isLocked, isFalse);
    });

    test('desktop hidden and inactive states start the lock timer', () {
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
      ]) {
        final service = LockService();
        addTearDown(service.dispose);
        service.setAutoLockEnabled(true);
        service.setLockTimeout(0);

        service.didChangeAppLifecycleState(state);
        service.didChangeAppLifecycleState(AppLifecycleState.resumed);

        expect(service.isLocked, isTrue, reason: '$state must lock on resume');
      }
    });

    test('turning auto-lock off stops the background lock', () {
      final service = LockService();
      addTearDown(service.dispose);
      service.setAutoLockEnabled(true);
      service.setLockTimeout(0);

      service.setAutoLockEnabled(false);
      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.isLocked, isFalse);
    });
  });
}
