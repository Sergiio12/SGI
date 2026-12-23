// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/navigation_tabs.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/widgets/section_tip_banner.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

Future<SettingsProvider> _loadedProvider() async {
  final provider = SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );
  await provider.load();
  return provider;
}

Widget _bannerApp(SettingsProvider provider, String screenId) =>
    ChangeNotifierProvider<SettingsProvider>.value(
      value: provider,
      child: MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SectionTipBanner(screenId: screenId)),
      ),
    );

void main() {
  testWidgets('section tip appears once per section and persists dismissal', (
    tester,
  ) async {
    final provider = await _loadedProvider();
    addTearDown(provider.dispose);
    await tester.pumpWidget(_bannerApp(provider, 'projects'));

    expect(find.text('¿Sabías que...?'), findsOneWidget);
    expect(find.textContaining('tablero y lista'), findsOneWidget);

    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(find.text('¿Sabías que...?'), findsNothing);
    expect(provider.seenSectionTips, contains('projects'));

    expect(
      sectionTipMessage(
        AppLocalizations.of(tester.element(find.byType(Scaffold))),
        'projects',
      ),
      isNotNull,
    );
  });

  test('every section has a varied pool of tips', () {
    final l10n = lookupAppLocalizations(const Locale('es'));
    for (final tabId in AppNavTabs.ids) {
      final tips = sectionTips(l10n, tabId);
      expect(tips.length, greaterThanOrEqualTo(10), reason: tabId);
      expect(tips.toSet().length, tips.length, reason: tabId);
      expect(tips.every((tip) => tip.trim().isNotEmpty), isTrue);
    }
  });

  testWidgets('another tip cycles through the section pool', (tester) async {
    final provider = await _loadedProvider();
    addTearDown(provider.dispose);
    await tester.pumpWidget(_bannerApp(provider, 'tasks'));

    expect(find.textContaining('Desliza una tarea'), findsOneWidget);
    await tester.tap(find.text('Otro consejo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Desliza una tarea'), findsNothing);
    expect(find.textContaining('registro rápido'), findsOneWidget);
    expect(provider.seenSectionTips, isNot(contains('tasks')));
  });

  test('pending update window starts once and is kept per build', () async {
    final provider = await _loadedProvider();
    addTearDown(provider.dispose);
    final first = DateTime.utc(2026, 12, 16, 10);
    await provider.markPendingUpdateStarted(2000, first);
    expect(provider.pendingUpdateBuild, 2000);
    expect(provider.pendingUpdateStartedAt(2000), first);
    await provider.markPendingUpdateStarted(
      2000,
      first.add(const Duration(hours: 3)),
    );
    expect(provider.pendingUpdateStartedAt(2000), first);
    expect(provider.pendingUpdateStartedAt(1999), isNull);
    final newer = first.add(const Duration(hours: 5));
    await provider.markPendingUpdateStarted(2001, newer);
    expect(provider.pendingUpdateStartedAt(2000), isNull);
    expect(provider.pendingUpdateStartedAt(2001), newer);
  });
}
