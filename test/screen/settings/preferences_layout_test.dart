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
  Future<SettingsProvider> pumpPreferences(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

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
    return settings;
  }

  testWidgets('start screen dropdown stores the landing tab preference',
      (tester) async {
    final settings = await pumpPreferences(tester);
    expect(settings.landingTabId, 'dashboard');

    final tileTitle = find.text('Pantalla de inicio');
    await tester.scrollUntilVisible(tileTitle, 240);
    final dropdown = find.descendant(
      of: find.ancestor(
        of: tileTitle,
        matching: find.byType(SettingsDropdownTile),
      ),
      matching: find.byType(DropdownButton<String>),
    );
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tareas').last);
    await tester.pumpAndSettle();

    expect(settings.landingTabId, 'tasks');

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('sidebar visibility sheet toggles a hidden tab',
      (tester) async {
    final settings = await pumpPreferences(tester);
    expect(settings.hiddenTabs, isEmpty);

    final tileTitle = find.text('Pestañas en la barra lateral');
    await tester.scrollUntilVisible(tileTitle, 240);
    await tester.tap(tileTitle);
    await tester.pumpAndSettle();

    final diaryLabel = find.text('Diario');
    expect(diaryLabel, findsOneWidget);
    final toggle = find.descendant(
      of: find.ancestor(
        of: diaryLabel,
        matching: find.byType(SettingsSwitchTile),
      ),
      matching: find.byType(Switch),
    );
    await tester.tap(toggle);
    await tester.pump();

    expect(settings.hiddenTabs, contains('diary'));

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
