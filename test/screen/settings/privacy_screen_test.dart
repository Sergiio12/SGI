// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/privacy_screen.dart';
import 'package:second_brain/services/security/pin_credential_hasher.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('biometric unlock cannot be turned on before a PIN exists', (
    tester,
  ) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: const MaterialApp(
          locale: Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PrivacyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Desbloqueo biométrico'), findsOneWidget);
    expect(find.textContaining('Configura primero un PIN'), findsOneWidget);

    // Switch order: PIN lock, biometric unlock, hide in multitasking.
    var switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches.length, 3);
    expect(switches[1].value, isFalse);
    expect(
      switches[1].onChanged,
      isNull,
      reason: 'biometric unlock without a PIN has no fallback',
    );

    await settings.setPinLockEnabled(
      value: true,
      pinHash: await tester.runAsync(() => PinCredentialHasher.hash('1234')),
      pinLength: 4,
    );
    await tester.pump();

    switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches[1].onChanged, isNotNull);
    await tester.ensureVisible(find.byType(Switch).at(1));
    await tester.tap(find.byType(Switch).at(1));

    // No platform channel in a widget test: the availability check fails and
    // the setting must stay off instead of lighting up a button that cannot
    // succeed.
    await tester.pumpAndSettle();
    expect(settings.biometricLockEnabled, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets(
    'setting a PIN closes the dialog without disposing its fields early',
    (tester) async {
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      final notifications = NotificationController();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NotificationController>.value(
              value: notifications,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('es'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const NotificationWrapper(child: PrivacyScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('Crear PIN'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '1234');
      await tester.enterText(find.byType(TextField).at(1), '1234');
      await tester.tap(find.text('Confirmar'));
      await tester.pump();

      // Hashing is real async work, so advance the test clock while the PBKDF2
      // derivation runs. This is also what catches a controller being disposed
      // while the dialog route is still animating out.
      for (var i = 0; i < 40 && !settings.pinLockEnabled; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(settings.pinLockEnabled, isTrue);
      expect(find.text('PIN configurado'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      notifications.dispose();
      settings.dispose();
    },
  );
}
