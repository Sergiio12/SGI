// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/tokens.dart';
import 'package:second_brain/config/design/typography.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/appearance_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets(
      'effects controls persist radius, speed, OLED and transparency',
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
          home: AppearanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.cornerRadius, 1.0);
    await tester.drag(find.byType(Slider).at(0), const Offset(600, 0));
    await tester.pump();
    expect(settings.cornerRadius, 2.0);
    expect(BrainRadius.scaleFactor, 2.0);

    await tester.drag(find.byType(Slider).at(1), const Offset(-600, 0));
    await tester.pump();
    expect(settings.animationSpeed, 0.25);
    expect(BrainTheme.animationSpeed, 0.25);

    Future<void> toggleSwitch(int index) async {
      final toggle = find.byType(Switch).at(index);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
    }

    // Switch order: dynamic color, OLED black, reduce transparency.
    expect(find.text('Negro puro (OLED)'), findsOneWidget);
    await toggleSwitch(1);
    expect(settings.oledBlack, isTrue);
    expect(BrainTheme.oledBlack, isTrue);

    expect(find.text('Reducir transparencias'), findsOneWidget);
    await toggleSwitch(2);
    expect(settings.reduceTransparency, isTrue);
    expect(BrainTheme.reduceTransparency, isTrue);

    await settings.setCornerRadius(1.0);
    await settings.setAnimationSpeed(1.0);
    await settings.setOledBlack(false);
    await settings.setReduceTransparency(false);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('font family picker changes the typography actually in use',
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
          home: AppearanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.fontFamily, BrainTypography.defaultFontFamily);
    final picker = find.byType(DropdownButton<String>);
    expect(picker, findsOneWidget);
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lora').last);
    await tester.pumpAndSettle();

    expect(settings.fontFamily, 'Lora');
    expect(BrainTypography.currentFontFamily, 'Lora');

    await settings.setFontFamily(BrainTypography.defaultFontFamily);
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
