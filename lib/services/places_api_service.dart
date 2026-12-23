// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../utils/logging.dart';
import 'data_source_settings.dart';
import 'network/sgi_http.dart';

class PlaceResult {
  final String name;
  final String displayName;
  final double lat;
  final double lon;

  const PlaceResult({
    required this.name,
    required this.displayName,
    required this.lat,
    required this.lon,
  });

  static PlaceResult? fromJson(Map<String, dynamic> json) {
    final lat = double.tryParse(json['lat']?.toString() ?? '');
    final lon = double.tryParse(json['lon']?.toString() ?? '');
    if (lat == null ||
        lon == null ||
        !PlacesApiService._isValidLatitude(lat) ||
        !PlacesApiService._isValidLongitude(lon)) {
      return null;
    }
    return PlaceResult(
      name: json['name']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? '',
      lat: lat,
      lon: lon,
    );
  }

  /// The place name is what the user picked; the display name is a postal
  /// address whose first segment is often the street, not the destination.
  String get photoQuery {
    final trimmed = name.trim();
    return trimmed.isNotEmpty ? trimmed : displayName.trim();
  }
}

class PlacesApiService {
  // Nominatim's usage policy requires an identifying client and Wikimedia
  // asks for a meaningful User-Agent. Keep the public project URL for those
  // two services but never expose the developer's personal email.
  // No version number on purpose: it must not drift from the app version.
  static const String _userAgent = 'SGI (+https://github.com/Sergiio12/SGI)';

  /// Google Custom Search accepts num in 1..10 and start in 1..91.
  static const int _maxGoogleCount = 10;
  static const int _maxGoogleStart = 91;

  /// Hard cap on user-supplied query length (protects URL length and upstream).
  static const int _maxQueryLength = 200;
  static const Duration _networkTimeout = Duration(seconds: 12);
  static Future<void> _nominatimQueue = Future<void>.value();
  static DateTime? _lastNominatimAt;

  /// Nominatim allows at most one request per second for a client. The queue
  /// also serializes search and reverse lookups so a tap while autocomplete is
  /// running cannot exceed that budget.
  static Future<T> _rateLimited<T>(Future<T> Function() action) {
    final result = _nominatimQueue.then((_) async {
      final now = DateTime.now();
      final last = _lastNominatimAt;
      if (last != null) {
        final elapsed = now.difference(last);
        if (elapsed < const Duration(seconds: 1)) {
          await Future<void>.delayed(const Duration(seconds: 1) - elapsed);
        }
      }
      _lastNominatimAt = DateTime.now();
      return action();
    });
    _nominatimQueue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Validates a coordinate is finite and inside WGS84 bounds.
  static bool _isValidLatitude(double value) =>
      value.isFinite && value >= -90.0 && value <= 90.0;

  static bool _isValidLongitude(double value) =>
      value.isFinite && value >= -180.0 && value <= 180.0;

  static String _sanitizeQuery(String query) {
    final trimmed = query.trim();
    if (trimmed.length > _maxQueryLength) {
      return trimmed.substring(0, _maxQueryLength);
    }
    return trimmed;
  }

  static bool get _useGooglePlaces =>
      DataSources.current.places == PlacesApiSource.googlePlaces &&
      DataSources.current.googlePlacesApiKey.isNotEmpty;

  static String get _languageCode =>
      (Intl.defaultLocale ?? 'es').toLowerCase().startsWith('en') ? 'en' : 'es';

  static Future<List<PlaceResult>> searchPlaces(String query) async {
    final sanitized = _sanitizeQuery(query);
    if (sanitized.isEmpty) return [];
    if (_useGooglePlaces) return _searchGooglePlaces(sanitized);
    return _searchNominatim(sanitized);
  }

  static Future<List<PlaceResult>> _searchGooglePlaces(String sanitized) async {
    try {
      final data =
          await SgiHttp.postJson(
                Uri.https('places.googleapis.com', '/v1/places:searchText'),
                headers: {
                  'X-Goog-Api-Key': DataSources.current.googlePlacesApiKey,
                  'X-Goog-FieldMask':
                      'places.displayName,places.formattedAddress,places.location',
                },
                body: {
                  'textQuery': sanitized,
                  'languageCode': _languageCode,
                  'maxResultCount': 10,
                },
                timeout: _networkTimeout,
              )
              as Map<String, dynamic>;
      final places = (data['places'] as List?) ?? const [];
      return places
          .whereType<Map<String, dynamic>>()
          .map(parseGooglePlace)
          .whereType<PlaceResult>()
          .toList();
    } catch (e, st) {
      logError('PlacesApiService._searchGooglePlaces', e, st);
    }
    return [];
  }

  @visibleForTesting
  static PlaceResult? parseGooglePlace(Map<String, dynamic> place) {
    try {
      final display = place['displayName'] as Map<String, dynamic>?;
      final name = display?['text'] as String?;
      final address = place['formattedAddress'] as String?;
      final location = place['location'] as Map<String, dynamic>?;
      final lat = (location?['latitude'] as num?)?.toDouble();
      final lon = (location?['longitude'] as num?)?.toDouble();
      if (name == null ||
          name.isEmpty ||
          lat == null ||
          lon == null ||
          !_isValidLatitude(lat) ||
          !_isValidLongitude(lon)) {
        return null;
      }
      return PlaceResult(
        name: name,
        displayName: address == null || address.trim().isEmpty
            ? name
            : address.trim(),
        lat: lat,
        lon: lon,
      );
    } catch (e, st) {
      logError('PlacesApiService.parseGooglePlace', e, st);
    }
    return null;
  }

  static Future<List<PlaceResult>> _searchNominatim(String sanitized) {
    return _rateLimited(() async {
      try {
        final uri = Uri.https(
          'nominatim.openstreetmap.org',
          '/search',
          <String, String>{
            'q': sanitized,
            'format': 'json',
            'limit': '10',
            'addressdetails': '1',
          },
        );
        final data =
            await SgiHttp.getJson(
                  uri,
                  headers: {
                    'User-Agent': _userAgent,
                    'Accept': 'application/json',
                  },
                  timeout: _networkTimeout,
                )
                as List;
        return data
            .whereType<Map<String, dynamic>>()
            .map(PlaceResult.fromJson)
            .whereType<PlaceResult>()
            .toList();
      } catch (e, st) {
        // A transient failure is an empty result, not an app-wide dialog.
        logError('PlacesApiService.searchPlaces', e, st);
        return [];
      }
    });
  }

  static Future<String?> reverseGeocode(double lat, double lng) async {
    if (!_isValidLatitude(lat) || !_isValidLongitude(lng)) {
      logWarning('PlacesApiService.reverseGeocode invalid coordinates');
      return null;
    }
    if (_useGooglePlaces) return _reverseGoogleGeocode(lat, lng);
    return _reverseNominatim(lat, lng);
  }

  static Future<String?> _reverseGoogleGeocode(double lat, double lng) async {
    try {
      final uri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/geocode/json',
        <String, String>{
          'latlng': '$lat,$lng',
          'key': DataSources.current.googlePlacesApiKey,
          'language': _languageCode,
        },
      );
      final data =
          await SgiHttp.getJson(uri, timeout: _networkTimeout)
              as Map<String, dynamic>;
      if (data['status'] == 'OK') return parseGoogleReverseGeocode(data);
      logWarning(
        'PlacesApiService._reverseGoogleGeocode status ${data['status']}',
      );
      return null;
    } catch (e, st) {
      logError('PlacesApiService._reverseGoogleGeocode', e, st);
      return null;
    }
  }

  @visibleForTesting
  static String? parseGoogleReverseGeocode(Map<String, dynamic> data) {
    final results = data['results'] as List?;
    if (results == null || results.isEmpty) return null;
    final first = results.first;
    if (first is! Map) return null;
    final address = first['formatted_address'];
    if (address is! String) return null;
    final trimmed = address.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static Future<String?> _reverseNominatim(double lat, double lng) {
    return _rateLimited(() async {
      try {
        final uri = Uri.https(
          'nominatim.openstreetmap.org',
          '/reverse',
          <String, String>{
            'lat': lat.toString(),
            'lon': lng.toString(),
            'format': 'json',
            'addressdetails': '1',
          },
        );
        final data =
            await SgiHttp.getJson(
                  uri,
                  headers: {
                    'User-Agent': _userAgent,
                    'Accept': 'application/json',
                  },
                  timeout: _networkTimeout,
                )
                as Map<String, dynamic>;
        return (data['display_name'] as String?)?.trim();
      } catch (e, st) {
        logError('PlacesApiService.reverseGeocode', e, st);
        return null;
      }
    });
  }

  static Future<Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (e, st) {
      logError('PlacesApiService.getCurrentPosition', e, st);
      return null;
    }
  }

  static String _extractSearchTerm(String query) {
    final parts = query
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return query;
    final first = parts.first;
    if (first.length > 3 && first.length < 60) return first;
    if (parts.length >= 2) return parts[parts.length - 2].trim();
    if (parts.isNotEmpty) return parts.last.trim();
    return query;
  }

  static const List<String> _imageExtensions = [
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
  ];

  /// Accents are folded away before comparing a place name with an article
  /// title: Wikipedia writes "Sagrada Familia" where the place is named
  /// "Sagrada Família".
  static const Map<String, String> _foldedAccents = {
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
  };

  /// Words that carry no place identity and would make two different places
  /// look alike ("Sagrada Familia" vs "Templo Expiatorio de la Sagrada
  /// Familia").
  static const Set<String> _placeStopWords = {
    'de',
    'del',
    'la',
    'el',
    'los',
    'las',
    'un',
    'una',
    'of',
    'the',
    'and',
    'y',
    'a',
    'en',
    'in',
    'on',
    'da',
    'do',
    'di',
    'des',
    'du',
    'le',
  };

  static List<String> _significantWords(String value) {
    final folded = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      folded.write(_foldedAccents[char] ?? char);
    }
    return folded
        .toString()
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .split(' ')
        .where((word) => word.isNotEmpty && !_placeStopWords.contains(word))
        .toList();
  }

  /// Whether an article title describes the place that was searched for.
  ///
  /// Wikipedia answers "Basílica de la Sagrada Família" with articles about a
  /// cathedral in Nairobi, a cathedral in Częstochowa and a Goya painting.
  /// Their lead images are not photos of the destination, so only titles whose
  /// own words are covered by the query are accepted.
  static bool titleMatchesQuery(String title, String query) {
    final queryWords = _significantWords(query);
    if (queryWords.isEmpty) return true;
    final querySet = queryWords.toSet();
    final titleWords = _significantWords(title);
    if (titleWords.isEmpty) return false;
    // The title may only add words that the query already has, otherwise it
    // names a different place ("Basílica" is not "Basílica de la Sagrada
    // Família").
    if (!titleWords.every(querySet.contains)) return false;
    // A title that only repeats a generic word ("Basílica") is not about the
    // place that was searched for.
    return titleWords.length * 2 >= queryWords.length;
  }

  /// Commons indexes the plans, maps, paintings and emblems that document a
  /// place. They are not photos of it, so they are left out of the strip.
  static const List<String> _documentWords = [
    'plano',
    'planol',
    'planta',
    'plan',
    'mapa',
    'map',
    'esquema',
    'diagrama',
    'diagram',
    'croquis',
    'dibujo',
    'dibuix',
    'drawing',
    'pintura',
    'painting',
    'grabado',
    'gravat',
    'litografia',
    'lithograph',
    'engraving',
    'logo',
    'escudo',
    'escut',
    'sello',
    'stamp',
    'moneda',
    'coin',
    'billete',
    'bill',
    'cartel',
    'cartell',
    'poster',
    'portada',
    'cover',
  ];

  static bool looksLikeDocument(String title) {
    final words = _significantWords(title).toSet();
    return words.any(_documentWords.contains);
  }

  static bool _isLikelyImageUrl(String url) {
    // Only HTTPS is accepted: a plain HTTP image can be intercepted, modified
    // or logged in transit by any network on the path.
    if (!url.startsWith('https://')) return false;
    final lower = url.toLowerCase();
    if (_imageExtensions.any((ext) => lower.contains(ext))) return true;
    final nonImageExtensions = [
      '.html',
      '.htm',
      '.php',
      '.aspx',
      '.asp',
      '.jsp',
      '.cgi',
    ];
    if (nonImageExtensions.any((ext) => lower.contains(ext))) return false;
    return true;
  }

  static bool get _googleImageSearchConfigured =>
      DataSources.current.googleSearchApiKey.isNotEmpty &&
      DataSources.current.googleSearchEngineId.isNotEmpty;

  static Future<List<String>> _googleImageSearch(
    String query, {
    int count = 8,
    int start = 1,
    DateTime? deadline,
  }) async {
    if (!_googleImageSearchConfigured) return [];

    // Respect Google CSE limits instead of sending requests it will reject.
    final safeCount = count.clamp(1, _maxGoogleCount);
    final safeStart = start.clamp(1, _maxGoogleStart);
    final sanitized = _sanitizeQuery(query);
    if (sanitized.isEmpty) return [];

    final urls = <String>[];
    try {
      final uri =
          Uri.https('www.googleapis.com', '/customsearch/v1', <String, String>{
            'key': DataSources.current.googleSearchApiKey,
            'cx': DataSources.current.googleSearchEngineId,
            'searchType': 'image',
            'q': sanitized,
            'num': '$safeCount',
            'start': '$safeStart',
            'imgSize': 'large',
          });
      final data =
          await SgiHttp.getJson(uri, timeout: _timeoutUntil(deadline))
              as Map<String, dynamic>;
      final items = data['items'] as List?;
      if (items != null) {
        for (final item in items.whereType<Map<String, dynamic>>()) {
          final link = item['link'] as String?;
          if (link != null && link.isNotEmpty && _isLikelyImageUrl(link)) {
            urls.add(link);
          }
        }
      }
    } catch (e, st) {
      logError('PlacesApiService._googleImageSearch', e, st);
    }
    return urls;
  }

  /// Wikipedia editions used to look up the photo of a place.
  ///
  /// The English edition comes first: it names the places of the world in a
  /// canonical way and its articles carry a photo, while a local edition can
  /// answer the same name with a disambiguation page, with an article about a
  /// different building, or with no image at all.
  static List<String> get _wikiHosts {
    final localeHost =
        (Intl.defaultLocale ?? 'es').toLowerCase().startsWith('en')
        ? 'en.wikipedia.org'
        : 'es.wikipedia.org';
    return localeHost == 'en.wikipedia.org'
        ? const ['en.wikipedia.org']
        : ['en.wikipedia.org', localeHost];
  }

  static Future<List<String>> _wikiImageSearch(
    String query, {
    int limit = 3,
    int offset = 0,
    DateTime? deadline,
  }) async {
    final urls = <String>[];
    final sanitized = _sanitizeQuery(query);
    if (sanitized.isEmpty) return urls;

    final hosts = _wikiHosts;
    for (var index = 0; index < hosts.length; index++) {
      final host = hosts[index];
      if (urls.length >= limit) break;
      // The local edition is only a fallback: it can answer the same name with
      // an article about a different thing ("Sagrada Familia" is the religious
      // concept in Spanish, not the basilica).
      if (index > 0 && urls.isNotEmpty) break;
      try {
        final searchUri = Uri.https(host, '/w/api.php', <String, String>{
          'action': 'query',
          'list': 'search',
          'srsearch': sanitized,
          // More candidates than images: most of them are other places with a
          // similar name and are dropped before their image is requested.
          'srlimit': '10',
          if (offset > 0) 'sroffset': '$offset',
          'format': 'json',
          'origin': '*',
        });
        final searchData =
            await SgiHttp.getJson(
                  searchUri,
                  headers: {
                    'User-Agent': _userAgent,
                    'Accept': 'application/json',
                  },
                  timeout: _timeoutUntil(deadline),
                )
                as Map<String, dynamic>;
        final results = (searchData['query'] as Map?)?['search'] as List?;
        if (results == null || results.isEmpty) continue;

        final pageIds = <String>[];
        for (final result in results.whereType<Map<String, dynamic>>()) {
          if (pageIds.length >= limit - urls.length) break;
          final pageId = result['pageid'];
          if (pageId == null) continue;
          final title = result['title'] as String? ?? '';
          if (!titleMatchesQuery(title, sanitized)) continue;
          pageIds.add('$pageId');
        }
        if (pageIds.isEmpty) continue;

        final imgUri = Uri.https(host, '/w/api.php', <String, String>{
          'action': 'query',
          'pageids': pageIds.join('|'),
          'prop': 'pageimages',
          'format': 'json',
          'pithumbsize': '800',
          'origin': '*',
        });
        final imgData =
            await SgiHttp.getJson(
                  imgUri,
                  headers: {
                    'User-Agent': _userAgent,
                    'Accept': 'application/json',
                  },
                  timeout: _timeoutUntil(deadline),
                )
                as Map<String, dynamic>;
        final pages =
            (imgData['query'] as Map?)?['pages'] as Map<String, dynamic>?;
        if (pages == null) continue;
        for (final page in pages.values.whereType<Map<String, dynamic>>()) {
          final thumb = page['thumbnail'] as Map?;
          final source = thumb?['source'] as String?;
          if (source == null || source.isEmpty) continue;
          // The API appends tracking parameters to the thumbnail URL.
          final clean = source.split('?').first;
          if (!urls.contains(clean)) {
            urls.add(clean);
          }
        }
      } catch (e, st) {
        logError('PlacesApiService._wikiImageSearch', e, st);
      }
    }
    return urls;
  }

  /// Wikimedia Commons holds several photos per place, while a Wikipedia page
  /// only offers its lead image. This is the no-key source that makes the photo
  /// strip useful without Google Custom Search configured.
  static Future<List<String>> _commonsImageSearch(
    String query, {
    int limit = 10,
    int offset = 0,
    DateTime? deadline,
  }) async {
    final urls = <String>[];
    final sanitized = _sanitizeQuery(query);
    if (sanitized.isEmpty) return urls;
    try {
      final uri =
          Uri.https('commons.wikimedia.org', '/w/api.php', <String, String>{
            'action': 'query',
            'generator': 'search',
            'gsrsearch': '$sanitized filetype:bitmap',
            'gsrnamespace': '6',
            'gsrlimit': '${limit.clamp(1, 20)}',
            if (offset > 0) 'gsroffset': '$offset',
            'prop': 'imageinfo',
            'iiprop': 'url',
            'iiurlwidth': '800',
            'format': 'json',
            'origin': '*',
          });
      final data =
          await SgiHttp.getJson(
                uri,
                headers: {
                  'User-Agent': _userAgent,
                  'Accept': 'application/json',
                },
                timeout: _timeoutUntil(deadline),
              )
              as Map<String, dynamic>;
      final pages = (data['query'] as Map?)?['pages'] as Map<String, dynamic>?;
      if (pages == null) return urls;

      for (final page in pages.values.whereType<Map<String, dynamic>>()) {
        final title = page['title'] as String? ?? '';
        if (looksLikeDocument(title)) continue;
        final info = (page['imageinfo'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .firstOrNull;
        final source = (info?['thumburl'] ?? info?['url']) as String?;
        if (source != null &&
            _isLikelyImageUrl(source) &&
            !urls.contains(source)) {
          urls.add(source);
        }
      }
    } catch (e, st) {
      logError('PlacesApiService._commonsImageSearch', e, st);
    }
    return urls;
  }

  /// Overall time budget for the multi-step photo lookup. Without it, the
  /// sequential Google/Wikipedia fallbacks can keep the caller waiting for
  /// several network timeouts in the worst case.
  static const Duration _photoSearchBudget = Duration(seconds: 12);

  static Duration _timeoutUntil(DateTime? deadline) {
    if (deadline == null) return _networkTimeout;
    final left = deadline.difference(DateTime.now());
    return left > Duration.zero ? left : Duration.zero;
  }

  /// The Commons file a thumbnail points to. Two sources can return the same
  /// photo with a different width, so Wikimedia photos are compared by file
  /// name to avoid showing the same picture twice.
  static String _fileNameOf(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.host.contains('wikimedia.org')) {
      return url.toLowerCase();
    }
    final name = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    return name.replaceFirst(RegExp(r'^\d+px-'), '').toLowerCase();
  }

  static Future<List<String>> searchPlacePhotos(
    String query, {
    int count = 6,
    int start = 1,
  }) async {
    final safeCount = count.clamp(1, _maxGoogleCount);
    final searchTerm = _extractSearchTerm(query);
    final urls = <String>[];
    final seenFiles = <String>{};
    void addAll(Iterable<String> candidates) {
      for (final url in candidates) {
        final file = _fileNameOf(url);
        if (file.isEmpty || !seenFiles.add(file)) continue;
        urls.add(url);
      }
    }

    final deadline = DateTime.now().add(_photoSearchBudget);
    bool hasBudget() => DateTime.now().isBefore(deadline);

    final useGoogle =
        DataSources.current.photos == PhotosApiSource.googleCustomSearch &&
        _googleImageSearchConfigured;
    final offset = start <= 1 ? 0 : start - 1;

    if (useGoogle) {
      final googleResults = await _googleImageSearch(
        searchTerm,
        count: safeCount,
        start: start.clamp(1, _maxGoogleStart),
        deadline: deadline,
      );
      addAll(googleResults);

      // Alternate queries only make sense on the first page; later pages
      // continue the same result set.
      if (start <= 1) {
        final altTerms = ['$searchTerm landmark', '$searchTerm city'];
        for (final alt in altTerms) {
          if (urls.length >= safeCount || !hasBudget()) break;
          addAll(
            await _googleImageSearch(
              alt,
              count: safeCount,
              start: 1,
              deadline: deadline,
            ),
          );
        }
      }
    }

    // Wikimedia is both the default provider and the fallback when Google is
    // not configured or returns too few images.
    if (urls.length < safeCount && hasBudget()) {
      addAll(
        await _wikiImageSearch(
          searchTerm,
          limit: safeCount,
          offset: offset,
          deadline: deadline,
        ),
      );
    }

    if (urls.length < safeCount && hasBudget()) {
      addAll(
        await _commonsImageSearch(
          searchTerm,
          limit: safeCount,
          offset: offset,
          deadline: deadline,
        ),
      );
    }

    if (urls.isEmpty && start <= 1 && hasBudget()) {
      final city = query.split(',').map((p) => p.trim()).last;
      if (city != searchTerm && city.isNotEmpty) {
        if (useGoogle) {
          addAll(
            await _googleImageSearch(
              city,
              count: safeCount,
              deadline: deadline,
            ),
          );
        }
        if (urls.length < safeCount && hasBudget()) {
          addAll(
            await _wikiImageSearch(city, limit: safeCount, deadline: deadline),
          );
        }
        if (urls.length < safeCount && hasBudget()) {
          addAll(
            await _commonsImageSearch(
              city,
              limit: safeCount,
              deadline: deadline,
            ),
          );
        }
      }
    }

    return urls.take(safeCount).toList();
  }

  static String getMapsUrl(double lat, double lng) {
    return 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
  }

  static String getMapsDirectionsUrl(
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
  ) {
    return 'https://www.google.com/maps/dir/?api=1&origin=$fromLat,$fromLng&destination=$toLat,$toLng';
  }
}
