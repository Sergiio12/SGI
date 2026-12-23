// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/accessibility_settings_screen.dart';
import 'package:second_brain/widgets/settings/settings.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('haptic controls update stored preferences', (tester) async {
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
          home: AccessibilitySettingsScreen(),
        ),
      ),
    );

    final hapticTile = find.ancestor(
      of: find.text('Vibration on interactions'),
      matching: find.byType(SettingsSwitchTile),
    );
    final hapticSwitch =
        find.descendant(of: hapticTile, matching: find.byType(Switch));
    await tester.ensureVisible(hapticSwitch);
    await tester.tap(hapticSwitch);
    await tester.pump();
    expect(settings.hapticFeedback, isFalse);

    await tester.tap(hapticSwitch);
    await tester.pump();
    expect(settings.hapticFeedback, isTrue);

    final intensityTile = find.byType(SettingsDropdownTile);
    final intensityDropdown = find.descendant(
      of: intensityTile,
      matching: find.byType(DropdownButton<String>),
    );
    await tester.ensureVisible(intensityDropdown);
    await tester.tap(intensityDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('High').last);
    await tester.pump();

    expect(settings.hapticIntensity, 'high');

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
