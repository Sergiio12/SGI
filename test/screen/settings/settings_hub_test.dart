// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/settings/behavior_settings_screen.dart';
import 'package:second_brain/screen/settings/data_sources_screen.dart';
import 'package:second_brain/screen/settings/settings_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';

void main() {
  const sectionTitles = [
    'APPEARANCE',
    'LAYOUT & NAVIGATION',
    'BEHAVIOR',
    'LANGUAGE & REGION',
    'ACCESSIBILITY & INTERACTION',
    'MESSAGES AND ALERTS',
    'PRIVACY & SECURITY',
    'DATA',
    'INFO & SUPPORT',
  ];

  Future<SettingsProvider> pumpHub(WidgetTester tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  Future<void> closeHub(WidgetTester tester, SettingsProvider settings) async {
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  }

  testWidgets('settings hub lists every section', (tester) async {
    final settings = await pumpHub(tester);

    for (final title in sectionTitles) {
      expect(
        find.text(title),
        findsOneWidget,
        reason: 'missing section $title',
      );
    }

    await closeHub(tester, settings);
  });

  testWidgets('section summaries reflect the stored preferences', (
    tester,
  ) async {
    final settings = await pumpHub(tester);

    expect(settings.shimmerEnabled, isTrue);
    expect(find.text('On · 4 s'), findsOneWidget);

    await settings.setShimmerEnabled(false);
    await settings.setToastDurationSeconds(8);
    await tester.pump();

    expect(find.text('Off · 8 s'), findsOneWidget);

    await closeHub(tester, settings);
  });

  testWidgets('search trims whitespace and finds contact in the info section', (
    tester,
  ) async {
    final settings = await pumpHub(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('APPEARANCE'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'contact');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('INFO & SUPPORT'), findsOneWidget);
    expect(find.text('Contact the developer'), findsOneWidget);
    expect(find.text('APPEARANCE'), findsNothing);

    // A pending debounce must not resurrect a query after clearing it.
    await tester.enterText(find.byType(TextField), 'contactt');
    await tester.tap(
      find.descendant(
        of: find.byType(TextField),
        matching: find.byIcon(Icons.clear_rounded),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Contact the developer'), findsOneWidget);

    await closeHub(tester, settings);
  });

  testWidgets('the behavior tile opens the behavior screen', (tester) async {
    final settings = await pumpHub(tester);

    await tester.tap(find.text('Behavior'));
    await tester.pumpAndSettle();

    expect(find.byType(BehaviorSettingsScreen), findsOneWidget);

    await closeHub(tester, settings);
  });

  testWidgets('the data sources tile opens the provider settings', (
    tester,
  ) async {
    final settings = await pumpHub(tester);

    await tester.tap(find.text('Data sources'));
    await tester.pumpAndSettle();

    expect(find.byType(DataSourcesScreen), findsOneWidget);

    await closeHub(tester, settings);
  });
}
