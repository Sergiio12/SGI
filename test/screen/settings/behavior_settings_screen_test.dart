// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/behavior_settings_screen.dart';
import 'package:second_brain/widgets/settings/settings.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  SettingsProvider buildSettings() => SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );

  Future<void> pumpScreen(WidgetTester tester, SettingsProvider settings) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BehaviorSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> closeScreen(WidgetTester tester, SettingsProvider settings) async {
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  }

  Finder dropdownFor(String title) => find.ancestor(
        of: find.text(title),
        matching: find.byType(SettingsDropdownTile),
      );

  Future<void> openDropdown(
    WidgetTester tester,
    Finder tile,
  ) async {
    final button = find.descendant(of: tile, matching: find.byType(DropdownButton<String>));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('shimmer preference is toggled from its switch', (tester) async {
    final settings = buildSettings();
    await pumpScreen(tester, settings);
    expect(settings.shimmerEnabled, isTrue);

    final switchFinder = find.descendant(
      of: find.ancestor(
        of: find.text('Loading shimmer'),
        matching: find.byType(SettingsSwitchTile),
      ),
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(switchFinder);
    await tester.tap(switchFinder);
    await tester.pump();

    expect(settings.shimmerEnabled, isFalse);

    await tester.tap(switchFinder);
    await tester.pump();
    expect(settings.shimmerEnabled, isTrue);

    await closeScreen(tester, settings);
  });

  testWidgets('toast duration is stored from the dropdown', (tester) async {
    final settings = buildSettings();
    await pumpScreen(tester, settings);
    expect(settings.toastDurationSeconds, 4);

    await openDropdown(tester, dropdownFor('Message duration'));
    await tester.tap(find.text('7 s').last);
    await tester.pump();

    expect(settings.toastDurationSeconds, 7);

    await closeScreen(tester, settings);
  });

  testWidgets('default screen views are stored per screen', (tester) async {
    final settings = buildSettings();
    await pumpScreen(tester, settings);
    expect(settings.screenDefault('finance_view'), 'monthly');

    await openDropdown(tester, dropdownFor('Finance'));
    await tester.tap(find.text('Day').last);
    await tester.pump();
    expect(settings.screenDefault('finance_view'), 'daily');

    final notesSortTiles = find.ancestor(
      of: find.text('Notes'),
      matching: find.byType(SettingsDropdownTile),
    );
    expect(notesSortTiles, findsNWidgets(2));
    await openDropdown(tester, notesSortTiles.last);
    await tester.tap(find.text('Title').last);
    await tester.pump();
    expect(settings.screenDefault('notes_sort'), 'title');

    await closeScreen(tester, settings);
  });
}
