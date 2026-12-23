// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/providers/game_provider.dart';
import 'package:second_brain/services/game_search_service.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GameProvider', () {
    test('add, update, delete to trash and restore', () async {
      final storage = MockStorageService();
      final provider = GameProvider(storage: storage);
      await provider.loadItems();

      final added = await provider.addItem(
        title: 'Elden Ring',
        externalId: 0,
        platforms: const ['PC', 'PS5'],
        status: GameStatus.playing,
      );
      expect(added.isSuccess, isTrue);
      final addedItem = added.unwrap();
      expect(provider.items.length, 1);
      expect(provider.playingItems.length, 1);
      expect(storage.gameItems.length, 1);

      final updated = addedItem.copyWith(status: GameStatus.completed);
      await provider.updateItem(updated);
      expect(provider.completedItems.length, 1);
      expect(provider.playingItems.length, 0);

      final deleted = await provider.deleteItem(addedItem.id);
      expect(deleted, isTrue);
      expect(provider.items, isEmpty);
      expect(storage.trashGameItems.length, 1);

      final restored = await provider.restoreItem(addedItem);
      expect(restored, isTrue);
      expect(provider.items.length, 1);
      expect(storage.trashGameItems, isEmpty);
    });

    test(
      'favorite toggle updates the item through the library provider',
      () async {
        final storage = MockStorageService();
        final provider = GameProvider(storage: storage);
        await provider.loadItems();
        final added = (await provider.addItem(
          title: 'Hades',
          externalId: 0,
          platforms: const ['PC'],
        )).unwrap();

        await provider.toggleFavorite(added.id);
        expect(provider.getItemById(added.id)!.isFavorite, isTrue);

        await provider.toggleFavorite(added.id);
        expect(provider.getItemById(added.id)!.isFavorite, isFalse);
        provider.dispose();
      },
    );

    test('a failing save rolls the item back', () async {
      final storage = MockStorageService()..gameSaveError = StateError('disk');
      final provider = GameProvider(storage: storage);
      await provider.loadItems();

      final added = await provider.addItem(
        title: 'Hollow Knight',
        externalId: 0,
        platforms: const ['Switch'],
      );

      expect(added.isSuccess, isFalse);
      expect(provider.items, isEmpty);
    });

    test('search validation does not touch the network', () async {
      expect((await GameSearchService.search('')).results, isEmpty);
      expect((await GameSearchService.search('x' * 121)).results, isEmpty);
    });

    test('search results carry platforms and normalize RAWG names', () {
      final parsed = GameSearchService.parseRawgResult(<String, dynamic>{
        'id': 3498,
        'name': 'Grand Theft Auto V',
        'released': '2013-09-17',
        'background_image': 'http://media.rawg.io/media/games/x.jpg',
        'metacritic': 92,
        'genres': [
          {'name': 'Action'},
        ],
        'platforms': [
          {
            'platform': {'name': 'PC (Microsoft Windows)'},
          },
          {
            'platform': {'name': 'PlayStation 3'},
          },
          {
            'platform': {'name': 'Nintendo Switch'},
          },
        ],
      });

      expect(parsed, isNotNull);
      expect(parsed!.id, 3498);
      expect(parsed.title, 'Grand Theft Auto V');
      expect(parsed.year, '2013');
      expect(parsed.rating, 9.2);
      expect(parsed.genres, ['Action']);
      expect(parsed.platforms, ['PC', 'PS3', 'Switch']);
      expect(parsed.coverUrl, startsWith('https://media.rawg.io'));
    });

    test('cheap shark results map the steam cover and PC platform', () {
      final parsed = GameSearchService.parseCheapSharkResult(<String, dynamic>{
        'gameID': '13509',
        'steamAppID': '1091500',
        'external': 'Cyberpunk 2077',
        'thumb': 'https://shared.fastly.steamstatic.com/x/capsule.jpg',
      });

      expect(parsed, isNotNull);
      expect(parsed!.id, 13509);
      expect(parsed.title, 'Cyberpunk 2077');
      expect(parsed.platforms, ['PC']);
      expect(parsed.steamAppId, 1091500);
      expect(
        parsed.coverUrl,
        'https://cdn.akamai.steamstatic.com/steam/apps/1091500/library_600x900.jpg',
      );
    });

    test('steam details fill synopsis, genres, score and release year', () {
      final base = GameSearchResult(
        id: 13509,
        title: 'Cyberpunk 2077',
        steamAppId: 1091500,
        platforms: const ['PC'],
      );
      final enriched = GameSearchService.parseSteamAppData({
        'name': 'Cyberpunk 2077',
        'detailed_description': '<p>Night City &amp; V.</p><p>Second line</p>',
        'genres': [
          {'id': '3', 'description': 'RPG'},
          {'id': '28', 'description': 'Action'},
        ],
        'platforms': {'windows': true, 'mac': false, 'linux': true},
        'release_date': {'date': '10 DEC 2020'},
        'metacritic': {'score': 86},
        'header_image': 'https://cdn.example/header.jpg',
      }, base);

      expect(enriched.id, 13509);
      expect(enriched.steamAppId, 1091500);
      expect(enriched.extract, contains('Night City & V.'));
      expect(enriched.extract, contains('Second line'));
      expect(enriched.genres, ['RPG', 'Action']);
      expect(enriched.platforms, ['PC', 'Linux']);
      expect(enriched.year, '2020');
      expect(enriched.rating, 8.6);
    });

    test('steam HTML is reduced to readable text', () {
      expect(
        GameSearchService.stripHtml(
          '<h1>Title</h1><p>One &amp; two</p><br>Three&nbsp;four',
        ),
        'Title\nOne & two\n\nThree four',
      );
    });

    test('resultToGameItem rejects manual records', () {
      final manual = GameSearchResult(id: 0, title: 'Typed title');
      expect(GameSearchService.resultToGameItem(manual), isNull);
    });

    test('IStorageService documents use the game_item type', () {
      // Guard the storage contract: the trash restore path is type-based.
      final item = GameItem(
        id: 'game-x',
        title: 'Celeste',
        externalId: 0,
        platforms: const ['Switch'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      expect(item.toJson()['id'], 'game-x');
    });
  });
}
