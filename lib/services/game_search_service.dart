// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/game_item.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/search_ranking.dart';
import 'data_source_settings.dart';
import 'network/sgi_http.dart';

class GameSearchResult {
  final int id;
  final String title;
  String? coverUrl;
  final String? extract;
  final String? year;
  final double? rating;
  final List<String> genres;
  final List<String> platforms;

  /// Steam app id, when CheapShark returned one. Used to fetch the full store
  /// record (description, genres, release date, score) after the user picks
  /// the result, so the search itself stays a single request.
  final int? steamAppId;

  GameSearchResult({
    required this.id,
    required this.title,
    this.coverUrl,
    this.extract,
    this.year,
    this.rating,
    this.genres = const [],
    this.platforms = const [],
    this.steamAppId,
  });

  /// A record typed by the user, with no catalogue identity.
  bool get isManual => id == 0;

  GameSearchResult copyWith({
    String? title,
    String? coverUrl,
    String? extract,
    String? year,
    double? rating,
    List<String>? genres,
    List<String>? platforms,
  }) {
    return GameSearchResult(
      id: id,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      extract: extract ?? this.extract,
      year: year ?? this.year,
      rating: rating ?? this.rating,
      genres: genres ?? this.genres,
      platforms: platforms ?? this.platforms,
      steamAppId: steamAppId,
    );
  }
}

class GameSearchResponse {
  final List<GameSearchResult> results;

  /// True when the request did not complete (offline, timeout, HTTP error), so
  /// the form can offer manual entry instead of showing an empty catalogue.
  final bool failed;

  GameSearchResponse({required this.results, this.failed = false});
}

class GameSearchService {
  static const int _maxQueryLength = 120;
  static const Duration _timeout = Duration(seconds: 15);

  /// CheapShark is the free default (title + cover, no key). RAWG replaces it
  /// when the user selects it and provides a key, adding release date,
  /// genres, platforms and Metacritic.
  static Future<GameSearchResponse> search(
    String query, {
    http.Client? client,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed.length > _maxQueryLength) {
      return GameSearchResponse(results: []);
    }
    if (DataSources.current.games == GamesApiSource.rawg &&
        DataSources.current.rawgApiKey.isNotEmpty) {
      return _searchRawg(trimmed, client: client);
    }
    return _searchCheapShark(trimmed, client: client);
  }

  static Future<GameSearchResponse> _searchCheapShark(
    String trimmed, {
    http.Client? client,
  }) async {
    try {
      final uri = Uri.https(
        'www.cheapshark.com',
        '/api/1.0/games',
        <String, String>{'title': trimmed, 'limit': '10'},
      );
      final data = await SgiHttp.getJson(
        uri,
        timeout: _timeout,
        client: client,
      );
      final items = data is List ? data.whereType<Map>().toList() : const [];
      final results = <GameSearchResult>[];
      for (final item in items) {
        final result = parseCheapSharkResult(item.cast<String, dynamic>());
        if (result != null) results.add(result);
      }
      return GameSearchResponse(results: _prepareResults(trimmed, results));
    } catch (e, st) {
      logError('GameSearchService._searchCheapShark', e, st);
    }
    return GameSearchResponse(results: [], failed: true);
  }

  @visibleForTesting
  static GameSearchResult? parseCheapSharkResult(Map<String, dynamic> item) {
    try {
      final title = item['external'];
      if (title is! String || title.trim().isEmpty) return null;
      final id = int.tryParse(item['gameID']?.toString() ?? '') ?? 0;
      final steamAppId = int.tryParse(item['steamAppID']?.toString() ?? '');
      final thumb = item['thumb']?.toString();
      return GameSearchResult(
        id: id,
        title: title.trim(),
        // The Steam library cover is portrait and high resolution; the
        // CheapShark capsule is 231x87 and looks blurry in the grid.
        coverUrl: steamAppId != null
            ? _https(
                'https://cdn.akamai.steamstatic.com/steam/apps/'
                '$steamAppId/library_600x900.jpg',
              )
            : _https(thumb),
        platforms: steamAppId != null ? const ['PC'] : const [],
        steamAppId: steamAppId,
      );
    } catch (e, st) {
      logError('GameSearchService.parseCheapSharkResult', e, st);
      return null;
    }
  }

  static Future<GameSearchResponse> _searchRawg(
    String trimmed, {
    http.Client? client,
  }) async {
    try {
      final uri = Uri.https('api.rawg.io', '/api/games', <String, String>{
        'key': DataSources.current.rawgApiKey,
        'search': trimmed,
        'page_size': '10',
      });
      final data = await SgiHttp.getJson(
        uri,
        timeout: _timeout,
        client: client,
      );
      if (data is! Map<String, dynamic>) {
        return GameSearchResponse(results: [], failed: true);
      }
      final items = (data['results'] as List?) ?? const [];
      final results = <GameSearchResult>[];
      for (final item in items.whereType<Map<String, dynamic>>()) {
        final result = parseRawgResult(item);
        if (result != null) results.add(result);
      }
      return GameSearchResponse(results: _prepareResults(trimmed, results));
    } catch (e, st) {
      logError('GameSearchService._searchRawg', e, st);
    }
    return GameSearchResponse(results: [], failed: true);
  }

  /// De-duplicates the same game returned twice and puts the exact title
  /// first; CheapShark and RAWG both mix editions and sequels.
  static List<GameSearchResult> _prepareResults(
    String query,
    Iterable<GameSearchResult> results,
  ) {
    final unique = dedupeSearchResults(
      results,
      identityOf: (result) =>
          '${normalizeSearchText(result.title)}|${result.year ?? ''}',
    );
    return rankSearchResults(unique, query: query, titleOf: (r) => r.title);
  }

  @visibleForTesting
  static GameSearchResult? parseRawgResult(Map<String, dynamic> item) {
    try {
      final id = (item['id'] as num?)?.toInt();
      final title = item['name'] as String?;
      if (id == null || title == null || title.trim().isEmpty) return null;

      final genres = <String>[];
      for (final genre in (item['genres'] as List?) ?? const []) {
        final name = genre is Map<String, dynamic> ? genre['name'] : null;
        if (name is String && name.trim().isNotEmpty) {
          genres.add(name.trim());
        }
      }

      final platforms = <String>[];
      for (final entry in (item['platforms'] as List?) ?? const []) {
        final platform = entry is Map<String, dynamic>
            ? entry['platform']
            : null;
        final name = platform is Map<String, dynamic> ? platform['name'] : null;
        if (name is String && name.trim().isNotEmpty) {
          final normalized = normalizeRawgPlatform(name.trim());
          if (!platforms.contains(normalized)) platforms.add(normalized);
        }
      }

      final metacritic = (item['metacritic'] as num?)?.toInt();

      return GameSearchResult(
        id: id,
        title: title.trim(),
        coverUrl: _https(item['background_image']?.toString()),
        extract: item['description_raw']?.toString(),
        year: _yearFromDate(item['released']?.toString()),
        rating: metacritic != null && metacritic > 0 ? metacritic / 10 : null,
        genres: genres,
        platforms: platforms,
      );
    } catch (e, st) {
      logError('GameSearchService.parseRawgResult', e, st);
      return null;
    }
  }

  @visibleForTesting
  static String normalizeRawgPlatform(String name) {
    const aliases = <String, String>{
      'PC (Microsoft Windows)': 'PC',
      'PlayStation 5': 'PS5',
      'PlayStation 4': 'PS4',
      'PlayStation 3': 'PS3',
      'PlayStation 2': 'PS2',
      'PlayStation': 'PS1',
      'PSP': 'PSP',
      'PS Vita': 'PS Vita',
      'Nintendo Switch': 'Switch',
      'Xbox Series X|S': 'Xbox Series',
      'Xbox One': 'Xbox One',
      'Xbox 360': 'Xbox 360',
      'Xbox': 'Xbox 360',
      'Wii U': 'Wii U',
      'Wii': 'Wii',
      'Nintendo GameCube': 'GameCube',
      'Nintendo 64': 'N64',
      'Nintendo DS': 'Nintendo DS',
      'Game Boy Advance': 'Game Boy',
      'macOS': 'Mac',
      'Linux': 'Linux',
      'Android': 'Android',
      'iOS': 'iOS',
      'Web browser': 'PC',
    };
    return aliases[name] ?? name;
  }

  /// Fetches the full record after the user picks a search result. Search
  /// stays a single request; this one request fills the synopsis, genres,
  /// release date and score that CheapShark does not provide.
  static Future<GameSearchResult> enrich(GameSearchResult result) async {
    if (result.isManual) return result;
    final steamAppId = result.steamAppId;
    if (steamAppId != null) return _enrichSteam(result, steamAppId);
    if (DataSources.current.games == GamesApiSource.rawg &&
        DataSources.current.rawgApiKey.isNotEmpty) {
      return _enrichRawg(result);
    }
    return result;
  }

  static Future<GameSearchResult> _enrichSteam(
    GameSearchResult base,
    int appId,
  ) async {
    try {
      final uri = Uri.https(
        'store.steampowered.com',
        '/api/appdetails',
        <String, String>{
          'appids': '$appId',
          'l': currentLanguageCode() == 'en' ? 'english' : 'spanish',
        },
      );
      final root = await SgiHttp.getJson(uri, timeout: _timeout);
      if (root is! Map<String, dynamic>) return base;
      final entry = root['$appId'];
      final data = entry is Map<String, dynamic> ? entry['data'] : null;
      if (data is! Map<String, dynamic>) return base;
      return parseSteamAppData(data, base);
    } catch (e, st) {
      logError('GameSearchService._enrichSteam', e, st);
      return base;
    }
  }

  @visibleForTesting
  static GameSearchResult parseSteamAppData(
    Map<String, dynamic> data,
    GameSearchResult base,
  ) {
    try {
      final genres = <String>[];
      for (final entry in (data['genres'] as List?) ?? const []) {
        final description = entry is Map ? entry['description'] : null;
        if (description is String &&
            description.trim().isNotEmpty &&
            !genres.contains(description.trim())) {
          genres.add(description.trim());
        }
      }

      final platforms = List<String>.from(base.platforms);
      final platformData = data['platforms'];
      if (platformData is Map) {
        if (platformData['windows'] == true && !platforms.contains('PC')) {
          platforms.add('PC');
        }
        if (platformData['mac'] == true && !platforms.contains('Mac')) {
          platforms.add('Mac');
        }
        if (platformData['linux'] == true && !platforms.contains('Linux')) {
          platforms.add('Linux');
        }
      }

      final release = data['release_date'];
      final releaseDate = release is Map ? release['date']?.toString() : null;
      final metacritic = data['metacritic'];
      final score = metacritic is Map
          ? (metacritic['score'] as num?)?.toInt()
          : null;
      final detailed = data['detailed_description']?.toString();
      final rawDescription = detailed != null && detailed.trim().isNotEmpty
          ? detailed
          : data['short_description']?.toString();
      final extract = stripHtml(rawDescription);
      final title = data['name']?.toString().trim();
      final header = _https(data['header_image']?.toString());

      return base.copyWith(
        title: title == null || title.isEmpty ? null : title,
        coverUrl: base.coverUrl ?? header,
        extract: extract.isEmpty ? null : extract,
        year: _yearFromText(releaseDate),
        rating: score != null && score > 0 ? score / 10 : null,
        genres: genres.isEmpty ? null : genres,
        platforms: platforms,
      );
    } catch (e, st) {
      logError('GameSearchService.parseSteamAppData', e, st);
      return base;
    }
  }

  static Future<GameSearchResult> _enrichRawg(GameSearchResult base) async {
    if (base.id <= 0) return base;
    try {
      final uri = Uri.https(
        'api.rawg.io',
        '/api/games/${base.id}',
        <String, String>{'key': DataSources.current.rawgApiKey},
      );
      final data = await SgiHttp.getJson(uri, timeout: _timeout);
      if (data is! Map<String, dynamic>) return base;
      final parsed = parseRawgResult(data);
      if (parsed == null) return base;
      return base.copyWith(
        title: parsed.title,
        coverUrl: parsed.coverUrl,
        extract: parsed.extract,
        year: parsed.year,
        rating: parsed.rating,
        genres: parsed.genres,
        platforms: parsed.platforms,
      );
    } catch (e, st) {
      logError('GameSearchService._enrichRawg', e, st);
      return base;
    }
  }

  /// Steam descriptions are HTML marketing copy. The detail card renders
  /// plain text, so tags and the usual entities are removed here.
  @visibleForTesting
  static String stripHtml(String? html) {
    if (html == null || html.isEmpty) return '';
    final text = html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
    return text
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static String? _yearFromText(String? text) {
    if (text == null) return null;
    final match = RegExp(r'(\d{4})').firstMatch(text);
    final year = int.tryParse(match?.group(1) ?? '');
    if (year == null || year < 1800 || year > 2200) return null;
    return '$year';
  }

  static String? _https(String? url) {
    if (url == null || url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme == 'https') return url;
    if (uri.scheme == 'http') {
      return uri.replace(scheme: 'https').toString();
    }
    return null;
  }

  static String? _yearFromDate(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final date = DateTime.tryParse(iso);
    if (date == null) return null;
    if (date.year < 1800 || date.year > 2200) return null;
    return '${date.year}';
  }

  static GameItem? resultToGameItem(GameSearchResult result) {
    if (result.isManual) return null;
    final now = DateTime.now();
    return GameItem(
      id: '',
      title: result.title,
      platforms: result.platforms,
      externalId: result.id,
      coverUrl: result.coverUrl,
      overview: result.extract,
      releaseDate: result.year != null
          ? DateTime.tryParse('${result.year}-01-01')
          : null,
      genres: result.genres,
      externalRating: result.rating,
      createdAt: now,
      updatedAt: now,
    );
  }
}
