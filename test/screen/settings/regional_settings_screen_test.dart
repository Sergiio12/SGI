// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/regional_settings_screen.dart';
import 'package:second_brain/utils/format_prefs.dart';
import 'package:second_brain/widgets/settings/settings.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('regional selectors persist the chosen currency and country',
      (tester) async {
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
          home: RegionalSettingsScreen(),
        ),
      ),
    );

    expect(find.text('Language & region'), findsOneWidget);
    expect(find.text('Calendar'), findsNothing);
    expect(find.text('CALENDAR'), findsOneWidget);

    final dropdowns = find.byType(DropdownButton<String>);
    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Euro').last);
    await tester.pump();
    expect(settings.currencySymbol, '€');

    await tester.ensureVisible(dropdowns.at(2));
    await tester.tap(dropdowns.at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mexico').last);
    await tester.pump();
    expect(settings.preferences.countryCode, 'MX');

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('format controls persist the format preferences',
      (tester) async {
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
          home: RegionalSettingsScreen(),
        ),
      ),
    );

    Future<void> pickDropdown(String tileTitle, String optionLabel) async {
      final title = find.text(tileTitle);
      await tester.ensureVisible(title);
      final dropdown = find.descendant(
        of: find.ancestor(
          of: title,
          matching: find.byType(SettingsDropdownTile),
        ),
        matching: find.byType(DropdownButton<String>),
      );
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(optionLabel).last);
      await tester.pumpAndSettle();
    }

    await pickDropdown('Primer día de la semana', 'Domingo');
    expect(settings.weekStart, 7);
    expect(FormatPrefs.weekStart, 7);

    await pickDropdown('Formato de fecha', 'ISO (2026-10-05)');
    expect(settings.dateFormat, 'iso');
    expect(FormatPrefs.dateFormat, 'iso');

    final timeTitle = find.text('Formato de 24 horas');
    await tester.ensureVisible(timeTitle);
    final timeToggle = find.descendant(
      of: find.ancestor(
        of: timeTitle,
        matching: find.byType(SettingsSwitchTile),
      ),
      matching: find.byType(Switch),
    );
    await tester.tap(timeToggle);
    await tester.pump();
    expect(settings.timeFormat24h, isFalse);
    expect(FormatPrefs.timeFormat24h, isFalse);

    await pickDropdown('Símbolo de moneda', 'Después del importe');
    expect(settings.moneySymbolPosition, 'after');
    expect(FormatPrefs.moneySymbolPosition, 'after');

    await pickDropdown('Decimales', '0');
    expect(settings.moneyDecimals, 0);
    expect(FormatPrefs.moneyDecimals, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
