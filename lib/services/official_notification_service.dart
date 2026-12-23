// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/official_feed_keys.dart';
import '../models/official_notification.dart';
import '../providers/settings_provider.dart';
import '../utils/logging.dart';
import 'network/sgi_http.dart';
import 'notification_service.dart';
import 'official_channel.dart';
import 'signed_feed.dart';

/// Feed of official announcements published by the developer.
///
/// The app reads a public gist with the same pattern as [AppUpdateService]:
/// the maintainer publishes a signed envelope, and the app verifies it with its
/// embedded public key when one is configured. The last valid copy is cached
/// in settings so the inbox and the badge work offline.
abstract final class OfficialNotificationService {
  // Legacy public-gist fallback identifiers kept stable across app releases.
  static const String gistOwner = 'Sergiio12';
  static const String gistDescription = 'SGI official notifications';
  static const String gistFileName = 'notifications.json';

  /// Minimum time between GitHub calls. Opening the inbox or resuming the app
  /// more often than this uses the cache instead of spending rate limit.
  static const Duration checkInterval = Duration(minutes: 30);
  static const Duration requestTimeout = Duration(seconds: 12);

  static const int maxFeedBytes = 512 * 1024;
  static const int maxItems = 50;
  static const int maxIdLength = 64;
  static const int maxTitleLength = 120;
  static const int maxBodyLength = 1200;
  static const int maxUrlLength = 500;

  static final Uri _gistsUri = Uri.parse(
    'https://api.github.com/users/$gistOwner/gists?per_page=100',
  );

  /// Last valid feed saved on this device, verified again before use, or an
  /// empty feed. A cache that fails verification is ignored but never erased.
  static Future<OfficialNotificationFeed> loadCached(
    SettingsProvider settings, {
    Map<String, String>? trustedKeys,
    bool? allowUnsignedMigration,
  }) async {
    final raw = settings.officialNotificationsCache;
    final fetchedAt = settings.officialNotificationsFetchedAt;
    if (raw.isEmpty) return OfficialNotificationFeed(fetchedAt: fetchedAt);
    final keys = trustedKeys ?? officialFeedPublicKeys;
    final allowMigration =
        allowUnsignedMigration ?? officialFeedUnsignedMigrationAllowed;
    try {
      final payload = await SignedFeedVerifier.verify(
        jsonDecode(raw),
        trustedKeys: keys,
        allowUnsignedMigration: allowMigration,
      );
      return OfficialNotificationFeed(
        items: parseFeed(payload.payload),
        fetchedAt: fetchedAt,
        serial: payload.serial,
      );
    } catch (error, stack) {
      AppLogger().warning(
        'OfficialNotificationService: cached feed failed verification',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return const OfficialNotificationFeed();
    }
  }

  /// Whether enough time passed since the last GitHub request.
  static bool isCheckDue(DateTime? lastCheck, DateTime now) =>
      lastCheck == null ||
      now.isBefore(lastCheck) ||
      now.difference(lastCheck) >= checkInterval;

  /// Fetches the public feed, caches it and shows a local notification for the
  /// newest announcement that has not been delivered yet.
  ///
  /// Network and feed failures return the cached feed with [failed] set; they
  /// never throw and never erase the last good copy.
  static Future<OfficialNotificationFeed> refresh(
    SettingsProvider settings, {
    bool force = false,
    http.Client? client,
    DateTime? now,
    Map<String, String>? trustedKeys,
    bool? allowUnsignedMigration,
  }) async {
    final cached = await loadCached(
      settings,
      trustedKeys: trustedKeys,
      allowUnsignedMigration: allowUnsignedMigration,
    );
    // The first usable fetch only fills the inbox: notifying about a notice
    // that predates the install would be a stale alert.
    final firstFeed =
        cached.fetchedAt == null &&
        cached.items.isEmpty &&
        cached.serial == null;
    final keys = trustedKeys ?? officialFeedPublicKeys;
    final allowMigration =
        allowUnsignedMigration ?? officialFeedUnsignedMigrationAllowed;
    final current = (now ?? DateTime.now()).toUtc();
    if (!force &&
        !isCheckDue(settings.officialNotificationsLastCheckAt, current)) {
      return cached;
    }
    // Record the attempt even when it fails: a device without network must not
    // retry on every resume or every inbox open.
    await settings.markOfficialNotificationsChecked(current);
    try {
      final channelBase = OfficialChannel.normalizeBaseUrl(
        settings.officialChannelBaseUrl,
      );
      final Object? decoded;
      if (channelBase.isNotEmpty) {
        decoded = await SgiHttp.getJson(
          OfficialChannel.fileUri(channelBase, gistFileName),
          headers: OfficialChannel.freshHeaders,
          timeout: requestTimeout,
          maxBytes: maxFeedBytes,
          client: client,
        );
      } else {
        final data = await SgiHttp.getJson(
          _gistsUri,
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
          timeout: requestTimeout,
          maxBytes: 2 * 1024 * 1024,
          client: client,
        );
        final feedUrl = findFeedUrl(data);
        // The API answered but no feed is published yet (or the gist was
        // removed). Keep the last cache instead of calling the device offline;
        // publish an empty notifications list to clear the inbox deliberately.
        if (feedUrl == null) return cached;
        // The gist list does not include the file content; read the file itself.
        decoded = await SgiHttp.getJson(
          feedUrl,
          headers: OfficialChannel.freshHeaders,
          timeout: requestTimeout,
          maxBytes: maxFeedBytes,
          client: client,
        );
      }
      final verified = await SignedFeedVerifier.verify(
        decoded,
        trustedKeys: keys,
        allowUnsignedMigration: allowMigration,
        now: current,
      );
      if (cached.serial != null) {
        final serial = verified.serial;
        if (serial == null) {
          throw const FormatException(
            'The notification feed lost its signed serial.',
          );
        }
        if (serial < cached.serial!) {
          throw const FormatException(
            'The signed notification feed is older than the cache.',
          );
        }
        final cachedPayload = _cachedPayload(settings);
        if (serial == cached.serial! &&
            cachedPayload != null &&
            cachedPayload != verified.payload) {
          throw const FormatException(
            'The signed notification feed reused a serial with new content.',
          );
        }
      }
      final items = parseFeed(verified.payload);
      final content = jsonEncode(decoded);
      await settings.cacheOfficialNotifications(content, fetchedAt: current);
      await settings.pruneOfficialNotificationIds(items.map((item) => item.id));
      await _deliverNewest(settings, items, silent: firstFeed);
      return OfficialNotificationFeed(
        items: items,
        fetchedAt: current,
        serial: verified.serial,
      );
    } catch (error, stack) {
      AppLogger().warning(
        'OfficialNotificationService: could not read the announcement feed',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return cached.copyWith(failed: true);
    }
  }

  /// Raw URL of the newest public gist whose description matches, or null.
  @visibleForTesting
  static Uri? findFeedUrl(Object? data) => OfficialChannel.newestGistFileUrl(
    data,
    description: gistDescription,
    fileName: gistFileName,
  );

  /// Validates and decodes the feed. Invalid entries are skipped; a feed made
  /// only of invalid entries throws so a typo never wipes the cached copy.
  @visibleForTesting
  static List<OfficialNotification> parseFeed(String raw) {
    final decoded = jsonDecode(raw);
    final Object? rawItems;
    if (decoded is List) {
      rawItems = decoded;
    } else if (decoded is Map) {
      rawItems = decoded['notifications'];
    } else {
      rawItems = null;
    }
    if (rawItems is! List) {
      throw const FormatException('The notifications feed has no list.');
    }

    final items = <OfficialNotification>[];
    final ids = <String>{};
    for (final entry in rawItems) {
      if (entry is! Map) continue;
      final id = _text(entry['id'], maxIdLength, singleLine: true);
      final title = _text(entry['title'], maxTitleLength, singleLine: true);
      final body = _text(entry['body'], maxBodyLength);
      if (id.isEmpty || title.isEmpty || body.isEmpty || !ids.add(id)) continue;
      final rawDate = DateTime.tryParse(entry['publishedAt']?.toString() ?? '');
      items.add(
        OfficialNotification(
          id: id,
          title: title,
          body: body,
          publishedAt: rawDate?.toUtc(),
          type: _type(entry['type']),
          url: _httpsUrl(entry['url']),
        ),
      );
    }
    if (rawItems.isNotEmpty && items.isEmpty) {
      throw const FormatException(
        'The notifications feed has no valid entries.',
      );
    }
    items.sort((a, b) {
      final aDate = a.publishedAt;
      final bDate = b.publishedAt;
      if (aDate == null && bDate == null) return a.id.compareTo(b.id);
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
    return items.take(maxItems).toList(growable: false);
  }

  static OfficialNotificationType _type(Object? value) {
    return switch (value?.toString().toLowerCase()) {
      'update' => OfficialNotificationType.update,
      'warning' => OfficialNotificationType.warning,
      _ => OfficialNotificationType.info,
    };
  }

  static Uri? _httpsUrl(Object? value) {
    final raw = value?.toString().trim() ?? '';
    if (raw.isEmpty || raw.length > maxUrlLength) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  static String _text(Object? value, int maxLength, {bool singleLine = false}) {
    var text = value?.toString().trim() ?? '';
    // Keep line breaks in the body; strip control characters that would break
    // the layout or the local notification.
    text = text.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');
    if (singleLine) text = text.replaceAll(RegExp(r'\s+'), ' ');
    text = text.trim();
    return _truncate(text, maxLength);
  }

  static String _truncate(String text, int maxLength) {
    final runes = text.runes;
    if (runes.length <= maxLength) return text;
    final buffer = StringBuffer();
    var count = 0;
    for (final rune in runes) {
      if (count >= maxLength - 1) break;
      buffer.writeCharCode(rune);
      count++;
    }
    return '${buffer.toString().trimRight()}…';
  }

  static String? _cachedPayload(SettingsProvider settings) {
    final raw = settings.officialNotificationsCache;
    if (raw.isEmpty) return null;
    try {
      return SignedFeedVerifier.inspect(raw).payload;
    } on FormatException {
      return null;
    }
  }

  static Future<void> _deliverNewest(
    SettingsProvider settings,
    List<OfficialNotification> items, {
    bool silent = false,
  }) async {
    if (items.isEmpty) return;
    final notified = settings.officialNotificationNotifiedIds;
    final pending = items
        .where((item) => !notified.contains(item.id))
        .toList(growable: false);
    // Delivered means the notice arrived in the inbox. Notified means a local
    // notification was actually shown; the two are tracked separately so a
    // missing permission does not silently swallow the tray alert.
    await settings.markOfficialNotificationsDelivered(
      items.map((item) => item.id),
    );
    if (pending.isEmpty) return;
    if (silent) {
      await settings.markOfficialNotificationsNotified(
        pending.map((item) => item.id),
      );
      return;
    }
    if (!settings.notificationsEnabled) return;
    final newest = pending.first;
    try {
      final shown = await NotificationService.showInstantNotification(
        title: newest.title,
        body: _shortenBody(newest.body),
        payload: NotificationService.officialNotificationsPayload,
      );
      if (shown) {
        await settings.markOfficialNotificationsNotified(
          pending.map((item) => item.id),
        );
      }
    } catch (error, stack) {
      // A missing notification permission must not discard the cached feed.
      AppLogger().warning(
        'OfficialNotificationService: could not show the local notice',
        category: LogCategory.notification,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
    }
  }

  static String _shortenBody(String body) {
    final clean = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return _truncate(clean, 180);
  }
}

/// Result of a read or refresh, including the offline state of the UI.
class OfficialNotificationFeed {
  final List<OfficialNotification> items;
  final DateTime? fetchedAt;
  final bool failed;

  /// Signed envelope serial, when the feed was signed. Used to reject a
  /// replay of an older feed than the one already cached.
  final int? serial;

  const OfficialNotificationFeed({
    this.items = const [],
    this.fetchedAt,
    this.failed = false,
    this.serial,
  });

  OfficialNotificationFeed copyWith({
    List<OfficialNotification>? items,
    DateTime? fetchedAt,
    bool? failed,
    int? serial,
  }) {
    return OfficialNotificationFeed(
      items: items ?? this.items,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      failed: failed ?? this.failed,
      serial: serial ?? this.serial,
    );
  }
}
