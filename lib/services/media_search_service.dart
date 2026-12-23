// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

import '../models/media_item.dart';
import '../utils/image_url_safety.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/search_ranking.dart';
import 'data_source_settings.dart';
import 'network/sgi_http.dart';

class MediaSearchResult {
  final int id;
  final String title;
  String? posterUrl;
  String? backdropUrl;
  final String? extract;
  final String? year;
  final double? rating;
  final List<String> genres;
  final String mediaType;
  final String? imdbId;
  final int? seasonCount;
  final int? episodeCount;

  MediaSearchResult({
    required this.id,
    required this.title,
    this.posterUrl,
    this.backdropUrl,
    this.extract,
    this.year,
    this.rating,
    this.genres = const [],
    this.mediaType = 'tv',
    this.imdbId,
    this.seasonCount,
    this.episodeCount,
  });

  /// A record typed by the user, with no catalogue identity.
  bool get isManual => id == 0 && (imdbId ?? '').isEmpty;

  MediaSearchResult copyWith({
    int? id,
    String? title,
    String? posterUrl,
    String? backdropUrl,
    String? extract,
    String? year,
    double? rating,
    List<String>? genres,
    String? mediaType,
    String? imdbId,
    int? seasonCount,
    int? episodeCount,
  }) {
    return MediaSearchResult(
      id: id ?? this.id,
      title: title ?? this.title,
      posterUrl: posterUrl ?? this.posterUrl,
      backdropUrl: backdropUrl ?? this.backdropUrl,
      extract: extract ?? this.extract,
      year: year ?? this.year,
      rating: rating ?? this.rating,
      genres: genres ?? this.genres,
      mediaType: mediaType ?? this.mediaType,
      imdbId: imdbId ?? this.imdbId,
      seasonCount: seasonCount ?? this.seasonCount,
      episodeCount: episodeCount ?? this.episodeCount,
    );
  }
}

class MediaSearchResponse {
  final List<MediaSearchResult> results;

  /// True when the request did not complete (offline, timeout, HTTP error), so
  /// the form can offer manual entry instead of showing an empty catalogue.
  final bool failed;

  MediaSearchResponse({required this.results, this.failed = false});
}

class MediaSearchService {
  static const int _maxQueryLength = 120;
  static const Duration _timeout = Duration(seconds: 15);

  /// TVmaze holds the series catalogue; the movies come from IMDb's
  /// suggestion endpoint (Apple retired movies from the iTunes Search
  /// catalogue: every `media=movie` query answers with zero results).
  /// TMDB replaces both when the user selects it and provides a key.
  static Future<MediaSearchResponse> search(
    String query, {
    MediaType? mediaType,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed.length > _maxQueryLength) {
      return MediaSearchResponse(results: []);
    }
    if (DataSources.current.media == MediaApiSource.tmdb &&
        DataSources.current.tmdbApiKey.isNotEmpty) {
      return _searchTmdb(trimmed, mediaType ?? MediaType.tv);
    }
    if (mediaType == MediaType.movie) {
      final imdb = await _searchImdb(trimmed, series: false);
      if (imdb.results.isNotEmpty) return imdb;
      // IMDb's suggestion endpoint is unofficial; TVmaze also indexes films.
      // If IMDb is unavailable or has no match, try the free catalogue before
      // giving up and offering manual entry.
      final shows = await _searchShows(trimmed);
      final movies = shows.results
          .where((result) => result.mediaType == 'movie')
          .toList();
      if (movies.isNotEmpty) {
        return MediaSearchResponse(results: movies);
      }
      return MediaSearchResponse(
        results: const [],
        failed: imdb.failed || shows.failed,
      );
    }
    // TVmaze is English-first: a Spanish title such as "El juego del calamar"
    // returns nothing even though the show exists. IMDb matches localized
    // titles, so it backs the series search when TVmaze has no answer.
    final shows = await _searchShows(trimmed);
    if (shows.results.isNotEmpty) return shows;
    final fallback = await _searchImdb(trimmed, series: true);
    if (fallback.results.isNotEmpty) return fallback;
    return MediaSearchResponse(
      results: const [],
      failed: shows.failed || fallback.failed,
    );
  }

  static String get _tmdbLanguage =>
      currentLanguageCode() == 'en' ? 'en-US' : 'es-ES';

  static Future<MediaSearchResponse> _searchTmdb(
    String trimmed,
    MediaType mediaType,
  ) async {
    final isMovie = mediaType == MediaType.movie;
    try {
      final uri = Uri.https(
        'api.themoviedb.org',
        isMovie ? '/3/search/movie' : '/3/search/tv',
        <String, String>{
          'api_key': DataSources.current.tmdbApiKey,
          'query': trimmed,
          'language': _tmdbLanguage,
          'include_adult': 'false',
          'page': '1',
        },
      );
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! Map<String, dynamic>) {
        return MediaSearchResponse(results: [], failed: true);
      }
      final items = (data['results'] as List?) ?? const [];
      final type = isMovie ? 'movie' : 'tv';
      final results = <MediaSearchResult>[];
      for (final item in items.whereType<Map<String, dynamic>>()) {
        final result = parseTmdbResult(item, type);
        if (result != null) results.add(result);
      }
      return MediaSearchResponse(results: _prepareResults(trimmed, results));
    } catch (e, st) {
      logError('MediaSearchService._searchTmdb', e, st);
    }
    return MediaSearchResponse(results: [], failed: true);
  }

  @visibleForTesting
  static MediaSearchResult? parseTmdbResult(
    Map<String, dynamic> item,
    String mediaType,
  ) {
    try {
      final id = (item['id'] as num?)?.toInt();
      final rawTitle = mediaType == 'movie' ? item['title'] : item['name'];
      final title = rawTitle is String ? rawTitle : null;
      if (id == null || title == null || title.isEmpty) return null;

      final genreMap = mediaType == 'movie' ? _tmdbMovieGenres : _tmdbTvGenres;
      final genreIds =
          (item['genre_ids'] as List?)?.whereType<num>().map(
            (value) => value.toInt(),
          ) ??
          const <int>[];
      final genres = <String>[];
      for (final genreId in genreIds) {
        final genre = genreMap[genreId];
        if (genre != null && !genres.contains(genre)) genres.add(genre);
      }

      final date = mediaType == 'movie'
          ? item['release_date'] as String?
          : item['first_air_date'] as String?;

      return MediaSearchResult(
        id: id,
        title: title,
        posterUrl: _tmdbImage(item['poster_path'] as String?, 'w500'),
        backdropUrl: _tmdbImage(item['backdrop_path'] as String?, 'w780'),
        extract: (item['overview'] as String?)?.trim(),
        year: _yearFromDate(date),
        rating: (item['vote_average'] as num?)?.toDouble(),
        genres: genres,
        mediaType: mediaType,
      );
    } catch (e, st) {
      logError('MediaSearchService.parseTmdbResult', e, st);
    }
    return null;
  }

  static String? _tmdbImage(String? path, String size) {
    if (path == null || path.isEmpty || !path.startsWith('/')) return null;
    // The host literal already forces https; the check keeps that guarantee
    // explicit so a future change to the prefix cannot store a plaintext URL.
    return httpsImageUrl('https://image.tmdb.org/t/p/$size$path');
  }

  static String? _yearFromDate(String? date) {
    if (date == null || date.length < 4) return null;
    final year = int.tryParse(date.substring(0, 4));
    if (year == null || year <= 1800 || year >= 2200) return null;
    return date.substring(0, 4);
  }

  static const Map<int, String> _tmdbMovieGenres = {
    28: 'Action',
    12: 'Adventure',
    16: 'Animation',
    35: 'Comedy',
    80: 'Crime',
    99: 'Documentary',
    18: 'Drama',
    10751: 'Family',
    14: 'Fantasy',
    36: 'History',
    27: 'Horror',
    10402: 'Music',
    9648: 'Mystery',
    10749: 'Romance',
    878: 'Science Fiction',
    10770: 'TV Movie',
    53: 'Thriller',
    10752: 'War',
    37: 'Western',
  };

  static const Map<int, String> _tmdbTvGenres = {
    10759: 'Action & Adventure',
    16: 'Animation',
    35: 'Comedy',
    80: 'Crime',
    99: 'Documentary',
    18: 'Drama',
    10751: 'Family',
    10762: 'Kids',
    9648: 'Mystery',
    10763: 'News',
    10764: 'Reality',
    10765: 'Sci-Fi & Fantasy',
    10766: 'Soap',
    10767: 'Talk',
    10768: 'War & Politics',
    37: 'Western',
  };

  static Future<MediaSearchResponse> _searchImdb(
    String trimmed, {
    required bool series,
  }) async {
    try {
      // IMDb answers a title with every match: title, year, poster and the
      // IMDb id. A slash would break the path, so it becomes a space.
      final term = trimmed.replaceAll('/', ' ');
      final uri = Uri.https('v2.sg.media-imdb.com', '/suggestion/x/$term.json');
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! Map<String, dynamic>) {
        return MediaSearchResponse(results: [], failed: true);
      }
      final items = (data['d'] as List?) ?? const [];
      final results = <MediaSearchResult>[];
      for (final item in items.whereType<Map<String, dynamic>>()) {
        final result = parseImdbSuggestion(item, series: series);
        if (result != null) results.add(result);
      }
      return MediaSearchResponse(results: _prepareResults(trimmed, results));
    } catch (e, st) {
      logError('MediaSearchService._searchImdb', e, st);
    }
    return MediaSearchResponse(results: [], failed: true);
  }

  @visibleForTesting
  static MediaSearchResult? parseImdbSuggestion(
    Map<String, dynamic> item, {
    bool series = false,
  }) {
    try {
      final id = item['id'] as String?;
      final title = item['l'] as String?;
      if (id == null ||
          !id.startsWith('tt') ||
          title == null ||
          title.isEmpty) {
        return null;
      }
      // The suggestion endpoint mixes films, series and people. Keep only the
      // catalogue the caller asked for.
      final type = item['q'] as String?;
      if (series) {
        if (type == null || !type.toLowerCase().contains('series')) {
          return null;
        }
      } else if (type != null && type != 'feature' && type != 'TV movie') {
        return null;
      }
      final year = (item['y'] as num?)?.toInt();
      final image = item['i'] as Map<String, dynamic>?;
      return MediaSearchResult(
        id: 0,
        title: title,
        posterUrl: httpsImageUrl(image?['imageUrl'] as String?),
        year: year != null ? '$year' : null,
        mediaType: series ? 'tv' : 'movie',
        imdbId: id,
      );
    } catch (e, st) {
      logError('MediaSearchService.parseImdbSuggestion', e, st);
    }
    return null;
  }

  static Future<MediaSearchResponse> _searchShows(String trimmed) async {
    try {
      final uri = Uri.https('api.tvmaze.com', '/search/shows', <String, String>{
        'q': trimmed,
      });
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! List) {
        return MediaSearchResponse(results: [], failed: true);
      }
      final results = <MediaSearchResult>[];

      for (final item in data.whereType<Map<String, dynamic>>()) {
        final result = _resultToMediaResult(item);
        if (result != null) results.add(result);
      }
      return MediaSearchResponse(results: _prepareResults(trimmed, results));
    } catch (e, st) {
      logError('MediaSearchService._searchShows', e, st);
    }
    return MediaSearchResponse(results: [], failed: true);
  }

  /// De-duplicates by catalogue identity and puts the closest title first.
  static List<MediaSearchResult> _prepareResults(
    String query,
    Iterable<MediaSearchResult> results,
  ) {
    final unique = dedupeSearchResults(
      results,
      identityOf: (result) =>
          '${normalizeSearchText(result.title)}|'
          '${result.year ?? ''}|'
          '${result.mediaType}',
    );
    return rankSearchResults(unique, query: query, titleOf: (r) => r.title);
  }

  static MediaSearchResult? _resultToMediaResult(Map<String, dynamic> item) {
    final show = item['show'];
    return show is Map<String, dynamic> ? parseTvmazeShow(show) : null;
  }

  /// TVmaze returns the same show shape from search, lookup and the show
  /// endpoint. The original image is used instead of the 210 px thumbnail so
  /// the saved cover is sharp on detail screens.
  @visibleForTesting
  static MediaSearchResult? parseTvmazeShow(Map<String, dynamic> show) {
    try {
      final id = show['id'];
      final name = show['name'] as String?;
      if (id is! int || name == null || name.isEmpty) return null;

      final type = (show['type'] as String? ?? '').toLowerCase();
      final image = show['image'] as Map<String, dynamic>?;
      final poster =
          image?['original'] as String? ?? image?['medium'] as String?;
      final bg = image?['original'] as String?;
      final summary = show['summary'] as String?;
      final clean = summary?.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      final premiered = show['premiered'] as String?;
      final ratingData = show['rating'] as Map<String, dynamic>?;
      final rating = (ratingData?['average'] as num?)?.toDouble();
      final genres = (show['genres'] as List?)?.cast<String>() ?? <String>[];
      final externals = show['externals'] as Map<String, dynamic>?;
      final imdbId = externals?['imdb'] as String?;
      final embedded = show['_embedded'];
      final seasons = embedded is Map ? embedded['seasons'] : null;
      final episodes = embedded is Map ? embedded['episodes'] : null;

      final isMovieType = type.contains('movie') || type.contains('film');

      return MediaSearchResult(
        id: id,
        title: name,
        posterUrl: httpsImageUrl(poster),
        backdropUrl: httpsImageUrl(bg),
        extract: clean == null || clean.isEmpty ? null : clean,
        year: _yearFromDate(premiered),
        rating: rating,
        genres: genres,
        mediaType: isMovieType ? 'movie' : 'tv',
        imdbId: imdbId,
        seasonCount: seasons is List && seasons.isNotEmpty
            ? seasons.length
            : null,
        episodeCount: episodes is List && episodes.isNotEmpty
            ? episodes.length
            : null,
      );
    } catch (e, st) {
      logError('MediaSearchService.parseTvmazeShow', e, st);
    }
    return null;
  }

  /// Fills the fields the search endpoints omit. TVmaze seasons/episodes and
  /// TMDB external ids only come from the detail endpoint, so they are read
  /// once after the user selects a result.
  static Future<MediaSearchResult> enrich(MediaSearchResult result) async {
    if (result.isManual) return result;
    if (DataSources.current.media == MediaApiSource.tmdb &&
        DataSources.current.tmdbApiKey.isNotEmpty) {
      return _enrichTmdb(result);
    }
    if (result.mediaType == 'tv') {
      if (result.id > 0) return _enrichTvmaze(result, result.id);
      final imdbId = result.imdbId;
      if (imdbId != null && imdbId.isNotEmpty) {
        return _enrichTvmazeByImdb(result, imdbId);
      }
    }
    return result;
  }

  static Future<MediaSearchResult> _enrichTvmaze(
    MediaSearchResult base,
    int showId,
  ) async {
    try {
      final uri = Uri.parse(
        'https://api.tvmaze.com/shows/$showId'
        '?embed[]=seasons&embed[]=episodes',
      );
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! Map<String, dynamic>) return base;
      final parsed = parseTvmazeShow(data);
      if (parsed == null) return base;
      return base.copyWith(
        id: parsed.id,
        title: parsed.title,
        posterUrl: parsed.posterUrl,
        backdropUrl: parsed.backdropUrl,
        extract: parsed.extract,
        year: parsed.year,
        rating: parsed.rating,
        genres: parsed.genres,
        mediaType: parsed.mediaType,
        imdbId: parsed.imdbId,
        seasonCount: parsed.seasonCount,
        episodeCount: parsed.episodeCount,
      );
    } catch (e, st) {
      logError('MediaSearchService._enrichTvmaze', e, st);
      return base;
    }
  }

  static Future<MediaSearchResult> _enrichTvmazeByImdb(
    MediaSearchResult base,
    String imdbId,
  ) async {
    try {
      final uri = Uri.https('api.tvmaze.com', '/lookup/shows', {
        'imdb': imdbId,
      });
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      final showId = data is Map ? data['id'] : null;
      if (showId is! int) return base;
      return await _enrichTvmaze(base, showId);
    } catch (e, st) {
      logError('MediaSearchService._enrichTvmazeByImdb', e, st);
      return base;
    }
  }

  static Future<MediaSearchResult> _enrichTmdb(MediaSearchResult base) async {
    if (base.id <= 0) return base;
    final isMovie = base.mediaType == 'movie';
    try {
      final uri = Uri.https(
        'api.themoviedb.org',
        '/3/${isMovie ? 'movie' : 'tv'}/${base.id}',
        <String, String>{
          'api_key': DataSources.current.tmdbApiKey,
          'language': _tmdbLanguage,
          if (!isMovie) 'append_to_response': 'external_ids',
        },
      );
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! Map<String, dynamic>) return base;

      final genres = <String>[];
      for (final genre in (data['genres'] as List?) ?? const []) {
        final name = genre is Map ? genre['name'] : null;
        if (name is String && name.isNotEmpty && !genres.contains(name)) {
          genres.add(name);
        }
      }
      final external = data['external_ids'];
      final imdbId = isMovie
          ? data['imdb_id']?.toString()
          : external is Map
          ? external['imdb_id']?.toString()
          : null;
      final rawTitle = isMovie ? data['title'] : data['name'];
      final title = rawTitle is String ? rawTitle : null;
      final date = isMovie ? data['release_date'] : data['first_air_date'];

      return base.copyWith(
        title: title == null || title.isEmpty ? null : title,
        posterUrl: _tmdbImage(data['poster_path'] as String?, 'w780'),
        backdropUrl: _tmdbImage(data['backdrop_path'] as String?, 'w1280'),
        extract: (data['overview'] as String?)?.trim(),
        year: _yearFromDate(date as String?),
        rating: (data['vote_average'] as num?)?.toDouble(),
        genres: genres.isEmpty ? null : genres,
        imdbId: imdbId == null || imdbId.isEmpty ? null : imdbId,
        seasonCount: (data['number_of_seasons'] as num?)?.toInt(),
        episodeCount: (data['number_of_episodes'] as num?)?.toInt(),
      );
    } catch (e, st) {
      logError('MediaSearchService._enrichTmdb', e, st);
      return base;
    }
  }

  static MediaItem? resultToMediaItem(
    MediaSearchResult result,
    MediaType mediaType,
  ) {
    return MediaItem(
      id: '',
      title: result.title,
      mediaType: mediaType,
      externalId: result.id,
      imdbId: result.imdbId,
      posterUrl: result.posterUrl,
      backdropUrl: result.backdropUrl,
      overview: result.extract,
      releaseDate: result.year != null
          ? DateTime.tryParse('${result.year}-01-01')
          : null,
      genres: result.genres,
      externalRating: result.rating,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}
