// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/notifications_screen.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('turning notifications off disables the nested settings', (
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
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotificationsScreen(),
        ),
      ),
    );

    expect(settings.notificationsEnabled, isTrue);
    expect(settings.remind24h, isTrue);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(settings.notificationsEnabled, isFalse);

    await tester.tap(find.byType(Switch).at(1), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(settings.remind24h, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('time zone picker searches and persists an IANA zone', (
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
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotificationsScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Timezone'));
    await tester.pumpAndSettle();
    expect(find.text('Select time zone'), findsOneWidget);

    // "UTC" must find the neutral zone, not every row whose offset label
    // starts with "UTC".
    await tester.enterText(find.byType(TextField).last, 'UTC');
    await tester.pump();
    expect(find.text('Madrid'), findsNothing);
    expect(find.text('UTC'), findsWidgets);

    await tester.enterText(find.byType(TextField).last, 'Madrid');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'Madrid').first);
    await tester.pumpAndSettle();

    expect(settings.timezone, 'Europe/Madrid');
    expect(find.textContaining('Madrid'), findsWidgets);

    // The picker resolves the device zone with a two-second timeout. The test
    // channel may not answer, so let that timer fire before tearing the tree
    // down; otherwise the test binding sees a pending timer.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
