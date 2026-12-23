// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/media_item.dart';

void main() {
  final now = DateTime.utc(2026, 10, 16);

  MediaItem build({
    int externalId = 1396,
    double? externalRating = 8.7,
  }) {
    return MediaItem(
      id: 'media-1',
      title: 'Breaking Bad',
      mediaType: MediaType.tv,
      externalId: externalId,
      externalRating: externalRating,
      genres: const ['Crime', 'Drama'],
      createdAt: now,
      updatedAt: now,
    );
  }

  group('MediaItem serialization', () {
    test('round-trips through the current JSON keys', () {
      final item = build();

      final json = item.toJson();
      final restored = MediaItem.fromJson(json);

      expect(json['externalId'], 1396);
      expect(json['externalRating'], 8.7);
      expect(restored.externalId, 1396);
      expect(restored.externalRating, 8.7);
    });

    test('never writes the legacy tmdb keys', () {
      final json = build().toJson();

      expect(json.containsKey('tmdbId'), isFalse);
      expect(json.containsKey('tmdbRating'), isFalse);
    });

    test('legacy documents keep their external identifier and rating', () {
      // Documents written before the rename only carry tmdbId / tmdbRating.
      final legacyJson = <String, dynamic>{
        'id': 'media-legacy',
        'title': 'The Wire',
        'mediaType': 'tv',
        'tmdbId': 1438,
        'tmdbRating': 9.3,
        'genres': <String>[],
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
      };

      final restored = MediaItem.fromJson(legacyJson);

      expect(restored.externalId, 1438);
      expect(restored.externalRating, 9.3);
    });

    test('a legacy rating stored as an integer decodes as a double', () {
      final legacyJson = <String, dynamic>{
        ...build().toJson(),
        'tmdbId': 1,
        'tmdbRating': 9,
      }..remove('externalId')..remove('externalRating');

      final restored = MediaItem.fromJson(legacyJson);

      expect(restored.externalId, 1);
      expect(restored.externalRating, 9.0);
    });

    test('the new key wins when both are present', () {
      final legacyJson = <String, dynamic>{
        ...build(externalId: 42, externalRating: 1.5).toJson(),
        'tmdbId': 7,
        'tmdbRating': 6.6,
      };

      final restored = MediaItem.fromJson(legacyJson);

      expect(restored.externalId, 42);
      expect(restored.externalRating, 1.5);
    });

    test('a missing identifier does not break the whole decode', () {
      final corrupt = <String, dynamic>{
        ...build().toJson(),
      }..remove('externalId')..remove('tmdbId');

      final restored = MediaItem.fromJson(corrupt);

      expect(restored.externalId, 0);
      expect(restored.title, 'Breaking Bad');
    });

    test('copyWith keeps and clears the rating', () {
      final item = build();

      expect(item.copyWith().externalRating, 8.7);
      expect(item.copyWith(externalId: 99).externalId, 99);
      expect(item.copyWith(clearExternalRating: true).externalRating, isNull);
      expect(
        item.copyWith(externalRating: 5.0).externalRating,
        5.0,
      );
    });

    test('unknown mediaType and status fall back to defaults', () {
      final json = <String, dynamic>{
        ...build().toJson(),
        'mediaType': 'not-a-type',
        'status': 'not-a-status',
      };

      final restored = MediaItem.fromJson(json);

      expect(restored.mediaType, MediaType.movie);
      expect(restored.status, MediaStatus.planToWatch);
    });
  });
}
