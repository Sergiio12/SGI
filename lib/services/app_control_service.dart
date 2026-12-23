// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/official_feed_keys.dart';
import '../providers/settings_provider.dart';
import '../utils/logging.dart';
import 'network/sgi_http.dart';
import 'official_channel.dart';
import 'signed_feed.dart';

/// Verified remote control state signed in channel/app-config.json.
class RemoteAppControl {
  final bool maintenance;
  final String maintenanceMessage;
  final Set<String> disabledModules;
  final DateTime? updatedAt;
  final int? serial;
  final String rawPayload;

  const RemoteAppControl({
    this.maintenance = false,
    this.maintenanceMessage = '',
    this.disabledModules = const <String>{},
    this.updatedAt,
    this.serial,
    this.rawPayload = '',
  });

  static const RemoteAppControl allowAll = RemoteAppControl();

  bool isModuleEnabled(String id) =>
      id == 'dashboard' || !disabledModules.contains(id);
}

/// Reads, verifies and caches the owner-signed remote app control.
///
/// The payload is small and lives in the same original repository channel as
/// the update manifest. Ed25519 signature, serial anti-replay and fail-open
/// behaviour (network or validation errors keep the last valid cached state,
/// or allow all when there is no valid cache) mirror the update policy.
abstract final class AppControlService {
  static const String fileName = 'app-config.json';
  static const Duration checkInterval = Duration(minutes: 10);

  /// A cached signed control must not keep the app locked forever when the
  /// channel cannot be reached. Online refreshes renew this window every 10 min.
  static const Duration maxCacheAge = Duration(hours: 72);
  static const Duration requestTimeout = Duration(seconds: 12);
  static const int maxFeedBytes = 128 * 1024;
  static const int maxMaintenanceMessage = 500;

  static const Set<String> knownModules = <String>{
    'dashboard',
    'calendar',
    'tasks',
    'projects',
    'goals',
    'notes',
    'diary',
    'finance',
    'trips',
    'parking',
    'media',
    'games',
    'books',
    'medications',
    'gym',
  };

  /// Last verified control shared with the gate and home navigation.
  static final ValueNotifier<RemoteAppControl> current =
      ValueNotifier<RemoteAppControl>(RemoteAppControl.allowAll);

  /// Drops the live policy when the channel or all local settings are reset.
  static void resetToAllowAll() {
    current.value = RemoteAppControl.allowAll;
  }

  static bool isCheckDue(DateTime? last, DateTime now) =>
      last == null ||
      now.isBefore(last) ||
      now.difference(last) >= checkInterval;

  @visibleForTesting
  static RemoteAppControl parsePayload(
    String payload, {
    int? serial,
    String rawPayload = '',
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException {
      throw const FormatException('App control payload is not valid JSON.');
    }
    if (decoded is! Map) {
      throw const FormatException('App control payload is not an object.');
    }
    if (decoded['schema'] != 1) {
      throw FormatException(
        'Unsupported app control schema: ${decoded['schema']}',
      );
    }
    final maintenanceRaw = decoded['maintenance'];
    if (maintenanceRaw != null && maintenanceRaw is! bool) {
      throw const FormatException('App control maintenance must be boolean.');
    }
    final maintenance = maintenanceRaw == true;
    final message = (decoded['maintenanceMessage']?.toString() ?? '').trim();
    if (message.length > maxMaintenanceMessage) {
      throw const FormatException('App control maintenance message too long.');
    }
    if (maintenance && message.isEmpty) {
      throw const FormatException(
        'App control maintenance requires a message.',
      );
    }
    final disabled = <String>{};
    final disabledRaw = decoded['disabledModules'];
    if (disabledRaw != null) {
      if (disabledRaw is! List) {
        throw const FormatException(
          'App control disabledModules must be a list.',
        );
      }
      for (final item in disabledRaw) {
        if (item is! String) {
          throw const FormatException(
            'App control module ids must be strings.',
          );
        }
        final id = item.trim();
        if (id.isEmpty) continue;
        if (id == 'dashboard' || !knownModules.contains(id)) {
          throw FormatException('App control module is not disableable: $id');
        }
        disabled.add(id);
      }
    }
    final updatedRaw = decoded['updatedAt']?.toString().trim() ?? '';
    final updatedAt = updatedRaw.isEmpty ? null : DateTime.tryParse(updatedRaw);
    if (updatedRaw.isNotEmpty && updatedAt == null) {
      throw const FormatException('App control updatedAt is invalid.');
    }
    return RemoteAppControl(
      maintenance: maintenance,
      maintenanceMessage: message,
      disabledModules: Set<String>.unmodifiable(disabled),
      updatedAt: updatedAt?.toUtc(),
      serial: serial,
      rawPayload: rawPayload.isNotEmpty ? rawPayload : payload,
    );
  }

  /// Last verified cached app control, or allow-all when missing/invalid/stale.
  static Future<RemoteAppControl> loadCached(
    SettingsProvider settings, {
    Map<String, String>? trustedKeys,
    DateTime? now,
  }) async {
    final raw = settings.appControlCache;
    if (raw.isEmpty) return RemoteAppControl.allowAll;
    try {
      final verified = await SignedFeedVerifier.verify(
        jsonDecode(raw),
        trustedKeys: trustedKeys ?? officialFeedPublicKeys,
        allowUnsignedMigration: false,
      );
      final serial = verified.serial;
      if (serial == null) {
        throw const FormatException('App control lost its signed serial.');
      }
      final cachedAt = settings.appControlCachedAt;
      final current = (now ?? DateTime.now()).toUtc();
      final stale =
          cachedAt == null ||
          current.isBefore(cachedAt) ||
          current.difference(cachedAt) > maxCacheAge;
      if (stale) {
        // Keep the verified serial/payload for anti-replay on the next fetch,
        // but do not let an expired maintenance flag keep blocking the app.
        return RemoteAppControl(serial: serial, rawPayload: verified.payload);
      }
      return parsePayload(
        verified.payload,
        serial: serial,
        rawPayload: verified.payload,
      );
    } catch (error, stack) {
      AppLogger().warning(
        'AppControlService: cached app control failed verification',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return RemoteAppControl.allowAll;
    }
  }

  /// Fetches, verifies and caches the signed control. Never throws.
  static Future<RemoteAppControl> refresh(
    SettingsProvider settings, {
    bool force = false,
    http.Client? client,
    DateTime? now,
    Map<String, String>? trustedKeys,
  }) async {
    final currentTime = (now ?? DateTime.now()).toUtc();
    final cached = await loadCached(
      settings,
      trustedKeys: trustedKeys,
      now: currentTime,
    );
    // Apply the verified cache before any network work. A due check on cold
    // start can otherwise leave a cached maintenance lock unapplied for the
    // duration of the HTTP timeout.
    current.value = cached;
    if (!force && !isCheckDue(settings.lastAppControlCheckAt, currentTime)) {
      return cached;
    }
    await settings.markAppControlChecked(currentTime);
    final channelBase = OfficialChannel.normalizeBaseUrl(
      settings.officialChannelBaseUrl,
    );
    // Legacy Gists have no app-config channel: keep the cached/default state.
    if (channelBase.isEmpty) {
      current.value = cached;
      return cached;
    }
    try {
      final decoded = await SgiHttp.getJson(
        OfficialChannel.fileUri(channelBase, fileName),
        headers: OfficialChannel.freshHeaders,
        timeout: requestTimeout,
        maxBytes: maxFeedBytes,
        client: client,
      );
      final verified = await SignedFeedVerifier.verify(
        decoded,
        trustedKeys: trustedKeys ?? officialFeedPublicKeys,
        allowUnsignedMigration: false,
        now: currentTime,
      );
      final serial = verified.serial;
      if (serial == null) {
        throw const FormatException('App control lost its signed serial.');
      }
      final storedSerial = settings.lastAppControlSerial;
      if (serial < storedSerial) {
        throw const FormatException('App control serial is older than stored.');
      }
      if (cached.serial != null) {
        if (serial < cached.serial!) {
          throw const FormatException('App control is older than the cache.');
        }
        if (serial == cached.serial! &&
            cached.rawPayload.isNotEmpty &&
            cached.rawPayload != verified.payload) {
          throw const FormatException(
            'App control reused a serial with different content.',
          );
        }
      }
      final control = parsePayload(
        verified.payload,
        serial: serial,
        rawPayload: verified.payload,
      );
      await settings.cacheAppControl(
        jsonEncode(decoded),
        serial: serial,
        checkedAt: currentTime,
      );
      current.value = control;
      return control;
    } catch (error, stack) {
      AppLogger().warning(
        'AppControlService: could not refresh remote app control',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      current.value = cached;
      return cached;
    }
  }
}
