// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Resolves the optional self-hosted official channel base URL.
///
/// An empty value keeps the default GitHub Gists backend. When a base URL is
/// configured, signed feeds are read directly from:
///   `<base>/notifications.json`
///   `<base>/announcement.json`
///   `<base>/update-manifest.json`
/// and update APKs from the signed manifest downloadUrl. Signature and serial
/// verification are identical for both backends.
abstract final class OfficialChannel {
  /// Default backend: signed channel files in the original SGI repository.
  static const String defaultRepositoryBaseUrl =
      'https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel';

  /// Forces HTTP caches (and GitHub raw/ETag layers) to revalidate instead of
  /// serving a stale channel file during a rollout.
  static const Map<String, String> freshHeaders = <String, String>{
    'Accept': 'application/json',
    'Cache-Control': 'no-cache',
    'Pragma': 'no-cache',
  };

  static String normalizeBaseUrl(String raw) =>
      raw.trim().replaceAll(RegExp(r'/+$'), '');

  static bool isValidBaseUrl(String raw) {
    final base = normalizeBaseUrl(raw);
    if (base.isEmpty) return true; // empty = GitHub default
    if (base.length > 500 || RegExp(r'\s').hasMatch(base)) return false;
    final uri = Uri.tryParse(base);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    // A base URL is a prefix: credentials, a query or a fragment would leak
    // into fileUri() or silently swallow the file name appended to it.
    if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
      return false;
    }
    // Uri collapses ".." while parsing, so inspect the raw path instead.
    return !base.split('/').contains('..');
  }

  static Uri fileUri(String baseUrl, String fileName) {
    final base = normalizeBaseUrl(baseUrl);
    final name = fileName.replaceAll(RegExp(r'^/+'), '');
    return Uri.parse('$base/$name');
  }

  /// Newest public gist whose description matches [description], or null.
  ///
  /// Only the newest matching gist is used: a broken newest gist must not
  /// resurrect an older feed.
  static Map? newestMatchingGist(Object? data, {required String description}) {
    if (data is! List) return null;
    final candidates = <Map>[];
    for (final raw in data) {
      if (raw is! Map) continue;
      if (raw['description']?.toString() != description) continue;
      if (raw['public'] != true) continue;
      candidates.add(raw);
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final aDate = DateTime.tryParse(a['updated_at']?.toString() ?? '');
      final bDate = DateTime.tryParse(b['updated_at']?.toString() ?? '');
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
    return candidates.first;
  }

  /// Raw https URL of [fileName] inside [gist], or null when missing or unsafe.
  static Uri? gistFileUrl(Map gist, String fileName) {
    final files = gist['files'];
    final file = files is Map ? files[fileName] : null;
    final raw = file is Map ? file['raw_url']?.toString().trim() ?? '' : '';
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'gist.githubusercontent.com') {
      return null;
    }
    return uri;
  }

  /// Raw URL of [fileName] in the newest public gist matching [description].
  static Uri? newestGistFileUrl(
    Object? data, {
    required String description,
    required String fileName,
  }) {
    final gist = newestMatchingGist(data, description: description);
    return gist == null ? null : gistFileUrl(gist, fileName);
  }
}
