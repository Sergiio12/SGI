// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/screen/inbox/inbox_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/signed_feed_fixture.dart';

const String _feed = '''
{
  "notifications": [
    {
      "id": "a1",
      "title": "Pautas de medicación",
      "body": "Ya puedes crear pautas con varias horas al día.",
      "publishedAt": "2026-12-10T09:00:00Z",
      "type": "update",
      "url": "https://example.com/update"
    },
    {
      "id": "a2",
      "title": "Festivos por comunidad",
      "body": "Los festivos regionales ya no se mezclan.",
      "publishedAt": "2026-12-09T09:00:00Z",
      "type": "info"
    }
  ]
}
''';

Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 50),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 5),
);

void main() {
  testWidgets('the inbox reads, filters and marks official notices', (
    tester,
  ) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    final fixture = await SignedFeedFixture.create();
    await settings.cacheOfficialNotifications(
      jsonEncode(await fixture.envelope(_feed, serial: 1)),
      fetchedAt: DateTime.utc(2026, 12, 10, 12),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: InboxScreen(
            autoRefresh: false,
            trustedKeys: fixture.trustedKeys,
          ),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Official notifications'), findsOneWidget);
    expect(find.text('Developer announcements'), findsOneWidget);
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.text('Announcements'), findsOneWidget);
    expect(find.text('Pautas de medicación'), findsOneWidget);
    expect(find.text('Festivos por comunidad'), findsOneWidget);

    // Opening a notice marks it read and shows the full body.
    await tester.tap(find.text('Pautas de medicación'));
    await settle(tester);
    expect(find.text('Close'), findsOneWidget);
    expect(settings.officialNotificationSeenIds, contains('a1'));
    expect(settings.officialNotificationSeenIds, isNot(contains('a2')));

    await tester.tap(find.text('Close'));
    await settle(tester);
    expect(find.text('1 unread'), findsOneWidget);

    // The unread filter hides the notice that was just read.
    await tester.tap(find.text('Unread'));
    await settle(tester);
    expect(find.text('Pautas de medicación'), findsNothing);
    expect(find.text('Festivos por comunidad'), findsOneWidget);

    await tester.tap(find.text('All'));
    await settle(tester);

    // Marking everything read empties the unread filter and the hero CTA.
    expect(find.text('Mark all as read'), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    // The success toast animates while it is visible; pump a fixed amount
    // instead of waiting for an animation that only ends with its timer.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(settings.officialNotificationSeenIds, containsAll(['a1', 'a2']));
    expect(find.text('Mark all as read'), findsNothing);
    expect(find.text("You're all caught up."), findsOneWidget);

    await tester.tap(find.text('Unread'));
    await settle(tester);
    expect(find.text('No unread announcements'), findsOneWidget);

    await tester.tap(find.text('All'));
    await settle(tester);

    // Search filters by title and body.
    await tester.enterText(find.byType(TextField), 'festivos');
    await settle(tester);
    expect(find.text('Festivos por comunidad'), findsOneWidget);
    expect(find.text('Pautas de medicación'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz-nothing');
    await settle(tester);
    expect(find.text('No results found'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });

  testWidgets('an empty cache shows the empty state', (tester) async {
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
          home: InboxScreen(autoRefresh: false),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('No announcements'), findsWidgets);
    expect(
      find.text('Official announcements from the developer will appear here.'),
      findsWidgets,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
  });
}
