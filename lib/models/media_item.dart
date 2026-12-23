// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum MediaType { movie, tv }

enum MediaStatus { watching, completed, planToWatch, onHold, dropped }

class MediaItem extends BrainItem {
  final String title;
  final MediaType mediaType;

  /// Identifier of the item in the external catalogue it came from (TVmaze for
  /// series, IMDb for movies). Named after the *source*, not after a
  /// specific provider: earlier builds stored this as `tmdbId` and that JSON
  /// key is still accepted when reading. SGI does not call TMDB.
  final int externalId;
  final String? imdbId;
  final String? posterUrl;
  final String? backdropUrl;
  final String? overview;
  final DateTime? releaseDate;
  final List<String> genres;

  /// Rating in the external catalogue (0-10 scale). Legacy JSON key:
  /// `tmdbRating`.
  final double? externalRating;
  final int? personalRating;
  final MediaStatus status;
  final String notes;
  final int? seasonCount;
  final int? episodeCount;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  MediaItem({
    required super.id,
    required this.title,
    required this.mediaType,
    required this.externalId,
    this.imdbId,
    this.posterUrl,
    this.backdropUrl,
    this.overview,
    this.releaseDate,
    this.genres = const [],
    this.externalRating,
    this.personalRating,
    this.status = MediaStatus.planToWatch,
    this.notes = '',
    this.seasonCount,
    this.episodeCount,
    this.startedAt,
    this.finishedAt,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  bool get isActive => status == MediaStatus.watching;

  MediaItem copyWith({
    String? title,
    MediaType? mediaType,
    int? externalId,
    String? imdbId,
    String? posterUrl,
    String? backdropUrl,
    String? overview,
    DateTime? releaseDate,
    List<String>? genres,
    double? externalRating,
    int? personalRating,
    MediaStatus? status,
    String? notes,
    int? seasonCount,
    int? episodeCount,
    DateTime? startedAt,
    DateTime? finishedAt,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
    bool clearPosterUrl = false,
    bool clearBackdropUrl = false,
    bool clearOverview = false,
    bool clearReleaseDate = false,
    bool clearExternalRating = false,
    bool clearPersonalRating = false,
    bool clearSeasonCount = false,
    bool clearEpisodeCount = false,
    bool clearStartedAt = false,
    bool clearFinishedAt = false,
  }) {
    return MediaItem(
      id: id,
      title: title ?? this.title,
      mediaType: mediaType ?? this.mediaType,
      externalId: externalId ?? this.externalId,
      imdbId: imdbId ?? this.imdbId,
      posterUrl: clearPosterUrl ? null : (posterUrl ?? this.posterUrl),
      backdropUrl: clearBackdropUrl ? null : (backdropUrl ?? this.backdropUrl),
      overview: clearOverview ? null : (overview ?? this.overview),
      releaseDate: clearReleaseDate ? null : (releaseDate ?? this.releaseDate),
      genres: genres ?? this.genres,
      externalRating: clearExternalRating ? null : (externalRating ?? this.externalRating),
      personalRating: clearPersonalRating ? null : (personalRating ?? this.personalRating),
      status: status ?? this.status,
      notes: notes ?? this.notes,
      seasonCount: clearSeasonCount ? null : (seasonCount ?? this.seasonCount),
      episodeCount: clearEpisodeCount ? null : (episodeCount ?? this.episodeCount),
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
        'mediaType': mediaType.name,
        'externalId': externalId,
        'imdbId': imdbId,
        'posterUrl': posterUrl,
        'backdropUrl': backdropUrl,
        'overview': overview,
        'releaseDate': releaseDate?.toIso8601String(),
        'genres': genres,
        'externalRating': externalRating,
        'personalRating': personalRating,
        'status': status.name,
        'notes': notes,
        'seasonCount': seasonCount,
        'episodeCount': episodeCount,
        'startedAt': startedAt?.toIso8601String(),
        'finishedAt': finishedAt?.toIso8601String(),
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        id: json['id'],
        title: json['title'],
        mediaType: _mediaTypeFromJson(json['mediaType']),
        // Documents written by earlier versions still use the legacy
        // `tmdbId` / `tmdbRating` keys, so both are accepted here while
        // `toJson` only writes the new ones. See docs/ARCHITECTURE.md.
        externalId: _readExternalId(json),
        imdbId: json['imdbId'],
        posterUrl: json['posterUrl'],
        backdropUrl: json['backdropUrl'],
        overview: json['overview'],
        releaseDate: json['releaseDate'] != null ? DateTime.parse(json['releaseDate']) : null,
        genres: List<String>.from(json['genres'] ?? []),
        externalRating:
            _readRating(json, 'externalRating') ?? _readRating(json, 'tmdbRating'),
        personalRating: json['personalRating'],
        status: _mediaStatusFromJson(json['status']),
        notes: json['notes'] ?? '',
        seasonCount: json['seasonCount'],
        episodeCount: json['episodeCount'],
        startedAt: json['startedAt'] != null ? DateTime.parse(json['startedAt']) : null,
        finishedAt: json['finishedAt'] != null ? DateTime.parse(json['finishedAt']) : null,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

MediaType _mediaTypeFromJson(Object? value) {
  if (value is String) {
    for (final s in MediaType.values) {
      if (s.name == value) return s;
    }
  }
  return MediaType.movie;
}

MediaStatus _mediaStatusFromJson(Object? value) {
  if (value is String) {
    for (final s in MediaStatus.values) {
      if (s.name == value) return s;
    }
  }
  return MediaStatus.planToWatch;
}

/// Reads the external service identifier, preferring the current key and
/// falling back to the legacy `tmdbId` one so old documents keep loading.
///
/// A document written before the rename always carried a value, so a missing
/// identifier means corrupt data rather than a legacy record: 0 keeps the item
/// usable instead of throwing while decoding the whole storage.
int _readExternalId(Map<String, dynamic> json) {
  final value = json['externalId'] ?? json['tmdbId'];
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

double? _readRating(Map<String, dynamic> json, String key) {
  return jsonDouble(json[key]);
}
