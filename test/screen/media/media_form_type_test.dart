// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/screen/media/media_form_sheet.dart';

MediaItem _item({required int externalId, String? imdbId}) => MediaItem(
  id: 'm1',
  title: 'Example',
  mediaType: MediaType.tv,
  externalId: externalId,
  imdbId: imdbId,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<void> _pump(WidgetTester tester, MediaItem item) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      theme: BrainTheme.darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: MediaFormSheet(item: item)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an API record keeps its type and hides type selection', (
    tester,
  ) async {
    await _pump(tester, _item(externalId: 42));

    expect(find.text('Tipo'), findsNothing);
    expect(find.text('Película'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a manual record can still choose movie or series', (
    tester,
  ) async {
    await _pump(tester, _item(externalId: 0));

    expect(find.text('Tipo'), findsOneWidget);
    expect(find.text('Película'), findsOneWidget);
    expect(find.text('Serie'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
