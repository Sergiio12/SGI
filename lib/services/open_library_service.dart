// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/image_url_safety.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/search_ranking.dart';
import 'data_source_settings.dart';
import 'network/sgi_http.dart';

class OpenLibrarySearchResponse {
  final List<Map<String, dynamic>> docs;
  final int totalResults;

  /// True when the request did not complete (offline, timeout, HTTP error), so
  /// the caller can tell "no matches" from "could not ask".
  final bool failed;

  /// True when the language filter was dropped because it returned no
  /// localized results. Later pages must keep the same filter.
  final bool usedFallback;

  OpenLibrarySearchResponse({
    required this.docs,
    required this.totalResults,
    this.failed = false,
    this.usedFallback = false,
  });

  bool get hasMore => docs.length < totalResults;
}

class OpenLibraryService {
  static const String _baseUrl = 'https://openlibrary.org';
  static const int _pageSize = 100;
  // Open Library answers 403 to clients without a User-Agent, which SgiHttp
  // already sends, and its usage guidelines ask for an application name plus
  // contact info. No version number on purpose: it must not drift from the app
  // version.
  static const Duration _timeout = Duration(seconds: 15);

  static String coverUrl(String? coverId, {String size = 'M'}) {
    if (coverId == null || coverId.isEmpty) return '';
    final safeSize = (size == 'S' || size == 'M' || size == 'L') ? size : 'M';
    // coverId is expected numeric; strip anything unexpected.
    final safeId = RegExp(r'^[0-9]+$').hasMatch(coverId) ? coverId : '';
    if (safeId.isEmpty) return '';
    return 'https://covers.openlibrary.org/b/id/$safeId-$safeSize.jpg';
  }

  static String isbnCoverUrl(String? isbn, {String size = 'M'}) {
    if (isbn == null || isbn.isEmpty) return '';
    final safeSize = (size == 'S' || size == 'M' || size == 'L') ? size : 'M';
    // ISBN may contain hyphens; keep only alphanumerics and dash/X.
    final sanitized = isbn.replaceAll(RegExp(r'[^0-9Xx-]'), '');
    if (sanitized.isEmpty) return '';
    return 'https://covers.openlibrary.org/b/isbn/$sanitized-$safeSize.jpg';
  }

  /// Open Library expects ISO 639-2/B codes, unlike the app's ISO 639-1.
  @visibleForTesting
  static String? openLibraryLanguage(String languageCode) =>
      const {'es': 'spa', 'en': 'eng'}[languageCode];

  static Future<OpenLibrarySearchResponse> search(
    String query, {
    int page = 1,
    bool skipLanguage = false,
    http.Client? client,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed.length > 200) {
      return OpenLibrarySearchResponse(docs: [], totalResults: 0);
    }
    final safePage = page.clamp(1, 100);
    final selected = DataSources.current.books;
    final response = await _runSource(
      selected,
      trimmed,
      safePage,
      skipLanguage: skipLanguage,
      client: client,
    );
    var docs = response.docs;
    var total = response.totalResults;
    var failed = response.failed;
    var usedFallback = skipLanguage;

    // Language metadata is missing from many catalogue records. When the
    // localized pass only finds a handful of titles, retry the same selected
    // catalogue without the language filter instead of pretending the rest of
    // its records do not exist.
    if (safePage == 1 && !skipLanguage && docs.length < 8) {
      final unfiltered = await _runSource(
        selected,
        trimmed,
        1,
        skipLanguage: true,
        client: client,
      );
      docs = mergeDocs([...docs, ...unfiltered.docs]);
      total = math.max(total, unfiltered.totalResults);
      failed = failed && unfiltered.failed;
      usedFallback = true;
    }

    // The secondary catalogue is a fallback, not a second opinion: querying it
    // on every empty search sends the user's query to a provider they did not
    // pick. Only a failed selected provider may try the other one.
    if (docs.isEmpty && failed) {
      final secondary = selected == BooksApiSource.googleBooks
          ? BooksApiSource.openLibrary
          : BooksApiSource.googleBooks;
      final fallback = await _runSource(
        secondary,
        trimmed,
        safePage,
        skipLanguage: skipLanguage,
        client: client,
      );
      docs = mergeDocs([...docs, ...fallback.docs]);
      total = math.max(total, fallback.totalResults);
      failed = fallback.failed;
    }

    docs = rankSearchResults(
      docs,
      query: trimmed,
      titleOf: (doc) => doc['title']?.toString() ?? '',
    );
    return OpenLibrarySearchResponse(
      docs: docs,
      totalResults: math.max(total, docs.length),
      failed: failed,
      usedFallback: usedFallback,
    );
  }

  static Future<OpenLibrarySearchResponse> _runSource(
    BooksApiSource source,
    String query,
    int page, {
    required bool skipLanguage,
    http.Client? client,
  }) {
    if (source == BooksApiSource.googleBooks) {
      return _searchGoogleBooks(
        query,
        page,
        skipLanguage: skipLanguage,
        client: client,
      );
    }
    return _searchOpenLibrary(
      query,
      page,
      skipLanguage: skipLanguage,
      client: client,
    );
  }

  /// De-duplicates the same work returned by both catalogues. A title/author
  /// key catches the normal case; the ISBN key catches alternate editions.
  @visibleForTesting
  static List<Map<String, dynamic>> mergeDocs(
    Iterable<Map<String, dynamic>> docs,
  ) {
    final seen = <String>{};
    final merged = <Map<String, dynamic>>[];
    for (final doc in docs) {
      if (seen.add(_docKey(doc))) merged.add(doc);
    }
    return merged;
  }

  static String _docKey(Map<String, dynamic> doc) {
    final isbns = doc['isbn'];
    if (isbns is List) {
      for (final value in isbns) {
        if (value is String && value.trim().isNotEmpty) {
          return 'isbn:${value.trim().toLowerCase()}';
        }
      }
    }
    final title = (doc['title'] ?? '')
        .toString()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    final authors = doc['author_name'];
    final author = authors is List && authors.isNotEmpty
        ? authors.first
              .toString()
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
              .trim()
        : '';
    if (title.isNotEmpty) return 'title:$title|$author';
    return 'key:${doc['key'] ?? doc.hashCode}';
  }

  static Future<OpenLibrarySearchResponse> _searchOpenLibrary(
    String trimmed,
    int page, {
    required bool skipLanguage,
    http.Client? client,
  }) async {
    final language = openLibraryLanguage(currentLanguageCode());
    try {
      final uri = Uri.parse('$_baseUrl/search.json').replace(
        queryParameters: {
          'q': trimmed,
          'page': '$page',
          'limit': '$_pageSize',
          if (!skipLanguage && language != null) 'language': language,
          'fields':
              'key,title,author_name,first_publish_year,isbn,cover_i,edition_count,number_of_pages_median,subject,first_sentence,description,language',
        },
      );
      final data = await SgiHttp.getJson(
        uri,
        timeout: _timeout,
        client: client,
      );
      if (data is Map<String, dynamic>) {
        final docs = (data['docs'] as List?) ?? [];
        final totalResults = (data['numFound'] as int?) ?? 0;
        return OpenLibrarySearchResponse(
          docs: docs.cast<Map<String, dynamic>>(),
          totalResults: totalResults,
        );
      }
    } catch (e, st) {
      logError('OpenLibraryService.search', e, st);
    }
    return OpenLibrarySearchResponse(docs: [], totalResults: 0, failed: true);
  }

  static Future<OpenLibrarySearchResponse> _searchGoogleBooks(
    String trimmed,
    int page, {
    required bool skipLanguage,
    http.Client? client,
  }) async {
    // Google Books returns at most 40 volumes and stops serving results around
    // startIndex 1000.
    final safePage = page.clamp(1, 25);
    try {
      final key = DataSources.current.googleBooksApiKey;
      final uri =
          Uri.https('www.googleapis.com', '/books/v1/volumes', <String, String>{
            'q': trimmed,
            'maxResults': '40',
            'startIndex': '${(safePage - 1) * 40}',
            'printType': 'books',
            if (!skipLanguage) 'langRestrict': currentLanguageCode(),
            if (key.isNotEmpty) 'key': key,
          });
      final data = await SgiHttp.getJson(
        uri,
        timeout: _timeout,
        client: client,
      );
      if (data is Map<String, dynamic>) {
        final items = (data['items'] as List?) ?? const [];
        final docs = items
            .whereType<Map<String, dynamic>>()
            .map(googleVolumeToDoc)
            .whereType<Map<String, dynamic>>()
            .toList();
        final total = (data['totalItems'] as num?)?.toInt() ?? docs.length;
        return OpenLibrarySearchResponse(docs: docs, totalResults: total);
      }
    } catch (e, st) {
      logError('OpenLibraryService._searchGoogleBooks', e, st);
    }
    return OpenLibrarySearchResponse(docs: [], totalResults: 0, failed: true);
  }

  /// Google serves the same cover at several sizes through `zoom`. Search
  /// results use the smallest one; asking for 3 keeps the stored cover sharp.
  @visibleForTesting
  static String? googleCoverUrl(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final upgraded = raw.replaceFirst('http://', 'https://');
    final uri = Uri.tryParse(upgraded);
    if (uri == null || uri.host.isEmpty) return null;
    final params = Map<String, String>.from(uri.queryParameters)
      ..['zoom'] = '3';
    return uri.replace(queryParameters: params).toString();
  }

  /// Maps a Google Books volume into the same document shape used by the Open
  /// Library path, so the form and cover logic stay provider-agnostic.
  @visibleForTesting
  static Map<String, dynamic>? googleVolumeToDoc(Map<String, dynamic> item) {
    try {
      final info = item['volumeInfo'] as Map<String, dynamic>?;
      if (info == null) return null;
      final title = info['title'] as String?;
      if (title == null || title.isEmpty) return null;

      final authors =
          (info['authors'] as List?)?.whereType<String>().toList() ??
          const <String>[];
      final identifiers =
          (info['industryIdentifiers'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          const <Map<String, dynamic>>[];
      String? isbn;
      for (final identifier in identifiers) {
        if (identifier['type'] == 'ISBN_13' &&
            identifier['identifier'] is String) {
          isbn = identifier['identifier'] as String;
          break;
        }
      }
      if (isbn == null) {
        for (final identifier in identifiers) {
          if (identifier['type'] == 'ISBN_10' &&
              identifier['identifier'] is String) {
            isbn = identifier['identifier'] as String;
            break;
          }
        }
      }

      final links = info['imageLinks'] as Map<String, dynamic>?;
      final rawCover =
          (links?['thumbnail'] ?? links?['smallThumbnail']) as String?;
      final cover = googleCoverUrl(rawCover);

      final categories =
          (info['categories'] as List?)?.whereType<String>().take(5).toList() ??
          const <String>[];
      final published = info['publishedDate'] as String?;
      final firstPublishYear = int.tryParse(
        published != null && published.length >= 4
            ? published.substring(0, 4)
            : '',
      );
      final volumeId = item['id']?.toString();

      return {
        'key': volumeId == null ? null : 'google:$volumeId',
        'title': title,
        'author_name': authors,
        'isbn': isbn == null ? const <String>[] : [isbn],
        'cover_url': cover,
        'number_of_pages_median': info['pageCount'],
        'subject': categories,
        'first_publish_year': firstPublishYear,
        'description': info['description'],
        'language': info['language'],
      };
    } catch (e, st) {
      logError('OpenLibraryService.googleVolumeToDoc', e, st);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> details(String key) async {
    // key must be like "/works/OL123W" or "/books/OL123M"
    if (!RegExp(r'^/(works|books)/OL[0-9]+[WM]$').hasMatch(key)) {
      logWarning('OpenLibraryService.details rejected suspicious key: $key');
      return null;
    }
    try {
      final uri = Uri.parse('$_baseUrl$key.json');
      final data = await SgiHttp.getJson(
        uri,
        timeout: const Duration(seconds: 10),
      );
      if (data is Map<String, dynamic>) return data;
    } catch (e, st) {
      logError('OpenLibraryService.details', e, st);
    }
    return null;
  }

  /// Open Library returns descriptions either as text or as a
  /// `{"type": "/type/text", "value": "..."}` object.
  static String? _plainText(Object? raw) {
    final value = raw is Map ? raw['value'] : raw;
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static Map<String, dynamic>? resultToBook(Map<String, dynamic> doc) {
    try {
      final title = doc['title'] as String?;
      if (title == null || title.isEmpty) return null;

      final authors = doc['author_name'] as List?;
      final author = authors != null && authors.isNotEmpty
          ? authors.first.toString()
          : null;

      final isbns = doc['isbn'] as List?;
      final isbn = isbns != null && isbns.isNotEmpty
          ? isbns.first.toString()
          : null;

      final directCover = doc['cover_url'];
      final coverI = doc['cover_i'];
      var cover = directCover is String && directCover.isNotEmpty
          // googleVolumeToDoc already upgrades http→https; anything that
          // still is not https is dropped here instead of stored for
          // Image.network to load over plaintext.
          ? httpsImageUrl(directCover)
          : OpenLibraryService.coverUrl(coverI?.toString(), size: 'L');
      if (cover == null || cover.isEmpty) {
        cover = isbnCoverUrl(isbn, size: 'L');
      }
      if (cover.isEmpty) cover = null;

      final pages = doc['number_of_pages_median'];
      final subjects = doc['subject'] as List?;
      final categories = subjects != null
          ? subjects.cast<String>().take(5).toList()
          : <String>[];
      final firstSentence = doc['first_sentence'];
      final description =
          _plainText(doc['description']) ??
          _plainText(
            firstSentence is List && firstSentence.isNotEmpty
                ? firstSentence.first
                : firstSentence,
          );

      return {
        'title': title,
        'author': author,
        'isbn': isbn,
        'coverUrl': cover,
        'description': description,
        'pageCount': pages,
        'categories': categories,
        'firstPublishYear': doc['first_publish_year'],
        'editionCount': doc['edition_count'],
      };
    } catch (e, st) {
      logError('OpenLibraryService.resultToBook', e, st);
    }
    return null;
  }
}
