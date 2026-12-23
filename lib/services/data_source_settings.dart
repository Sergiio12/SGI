// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

enum MediaApiSource { builtIn, tmdb }

enum GamesApiSource { cheapShark, rawg }

enum BooksApiSource { openLibrary, googleBooks }

enum PlacesApiSource { nominatim, googlePlaces }

enum PhotosApiSource { wikimedia, googleCustomSearch }

class DataSourceConfig {
  const DataSourceConfig({
    this.media = MediaApiSource.builtIn,
    this.games = GamesApiSource.cheapShark,
    this.books = BooksApiSource.openLibrary,
    this.places = PlacesApiSource.nominatim,
    this.photos = defaultPhotos,
    this.tmdbApiKey = '',
    this.rawgApiKey = '',
    this.googleBooksApiKey = '',
    this.googlePlacesApiKey = '',
    this.googleSearchApiKey = '',
    this.googleSearchEngineId = '',
  });

  /// No API key is compiled into the app: each user supplies their own keys in
  /// Settings when a provider needs one.
  static const PhotosApiSource defaultPhotos = PhotosApiSource.wikimedia;

  final MediaApiSource media;
  final GamesApiSource games;
  final BooksApiSource books;
  final PlacesApiSource places;
  final PhotosApiSource photos;
  final String tmdbApiKey;
  final String rawgApiKey;
  final String googleBooksApiKey;
  final String googlePlacesApiKey;
  final String googleSearchApiKey;
  final String googleSearchEngineId;

  /// Without these credentials the service falls back to the free source.
  bool get hasMissingCredentials =>
      (media == MediaApiSource.tmdb && tmdbApiKey.isEmpty) ||
      (games == GamesApiSource.rawg && rawgApiKey.isEmpty) ||
      (places == PlacesApiSource.googlePlaces && googlePlacesApiKey.isEmpty) ||
      (photos == PhotosApiSource.googleCustomSearch &&
          (googleSearchApiKey.isEmpty || googleSearchEngineId.isEmpty));

  DataSourceConfig copyWith({
    MediaApiSource? media,
    GamesApiSource? games,
    BooksApiSource? books,
    PlacesApiSource? places,
    PhotosApiSource? photos,
    String? tmdbApiKey,
    String? rawgApiKey,
    String? googleBooksApiKey,
    String? googlePlacesApiKey,
    String? googleSearchApiKey,
    String? googleSearchEngineId,
  }) => DataSourceConfig(
    media: media ?? this.media,
    games: games ?? this.games,
    books: books ?? this.books,
    places: places ?? this.places,
    photos: photos ?? this.photos,
    tmdbApiKey: tmdbApiKey ?? this.tmdbApiKey,
    rawgApiKey: rawgApiKey ?? this.rawgApiKey,
    googleBooksApiKey: googleBooksApiKey ?? this.googleBooksApiKey,
    googlePlacesApiKey: googlePlacesApiKey ?? this.googlePlacesApiKey,
    googleSearchApiKey: googleSearchApiKey ?? this.googleSearchApiKey,
    googleSearchEngineId: googleSearchEngineId ?? this.googleSearchEngineId,
  );

  static MediaApiSource mediaFromString(String? value) =>
      MediaApiSource.values.asNameMap()[value] ?? MediaApiSource.builtIn;

  static GamesApiSource gamesFromString(String? value) =>
      GamesApiSource.values.asNameMap()[value] ?? GamesApiSource.cheapShark;

  static BooksApiSource booksFromString(String? value) =>
      BooksApiSource.values.asNameMap()[value] ?? BooksApiSource.openLibrary;

  static PlacesApiSource placesFromString(String? value) =>
      PlacesApiSource.values.asNameMap()[value] ?? PlacesApiSource.nominatim;

  static PhotosApiSource photosFromString(String? value) =>
      PhotosApiSource.values.asNameMap()[value] ?? defaultPhotos;

  /// API keys are pasted by the user; trim accidental whitespace and keep the
  /// persisted value bounded.
  static String sanitizeKey(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.length <= 512 ? trimmed : trimmed.substring(0, 512);
  }
}

/// Runtime copy consumed by the network services. SettingsProvider updates it
/// after loading a profile and after every change.
class DataSources {
  const DataSources._();

  static DataSourceConfig current = const DataSourceConfig();

  static void apply(DataSourceConfig value) => current = value;

  static void reset() => current = const DataSourceConfig();
}

/// Compile-time defaults stay available to the settings screen and tests.
const DataSourceConfig defaultDataSourceConfig = DataSourceConfig();

/// Kept reachable from tests without exporting the mutable static directly.
@visibleForTesting
DataSourceConfig get currentDataSourceConfig => DataSources.current;
