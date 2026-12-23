// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/lock_gate.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/lock_service.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsProvider settings;
  late LockService lock;

  setUp(() async {
    settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    lock = LockService();
  });

  tearDown(() async {
    await settings.flush();
    settings.dispose();
    lock.dispose();
  });

  Future<void> pumpGate(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<LockService>.value(value: lock),
        ],
        child: const LockGate(child: SizedBox.shrink()),
      ),
    );
  }

  testWidgets('enabling the PIN arms auto-lock without a relaunch', (
    tester,
  ) async {
    await pumpGate(tester);
    expect(lock.isLocked, isFalse);

    // Settings writes are real futures created in setUp; keep them out of the
    // widget fake-async zone so awaiting them does not deadlock the test.
    await tester.runAsync(() async {
      await settings.setPinLockEnabled(
        value: true,
        pinHash: 'digest',
        pinLength: 4,
      );
      await settings.setLockTimeoutMinutes(0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      expect(lock.isLocked, isTrue);
      await settings.flush();
    });
  });

  testWidgets('removing the PIN disarms the lock it armed', (tester) async {
    await pumpGate(tester);
    await tester.runAsync(() async {
      await settings.setPinLockEnabled(
        value: true,
        pinHash: 'digest',
        pinLength: 4,
      );
      await settings.setLockTimeoutMinutes(0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(lock.isLocked, isTrue);

      await settings.setPinLockEnabled(value: false);

      expect(
        lock.isLocked,
        isFalse,
        reason: 'a lock with no credential would trap the next session',
      );
      await settings.flush();
    });
  });

  testWidgets('starts locked when the app already has a PIN', (tester) async {
    await tester.runAsync(() async {
      await settings.setPinLockEnabled(
        value: true,
        pinHash: 'digest',
        pinLength: 4,
      );
    });

    await pumpGate(tester);
    await tester.pump();

    expect(lock.isLocked, isTrue);
    await tester.runAsync(settings.flush);
  });

  testWidgets('the first built frame does not expose content', (tester) async {
    await tester.runAsync(() async {
      await settings.setPinLockEnabled(
        value: true,
        pinHash: 'digest',
        pinLength: 4,
      );
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<LockService>.value(value: lock),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: LockGate(
            child: Consumer<LockService>(
              builder: (context, lock, _) =>
                  Text(lock.isLocked ? 'locked' : 'secret'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('locked'), findsOneWidget);
    expect(find.text('secret'), findsNothing);
    await tester.runAsync(settings.flush);
  });
}
