// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/data_sources_screen.dart';
import 'package:second_brain/services/security/secure_screen_service.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  testWidgets('data sources allows screenshots while it is visible', (
    tester,
  ) async {
    SecureScreenService.resetForTest();
    addTearDown(SecureScreenService.resetForTest);
    final calls = <bool>[];
    SecureScreenService.debugSetSecureFlag = (enabled) async {
      calls.add(enabled);
      return true;
    };
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    addTearDown(settings.dispose);
    // Secure screen is opt-in; enable it to check the temporary screenshot
    // allowance restores the user's preference on exit.
    await settings.setSecureScreen(true);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DataSourcesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, isNotEmpty);
    expect(calls.last, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(calls.last, isTrue);
  });
}
