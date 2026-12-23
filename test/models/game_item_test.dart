// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/game_item.dart';

void main() {
  final now = DateTime.utc(2026, 11, 18);

  GameItem item() => GameItem(
        id: 'game-1',
        title: 'The Last of Us',
        platforms: const ['PS5', 'PC'],
        externalId: 1234,
        coverUrl: 'https://example.org/cover.jpg',
        overview: 'A story about survival.',
        releaseDate: DateTime.utc(2013, 6, 14),
        genres: const ['Action', 'Adventure'],
        externalRating: 8.7,
        personalRating: 5,
        status: GameStatus.playing,
        notes: 'Second playthrough.',
        tags: const ['story'],
        createdAt: now,
        updatedAt: now,
      );

  group('GameItem', () {
    test('round-trips every persisted key', () {
      final json = item().toJson();
      final decoded = GameItem.fromJson(json);

      expect(decoded.id, 'game-1');
      expect(decoded.title, 'The Last of Us');
      expect(decoded.platforms, ['PS5', 'PC']);
      expect(decoded.externalId, 1234);
      expect(decoded.coverUrl, 'https://example.org/cover.jpg');
      expect(decoded.overview, 'A story about survival.');
      expect(decoded.releaseDate, DateTime.utc(2013, 6, 14));
      expect(decoded.genres, ['Action', 'Adventure']);
      expect(decoded.externalRating, 8.7);
      expect(decoded.personalRating, 5);
      expect(decoded.status, GameStatus.playing);
      expect(decoded.notes, 'Second playthrough.');
      expect(decoded.tags, ['story']);
      expect(decoded.isFavorite, isFalse);
      expect(decoded.isDeleted, isFalse);
    });

    test('tolerates unknown status and missing fields', () {
      final decoded = GameItem.fromJson(<String, dynamic>{
        'id': 'game-2',
        'title': 'Unknown status game',
        'status': 'beaten',
      });

      expect(decoded.status, GameStatus.planToPlay);
      expect(decoded.platforms, isEmpty);
      expect(decoded.externalId, 0);
      expect(decoded.notes, '');
    });

    test('copyWith clears nullable fields', () {
      final cleared = item().copyWith(
        coverUrl: null,
        overview: null,
        releaseDate: null,
        externalRating: null,
        personalRating: null,
        clearCoverUrl: true,
        clearOverview: true,
        clearReleaseDate: true,
        clearExternalRating: true,
        clearPersonalRating: true,
      );

      expect(cleared.coverUrl, isNull);
      expect(cleared.overview, isNull);
      expect(cleared.releaseDate, isNull);
      expect(cleared.externalRating, isNull);
      expect(cleared.personalRating, isNull);
      expect(cleared.title, 'The Last of Us');
      expect(cleared.platforms, ['PS5', 'PC']);
      expect(cleared.updatedAt.isAfter(item().updatedAt), isTrue);
    });

    test('isActive mirrors the playing status', () {
      expect(item().isActive, isTrue);
      expect(
        item().copyWith(status: GameStatus.completed).isActive,
        isFalse,
      );
    });
  });

  group('GamePlatformCatalog', () {
    test('covers the platforms the catalogue can return', () {
      const catalog = GamePlatformCatalog.platforms;
      for (final platform in ['PC', 'PS5', 'PS4', 'PS3', 'Switch', 'Wii']) {
        expect(catalog.contains(platform), isTrue, reason: platform);
      }
    });
  });
}
