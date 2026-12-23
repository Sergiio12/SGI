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
  testWidgets('dashboard visibility controls update the stored preference',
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

    expect(settings.isDashboardSectionVisible('calendar'), isTrue);
    final calendarLabel = find.text('Calendario semanal');
    await tester.scrollUntilVisible(calendarLabel, 240);
    final tile = find.ancestor(
      of: calendarLabel,
      matching: find.byType(SettingsSwitchTile),
    );
    final toggle = find.descendant(of: tile, matching: find.byType(Switch));
    await tester.tap(toggle);
    await tester.pump();

    expect(settings.isDashboardSectionVisible('calendar'), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('preferences opens the dashboard section reorder sheet',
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

    final reorderTile = find.text('Reordenar secciones del panel');
    await tester.scrollUntilVisible(reorderTile, 240);
    await tester.ensureVisible(reorderTile);
    await tester.pumpAndSettle();
    await tester.tap(reorderTile);
    await tester.pumpAndSettle();

    expect(find.byType(ReorderableListView), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle_rounded), findsWidgets);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableListView), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
