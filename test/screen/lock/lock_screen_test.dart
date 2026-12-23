// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/lock/lock_screen.dart';
import 'package:second_brain/services/security/pin_credential_hasher.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('a correct PIN unlocks after the green feedback', (tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setPinLockEnabled(
      value: true,
      pinHash: await tester.runAsync(() => PinCredentialHasher.hash('1234')),
      pinLength: 4,
    );
    var unlocked = false;

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          theme: BrainTheme.lightTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LockScreen(onUnlocked: () => unlocked = true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }

    for (var i = 0; i < 120 && !unlocked; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(unlocked, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('a wrong PIN shows an error and never unlocks', (tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setPinLockEnabled(
      value: true,
      pinHash: await tester.runAsync(() => PinCredentialHasher.hash('9999')),
      pinLength: 4,
    );
    var unlocked = false;

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LockScreen(onUnlocked: () => unlocked = true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }

    for (
      var i = 0;
      i < 100 && find.textContaining('PIN incorrecto').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.textContaining('PIN incorrecto'), findsOneWidget);
    expect(unlocked, isFalse);

    // The red feedback lasts 1.5 s; let it finish so the screen is idle again.
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('renders above the navigator without an Overlay ancestor', (
    tester,
  ) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    addTearDown(settings.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // app.dart draws the lock over the whole navigator, outside the
          // Overlay; a Tooltip there requires an Overlay it cannot find.
          builder: (context, child) => Stack(
            children: [
              Positioned.fill(child: child ?? const SizedBox.shrink()),
              Positioned.fill(
                child: LockScreen(onUnlocked: () {}),
              ),
            ],
          ),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Introduce tu PIN'), findsOneWidget);
  });

  testWidgets('fits narrow screens in both themes with large text', (
    tester,
  ) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    addTearDown(settings.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final theme in [BrainTheme.lightTheme, BrainTheme.darkTheme]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settings,
            child: MaterialApp(
              theme: theme,
              locale: const Locale('es'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: LockScreen(onUnlocked: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Introduce tu PIN'), findsOneWidget);
        expect(find.text('0'), findsOneWidget);
      }
    }
  });
}
