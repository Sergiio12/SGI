// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/preferences_screen.dart';
import 'package:second_brain/widgets/settings/settings.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('preferences opens the sidebar visibility sheet',
      (tester) async {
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
          home: PreferencesScreen(),
        ),
      ),
    );

    final sidebarTile = find.text('Pestañas en la barra lateral');
    await tester.scrollUntilVisible(sidebarTile, 240);
    await tester.ensureVisible(sidebarTile);
    await tester.pumpAndSettle();
    await tester.tap(sidebarTile);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsSheet), findsOneWidget);
    expect(find.byType(SettingsSwitchTile), findsWidgets);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
