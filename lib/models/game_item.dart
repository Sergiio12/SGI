// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum GameStatus { playing, completed, planToPlay, onHold, dropped }

/// Canonical platform labels shown to the user. External catalogue names are
/// normalized to these via the search service, so a game bought in one store
/// and one imported from RAWG read the same.
class GamePlatformCatalog {
  const GamePlatformCatalog._();

  static const List<String> platforms = <String>[
    'PC',
    'Mac',
    'Linux',
    'Steam Deck',
    'Android',
    'iOS',
    'PS5',
    'PS4',
    'PS3',
    'PS2',
    'PS1',
    'PSP',
    'PS Vita',
    'Xbox Series',
    'Xbox One',
    'Xbox 360',
    'Switch',
    'Wii U',
    'Wii',
    'GameCube',
    'N64',
    'Nintendo DS',
    'Game Boy',
    'Arcade',
  ];
}

class GameItem extends BrainItem {
  final String title;
  final List<String> platforms;

  /// Identifier of the item in the external catalogue it came from
  /// (CheapShark or RAWG). 0 for a manually registered game.
  final int externalId;
  final String? coverUrl;
  final String? overview;
  final DateTime? releaseDate;
  final List<String> genres;

  /// Rating in the external catalogue (0-10 scale).
  final double? externalRating;
  final int? personalRating;
  final GameStatus status;
  final String notes;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  GameItem({
    required super.id,
    required this.title,
    this.platforms = const [],
    required this.externalId,
    this.coverUrl,
    this.overview,
    this.releaseDate,
    this.genres = const [],
    this.externalRating,
    this.personalRating,
    this.status = GameStatus.planToPlay,
    this.notes = '',
    this.startedAt,
    this.finishedAt,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  bool get isActive => status == GameStatus.playing;

  GameItem copyWith({
    String? title,
    List<String>? platforms,
    int? externalId,
    String? coverUrl,
    String? overview,
    DateTime? releaseDate,
    List<String>? genres,
    double? externalRating,
    int? personalRating,
    GameStatus? status,
    String? notes,
    DateTime? startedAt,
    DateTime? finishedAt,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
    bool clearCoverUrl = false,
    bool clearOverview = false,
    bool clearReleaseDate = false,
    bool clearExternalRating = false,
    bool clearPersonalRating = false,
    bool clearStartedAt = false,
    bool clearFinishedAt = false,
  }) {
    return GameItem(
      id: id,
      title: title ?? this.title,
      platforms: platforms ?? this.platforms,
      externalId: externalId ?? this.externalId,
      coverUrl: clearCoverUrl ? null : (coverUrl ?? this.coverUrl),
      overview: clearOverview ? null : (overview ?? this.overview),
      releaseDate: clearReleaseDate ? null : (releaseDate ?? this.releaseDate),
      genres: genres ?? this.genres,
      externalRating: clearExternalRating ? null : (externalRating ?? this.externalRating),
      personalRating: clearPersonalRating ? null : (personalRating ?? this.personalRating),
      status: status ?? this.status,
      notes: notes ?? this.notes,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      finishedAt: clearFinishedAt ? null : (finishedAt ?? this.finishedAt),
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'platforms': platforms,
        'externalId': externalId,
        'coverUrl': coverUrl,
        'overview': overview,
        'releaseDate': releaseDate?.toIso8601String(),
        'genres': genres,
        'externalRating': externalRating,
        'personalRating': personalRating,
        'status': status.name,
        'notes': notes,
        'startedAt': startedAt?.toIso8601String(),
        'finishedAt': finishedAt?.toIso8601String(),
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory GameItem.fromJson(Map<String, dynamic> json) => GameItem(
        id: json['id'],
        title: json['title'],
        platforms: List<String>.from(json['platforms'] ?? []),
        externalId: _readExternalId(json['externalId']),
        coverUrl: json['coverUrl'],
        overview: json['overview'],
        releaseDate: json['releaseDate'] != null
            ? DateTime.tryParse(json['releaseDate'])
            : null,
        genres: List<String>.from(json['genres'] ?? []),
        externalRating: jsonDouble(json['externalRating']),
        personalRating: json['personalRating'],
        status: _gameStatusFromJson(json['status']),
        notes: json['notes'] ?? '',
        startedAt: json['startedAt'] != null
            ? DateTime.tryParse(json['startedAt'])
            : null,
        finishedAt: json['finishedAt'] != null
            ? DateTime.tryParse(json['finishedAt'])
            : null,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'])
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'])
            : DateTime.now(),
      );

  static int _readExternalId(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  static GameStatus _gameStatusFromJson(Object? value) {
    if (value is String) {
      for (final s in GameStatus.values) {
        if (s.name == value) return s;
      }
    }
    return GameStatus.planToPlay;
  }
}
