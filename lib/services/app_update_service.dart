// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/official_feed_keys.dart';
import '../utils/logging.dart';
import 'network/sgi_http.dart';
import 'official_channel.dart';
import 'signed_feed.dart';

/// A repository change worth telling every user about.
class AppUpdateAnnouncement {
  final String sha;
  final String title;
  final String? details;
  final DateTime? publishedAt;
  final Uri url;

  /// Signed envelope serial, used to reject replays of older announcements.
  final int? serial;

  const AppUpdateAnnouncement({
    required this.sha,
    required this.title,
    required this.url,
    this.details,
    this.publishedAt,
    this.serial,
  });
}

/// Reads the latest major change from the public announcement gist.
///
/// The maintainer publishes a signed envelope with only the `#MAJOR`
/// announcement to the public gist described by [gistDescription]; the app
/// verifies it with its embedded public key when one is configured.
abstract final class AppUpdateService {
  // Legacy public-gist fallback identifiers kept stable across app releases.
  static const String gistOwner = 'Sergiio12';
  static const String gistDescription = 'SGI major updates';
  static const String gistFileName = 'announcement.json';

  /// Minimum time between GitHub calls. An announcement is not urgent enough
  /// to spend the unauthenticated rate limit on every launch.
  static const Duration checkInterval = Duration(hours: 1);

  static final Uri _gistsUri = Uri.parse(
    'https://api.github.com/users/$gistOwner/gists?per_page=100',
  );

  /// Maximum size of the announcement file. The workflow caps the text well
  /// below this; the limit only stops a malformed gist from being downloaded.
  static const int maxAnnouncementBytes = 128 * 1024;

  /// Fetches the newest public announcement, or null when the network fails,
  /// no matching gist exists, the newest gist is malformed or it fails
  /// verification.
  ///
  /// Only the newest matching gist is considered: if it is corrupt or forged,
  /// the app must not silently fall back to an older announcement. [minSerial]
  /// rejects replays of a serial that was already accepted.
  static Future<AppUpdateAnnouncement?> fetchLatestMajor({
    http.Client? client,
    Map<String, String>? trustedKeys,
    bool? allowUnsignedMigration,
    DateTime? now,
    int minSerial = 0,
    String channelBaseUrl = '',
  }) async {
    final keys = trustedKeys ?? officialFeedPublicKeys;
    final allowMigration =
        allowUnsignedMigration ?? officialFeedUnsignedMigrationAllowed;
    final current = (now ?? DateTime.now()).toUtc();
    try {
      final channelBase = OfficialChannel.normalizeBaseUrl(channelBaseUrl);
      Map gist = const {};
      final Object? decoded;
      Uri? urlOverride;
      if (channelBase.isNotEmpty) {
        decoded = await SgiHttp.getJson(
          OfficialChannel.fileUri(channelBase, gistFileName),
          headers: OfficialChannel.freshHeaders,
          maxBytes: maxAnnouncementBytes,
          client: client,
        );
        urlOverride = Uri.tryParse(channelBase);
      } else {
        final data = await SgiHttp.getJson(
          _gistsUri,
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
          maxBytes: 2 * 1024 * 1024,
          client: client,
        );
        final newest = OfficialChannel.newestMatchingGist(
          data,
          description: gistDescription,
        );
        if (newest == null) return null;
        gist = newest;
        final rawUrl = OfficialChannel.gistFileUrl(gist, gistFileName);
        if (rawUrl == null) return null;
        decoded = await SgiHttp.getJson(
          rawUrl,
          headers: OfficialChannel.freshHeaders,
          maxBytes: maxAnnouncementBytes,
          client: client,
        );
      }
      final verified = await SignedFeedVerifier.verify(
        decoded,
        trustedKeys: keys,
        allowUnsignedMigration: allowMigration,
        now: current,
      );
      final serial = verified.serial;
      if (serial != null && serial < minSerial) {
        throw const SignedFeedException(
          'The signed announcement is older than the accepted serial.',
        );
      }
      return _parseAnnouncement(
        gist,
        jsonDecode(verified.payload),
        serial: serial,
        urlOverride: urlOverride,
      );
    } catch (error, stack) {
      // Offline launches are normal; the next check retries silently.
      AppLogger().warning(
        'AppUpdateService: could not read the announcement gist',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return null;
    }
  }

  static AppUpdateAnnouncement? _parseAnnouncement(
    Map gist,
    Object? decoded, {
    int? serial,
    Uri? urlOverride,
  }) {
    if (decoded is! Map) return null;
    final sha = decoded['sha']?.toString().trim() ?? '';
    final title = decoded['title']?.toString().trim() ?? '';
    if (sha.isEmpty || title.isEmpty) return null;

    final details = decoded['details']?.toString().trim() ?? '';
    return AppUpdateAnnouncement(
      sha: sha,
      title: _shorten(title, 140),
      details: details.isEmpty ? null : _shorten(details, 600),
      publishedAt: DateTime.tryParse(decoded['publishedAt']?.toString() ?? ''),
      url: urlOverride ?? _gistUrl(gist['html_url']?.toString()),
      serial: serial,
    );
  }

  /// Whether enough time passed since the last GitHub request.
  static bool isCheckDue(DateTime? lastCheck, DateTime now) =>
      lastCheck == null ||
      now.isBefore(lastCheck) ||
      now.difference(lastCheck) >= checkInterval;

  /// Whether [announcement] should be shown at all.
  static bool shouldOffer({
    required AppUpdateAnnouncement? announcement,
    required int installedBuild,
    required String lastSeenSha,
  }) =>
      announcement != null &&
      announcement.sha != lastSeenSha &&
      isNewerThanBuild(announcement, installedBuild);

  /// Whether [announcement] was committed after the installed build.
  ///
  /// Build numbers are Unix timestamps in this project (see
  /// `scripts/bump_version.py`), so a change older than the installed build is
  /// already part of it. A fresh install must not receive a notice about
  /// changes it already has. Unknown build formats stay permissive.
  static bool isNewerThanBuild(
    AppUpdateAnnouncement announcement,
    int installedBuild,
  ) {
    final published = announcement.publishedAt;
    if (published == null || installedBuild < 1000000000) return true;
    return published.toUtc().millisecondsSinceEpoch ~/ 1000 > installedBuild;
  }

  static Uri _gistUrl(String? rawUrl) {
    final parsed = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (parsed != null &&
        parsed.scheme == 'https' &&
        parsed.host == 'gist.github.com') {
      return parsed;
    }
    return Uri.parse('https://gist.github.com/$gistOwner');
  }

  static String _shorten(String text, int maxLength) {
    final clean = text.trim();
    final runes = clean.runes;
    if (runes.length <= maxLength) return clean;
    final buffer = StringBuffer();
    for (final rune in runes.take(maxLength - 1)) {
      buffer.writeCharCode(rune);
    }
    return '${buffer.toString().trimRight()}…';
  }
}
