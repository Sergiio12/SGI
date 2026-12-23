// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/providers/game_provider.dart';
import 'package:second_brain/screen/games/games_screen.dart';
import 'package:second_brain/widgets/collection_filter_sheet.dart';
import 'package:second_brain/widgets/collection_header_visibility.dart';
import 'package:second_brain/widgets/library_poster_card.dart';

import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('the game filter narrows the poster grid', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final now = DateTime(2026, 10, 6);
    final storage = MockStorageService();
    await storage.saveGameItems([
      GameItem(
        id: 'game-rpg',
        title: 'RPG Adventure',
        externalId: 0,
        platforms: const ['PC'],
        genres: const ['RPG'],
        status: GameStatus.playing,
        createdAt: now,
        updatedAt: now,
      ),
      GameItem(
        id: 'game-shooter',
        title: 'Shooter Arena',
        externalId: 0,
        platforms: const ['PS5'],
        genres: const ['Shooter'],
        status: GameStatus.playing,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final provider = GameProvider(storage: storage);
    await provider.loadItems();

    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GamesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LibraryPosterCard), findsNWidgets(2));
    expect(find.text('Playing'), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.filter_alt_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RPG'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('RPG Adventure'), findsOneWidget);
    expect(find.text('Shooter Arena'), findsNothing);
    expect(find.byType(LibraryPosterCard), findsOneWidget);

    provider.dispose();
  });

  testWidgets('the game grid fits a narrow phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final now = DateTime(2026, 10, 6);
    final storage = MockStorageService();
    await storage.saveGameItems([
      GameItem(
        id: 'game-rpg',
        title: 'A very long role playing game title',
        externalId: 0,
        platforms: const ['Nintendo Switch'],
        genres: const ['Role-playing'],
        status: GameStatus.playing,
        personalRating: 5,
        externalRating: 9.4,
        releaseDate: DateTime(2024, 5, 1),
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final provider = GameProvider(storage: storage);
    await provider.loadItems();

    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GamesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(LibraryPosterCard), findsOneWidget);

    provider.dispose();
  });

  testWidgets('status lives on the card and in the filter', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final now = DateTime(2026, 10, 6);
    final storage = MockStorageService();
    await storage.saveGameItems([
      GameItem(
        id: 'game-playing',
        title: 'Playing Game',
        externalId: 0,
        status: GameStatus.playing,
        createdAt: now,
        updatedAt: now,
      ),
      GameItem(
        id: 'game-completed',
        title: 'Completed Game',
        externalId: 0,
        status: GameStatus.completed,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final provider = GameProvider(storage: storage);
    await provider.loadItems();

    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GamesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LibraryPosterCard), findsNWidgets(2));
    expect(find.text('Playing'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.filter_alt_outlined));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CollectionFilterOptionChip, 'Completed'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Playing Game'), findsNothing);
    expect(find.text('Completed Game'), findsOneWidget);
    expect(find.byType(LibraryPosterCard), findsOneWidget);

    provider.dispose();
  });

  testWidgets('the header arrow hides the search controls', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final storage = MockStorageService();
    final provider = GameProvider(storage: storage);
    await provider.loadItems();

    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GamesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);

    provider.dispose();
  });
}
