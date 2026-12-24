// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../providers/settings_provider.dart';
import '../utils/logging.dart';
import '../config/official_feed_keys.dart';
import 'network/sgi_http.dart';
import 'official_channel.dart';
import 'signed_feed.dart';

/// Policy declared by the signed update manifest.
enum UpdatePolicyLevel { optional, recommended, mandatory }

/// Effective action for the installed build.
enum UpdateAction { upToDate, optional, recommended, mandatory }

class UpdatePolicyException implements Exception {
  final String message;

  const UpdatePolicyException(this.message);

  @override
  String toString() => message;
}

/// Verified update manifest signed with Ed25519 (SignedEnvelope schema 1).
class SignedUpdateManifest {
  final String schemaVersion;
  final String channel;
  final String latestVersion;
  final int latestBuild;
  final String minSupportedVersion;
  final int minSupportedBuild;
  final UpdatePolicyLevel policy;
  final DateTime? mandatoryFrom;
  final String downloadUrl;
  final int sizeBytes;
  final String sha256;
  final String notes;
  final String reason;
  final DateTime? publishedAt;
  final String? apkAssetName;
  final String packageName;
  final String signerSha256;
  final Set<int> revokedVersionCodes;
  final int? serial;

  const SignedUpdateManifest({
    this.schemaVersion = '1',
    required this.channel,
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedVersion,
    required this.minSupportedBuild,
    required this.policy,
    this.mandatoryFrom,
    required this.downloadUrl,
    required this.sizeBytes,
    required this.sha256,
    this.notes = '',
    this.reason = '',
    this.publishedAt,
    this.apkAssetName,
    required this.packageName,
    required this.signerSha256,
    this.revokedVersionCodes = const <int>{},
    this.serial,
  });
}

/// Result of a cached or freshly signed update manifest check.
class UpdatePolicyState {
  final SignedUpdateManifest? manifest;
  final int? serial;
  final DateTime? fetchedAt;
  final bool failed;
  final String? rawPayload;

  const UpdatePolicyState({
    this.manifest,
    this.serial,
    this.fetchedAt,
    this.failed = false,
    this.rawPayload,
  });

  UpdatePolicyState copyWith({bool? failed}) => UpdatePolicyState(
    manifest: manifest,
    serial: serial,
    fetchedAt: fetchedAt,
    failed: failed ?? this.failed,
    rawPayload: rawPayload,
  );
}

/// Reads and verifies the signed update policy manifest from a public gist.
///
/// Matches the signed-feed format: Ed25519 SignedEnvelope schema 1,
/// monotonic serial anti-replay and strict manifest validation. Any invalid,
/// unsigned or unknown-key manifest is ignored; cached manifests are verified
/// again before being used and a newer serial cannot downgrade to an older
/// one. Mandatory updates cannot be disabled by the user.
abstract final class UpdatePolicyService {
  static const String gistOwner = 'Sergiio12';
  static const String gistDescription = 'SGI update manifest';
  static const String gistFileName = 'update-manifest.json';
  static const String expectedPackageName = 'es.sgi.system';

  /// SHA-256 of the official SGI Android release signing certificate.
  ///
  /// Pinning it in the app means a compromised channel-signing key still
  /// cannot make SGI offer an APK signed by another key; Android would reject
  /// that APK as an update, but pinning fails earlier and visibly. Rotating the
  /// release certificate requires shipping a new app build with this value.
  static const String officialSignerSha256 =
      'fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed';
  static const Duration checkInterval = Duration(hours: 6);

  /// Maximum time a user may postpone installing a pending update before the
  /// app locks with a non-dismissible modal.
  static const Duration pendingUpdateGracePeriod = Duration(hours: 24);
  static const Duration requestTimeout = Duration(seconds: 12);
  static const int maxFeedBytes = 128 * 1024;

  /// Upper bound for a signed update file. A manifest claiming more is
  /// rejected before a download can fill the device.
  static const int maxUpdateBytes = 512 * 1024 * 1024;

  /// Subdirectory under the app's temporary directory that holds verified
  /// downloads. Android's FileProvider exposes only this folder.
  static const String updateDirectoryName = 'sgi_updates';

  static final Uri _gistsUri = Uri.parse(
    'https://api.github.com/users/$gistOwner/gists?per_page=100',
  );

  static final RegExp _versionPattern = RegExp(r'^\d+(\.\d+){0,3}(?:[-+].*)?$');
  static final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
  static final RegExp _channelPattern = RegExp(r'^[a-z0-9_-]{1,32}$');

  static bool isCheckDue(DateTime? lastCheck, DateTime now) =>
      lastCheck == null ||
      now.isBefore(lastCheck) ||
      now.difference(lastCheck) >= checkInterval;

  static int? compareVersions(String a, String b) {
    List<int>? core(String raw) {
      final base = raw.trim().split(RegExp(r'[-+]')).first;
      if (base.isEmpty) return null;
      final parts = base.split('.');
      if (parts.isEmpty || parts.length > 4) return null;
      final out = <int>[];
      for (final part in parts) {
        if (part.isEmpty || !RegExp(r'^\d+$').hasMatch(part)) return null;
        final value = int.tryParse(part);
        if (value == null) return null;
        out.add(value);
      }
      return out;
    }

    final left = core(a);
    final right = core(b);
    if (left == null || right == null) return null;
    final length = left.length > right.length ? left.length : right.length;
    for (var i = 0; i < length; i++) {
      final l = i < left.length ? left[i] : 0;
      final r = i < right.length ? right[i] : 0;
      if (l != r) return l.compareTo(r);
    }
    return 0;
  }

  static bool _validVersion(String value) =>
      value.isNotEmpty &&
      value.length <= 40 &&
      value.trim() == value &&
      _versionPattern.hasMatch(value) &&
      compareVersions(value, value) != null;

  @visibleForTesting
  static SignedUpdateManifest parseManifest(String payload, {int? serial}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException {
      throw const UpdatePolicyException('El manifiesto no es JSON válido.');
    }
    if (decoded is! Map) {
      throw const UpdatePolicyException('El manifiesto no es un objeto JSON.');
    }
    final schema = decoded['schema'];
    if (schema != 1) {
      throw UpdatePolicyException(
        'Schema de manifiesto no soportado: $schema.',
      );
    }
    final channel = decoded['channel']?.toString().trim() ?? '';
    if (!_channelPattern.hasMatch(channel)) {
      throw const UpdatePolicyException('Canal de manifiesto no válido.');
    }
    final latestVersion = decoded['latestVersion']?.toString() ?? '';
    final minSupportedVersion =
        decoded['minSupportedVersion']?.toString() ?? '';
    if (!_validVersion(latestVersion) || !_validVersion(minSupportedVersion)) {
      throw const UpdatePolicyException('Versión de manifiesto no válida.');
    }
    final latestBuild = decoded['latestBuild'];
    final minSupportedBuild = decoded['minSupportedBuild'];
    final sizeBytes = decoded['sizeBytes'];
    if (latestBuild is! int ||
        latestBuild <= 0 ||
        minSupportedBuild is! int ||
        minSupportedBuild < 0 ||
        minSupportedBuild > latestBuild ||
        sizeBytes is! int ||
        sizeBytes <= 0 ||
        sizeBytes > maxUpdateBytes) {
      throw const UpdatePolicyException(
        'Builds o tamaño de manifiesto no válidos.',
      );
    }
    if ((compareVersions(minSupportedVersion, latestVersion) ?? 0) > 0) {
      throw const UpdatePolicyException(
        'minSupportedVersion no puede superar a latestVersion.',
      );
    }
    final policyRaw =
        decoded['policy']?.toString().trim().toLowerCase() ?? 'optional';
    final UpdatePolicyLevel policy;
    switch (policyRaw) {
      case 'optional':
        policy = UpdatePolicyLevel.optional;
      case 'recommended':
        policy = UpdatePolicyLevel.recommended;
      case 'mandatory':
        policy = UpdatePolicyLevel.mandatory;
      default:
        throw UpdatePolicyException('Política desconocida: $policyRaw.');
    }
    final mandatoryRaw = decoded['mandatoryFrom']?.toString().trim() ?? '';
    final mandatoryFrom = mandatoryRaw.isEmpty
        ? null
        : DateTime.tryParse(mandatoryRaw)?.toUtc();
    if (mandatoryRaw.isNotEmpty && mandatoryFrom == null) {
      throw const UpdatePolicyException('mandatoryFrom no es ISO-8601 válido.');
    }
    final downloadUrl = decoded['downloadUrl']?.toString().trim() ?? '';
    final uri = Uri.tryParse(downloadUrl);
    if (downloadUrl.length > 500 ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        RegExp(r'\s').hasMatch(downloadUrl)) {
      throw const UpdatePolicyException(
        'downloadUrl debe ser una URL https válida.',
      );
    }
    final sha256 = decoded['sha256']?.toString().toLowerCase() ?? '';
    if (!_sha256Pattern.hasMatch(sha256)) {
      throw const UpdatePolicyException(
        'sha256 debe tener 64 hex en minúscula.',
      );
    }
    final packageName = decoded['packageName']?.toString() ?? '';
    if (packageName != expectedPackageName) {
      throw const UpdatePolicyException(
        'packageName del manifiesto no es el de SGI.',
      );
    }
    final signerSha256 =
        decoded['signerSha256']?.toString().toLowerCase() ?? '';
    if (!_sha256Pattern.hasMatch(signerSha256)) {
      throw const UpdatePolicyException(
        'signerSha256 debe tener 64 hex en minúscula.',
      );
    }
    if (signerSha256 != officialSignerSha256) {
      throw const UpdatePolicyException(
        'signerSha256 no coincide con el certificado oficial de SGI.',
      );
    }
    final revokedRaw = decoded['revokedVersionCodes'];
    if (revokedRaw is! List) {
      throw const UpdatePolicyException(
        'revokedVersionCodes debe ser una lista.',
      );
    }
    final revokedVersionCodes = <int>{};
    for (final entry in revokedRaw) {
      if (entry is! int || entry <= 0 || entry >= latestBuild) {
        throw const UpdatePolicyException(
          'revokedVersionCodes contiene un build no válido.',
        );
      }
      if (!revokedVersionCodes.add(entry)) {
        throw const UpdatePolicyException(
          'revokedVersionCodes contiene un build duplicado.',
        );
      }
    }
    final notes = decoded['notes']?.toString() ?? '';
    final reason = decoded['reason']?.toString().trim() ?? '';
    if (notes.length > 4000 || reason.length > 120) {
      throw const UpdatePolicyException('Notas o motivo demasiado largos.');
    }
    final publishedRaw = decoded['publishedAt']?.toString().trim() ?? '';
    final publishedAt = publishedRaw.isEmpty
        ? null
        : DateTime.tryParse(publishedRaw)?.toUtc();
    if (publishedRaw.isNotEmpty && publishedAt == null) {
      throw const UpdatePolicyException('publishedAt no es ISO-8601 válido.');
    }
    final assetRaw = decoded['apkAssetName']?.toString().trim();
    if (assetRaw != null &&
        assetRaw.isNotEmpty &&
        (assetRaw.length > 160 ||
            assetRaw.contains('/') ||
            assetRaw.contains(r'\') ||
            assetRaw.contains('..') ||
            RegExp(r'\s').hasMatch(assetRaw))) {
      throw const UpdatePolicyException('apkAssetName no es válido.');
    }
    return SignedUpdateManifest(
      schemaVersion: '1',
      channel: channel,
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      minSupportedVersion: minSupportedVersion,
      minSupportedBuild: minSupportedBuild,
      policy: policy,
      mandatoryFrom: mandatoryFrom,
      downloadUrl: downloadUrl,
      sizeBytes: sizeBytes,
      sha256: sha256,
      notes: notes.trim(),
      reason: reason,
      publishedAt: publishedAt,
      apkAssetName: assetRaw == null || assetRaw.isEmpty ? null : assetRaw,
      packageName: packageName,
      signerSha256: signerSha256,
      revokedVersionCodes: Set<int>.unmodifiable(revokedVersionCodes),
      serial: serial,
    );
  }

  static UpdateAction decide({
    required int installedBuild,
    required String installedVersion,
    required SignedUpdateManifest manifest,
    DateTime? now,
  }) {
    if (manifest.revokedVersionCodes.contains(installedBuild)) {
      return UpdateAction.mandatory;
    }
    final versionCmp = compareVersions(
      installedVersion,
      manifest.latestVersion,
    );
    if (installedBuild >= manifest.latestBuild ||
        (versionCmp != null && versionCmp > 0)) {
      return UpdateAction.upToDate;
    }
    if (installedBuild < manifest.minSupportedBuild) {
      return UpdateAction.mandatory;
    }
    if (manifest.policy == UpdatePolicyLevel.mandatory) {
      return UpdateAction.mandatory;
    }
    final from = manifest.mandatoryFrom;
    if (from != null &&
        !(now ?? DateTime.now()).toUtc().isBefore(from.toUtc())) {
      return UpdateAction.mandatory;
    }
    if (manifest.policy == UpdatePolicyLevel.recommended) {
      return UpdateAction.recommended;
    }
    return UpdateAction.optional;
  }

  /// Checks the downloaded APK bytes against the signed size and SHA-256.
  static Future<void> verifyDownloadedBytes(
    List<int> bytes,
    SignedUpdateManifest manifest,
  ) async {
    if (bytes.length != manifest.sizeBytes) {
      throw UpdatePolicyException(
        'Tamaño de descarga incorrecto: ${bytes.length} != ${manifest.sizeBytes}.',
      );
    }
    final digest = await Sha256().hash(bytes);
    if (_hexDigest(digest) != manifest.sha256.toLowerCase()) {
      throw const UpdatePolicyException('SHA-256 de la descarga incorrecto.');
    }
  }

  static String _hexDigest(Hash hash) =>
      hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static String _updateFileName(SignedUpdateManifest manifest) {
    final asset = manifest.apkAssetName;
    if (asset != null &&
        !asset.startsWith('.') &&
        RegExp(r'^[A-Za-z0-9._-]{1,160}$').hasMatch(asset)) {
      return asset;
    }
    return 'sgi-update-${manifest.latestBuild}.bin';
  }

  /// Downloads the signed update, checks its size and SHA-256 and returns the
  /// verified local file.
  ///
  /// Bytes go to a private temporary `.part` file and are renamed to the
  /// asset name only after both checks pass; a mismatch deletes the partial
  /// download and throws [UpdatePolicyException].
  static Future<File> downloadUpdate(
    SignedUpdateManifest manifest, {
    http.Client? client,
    Directory? directory,
    Duration connectTimeout = const Duration(seconds: 30),
    Duration idleTimeout = const Duration(seconds: 30),
    Future<bool> Function(File file)? verifyFile,
  }) async {
    final uri = Uri.tryParse(manifest.downloadUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const UpdatePolicyException(
        'downloadUrl debe ser una URL https válida.',
      );
    }
    final root = directory ?? await getTemporaryDirectory();
    final updatesDir = Directory(p.join(root.path, updateDirectoryName));
    if (await updatesDir.exists()) {
      try {
        await updatesDir.delete(recursive: true);
      } catch (_) {
        // A previous file still open by the installer is left alone; the
        // partial download below is overwritten anyway.
      }
    }
    await updatesDir.create(recursive: true);
    final partial = File(p.join(updatesDir.path, '.download.part'));
    final target = File(p.join(updatesDir.path, _updateFileName(manifest)));
    try {
      final written = await SgiHttp.downloadToFile(
        uri,
        file: partial,
        maxBytes: manifest.sizeBytes,
        timeout: connectTimeout,
        idleTimeout: idleTimeout,
        client: client,
      );
      if (written != manifest.sizeBytes) {
        throw UpdatePolicyException(
          'Tamaño de descarga incorrecto: '
          '$written != ${manifest.sizeBytes}.',
        );
      }
      final hashSink = Sha256().newHashSink();
      await for (final chunk in partial.openRead()) {
        hashSink.add(chunk);
      }
      hashSink.close();
      final digest = await hashSink.hash();
      if (_hexDigest(digest) != manifest.sha256.toLowerCase()) {
        throw const UpdatePolicyException('SHA-256 de la descarga incorrecto.');
      }
      if (verifyFile != null && !await verifyFile(partial)) {
        throw const UpdatePolicyException(
          'La APK descargada no supera la verificación de firma.',
        );
      }
      if (await target.exists()) await target.delete();
      return await partial.rename(target.path);
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  /// Raw URL of the newest public gist with the manifest, or null.
  @visibleForTesting
  static Uri? findFeedUrl(Object? data) => OfficialChannel.newestGistFileUrl(
    data,
    description: gistDescription,
    fileName: gistFileName,
  );

  /// Last verified cached manifest, or an empty state if missing/invalid.
  static Future<UpdatePolicyState> loadCached(
    SettingsProvider settings, {
    Map<String, String>? trustedKeys,
  }) async {
    final raw = settings.updateManifestCache;
    final fetchedAt = settings.updateManifestFetchedAt;
    if (raw.isEmpty) return UpdatePolicyState(fetchedAt: fetchedAt);
    final keys = trustedKeys ?? officialFeedPublicKeys;
    try {
      final payload = await SignedFeedVerifier.verify(
        jsonDecode(raw),
        trustedKeys: keys,
        allowUnsignedMigration: false,
      );
      final serial = payload.serial;
      if (serial == null) {
        throw const FormatException(
          'The update manifest lost its signed serial.',
        );
      }
      final manifest = parseManifest(payload.payload, serial: serial);
      return UpdatePolicyState(
        manifest: manifest,
        serial: serial,
        fetchedAt: fetchedAt,
        rawPayload: payload.payload,
      );
    } catch (error, stack) {
      AppLogger().warning(
        'UpdatePolicyService: cached manifest failed verification',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return UpdatePolicyState(fetchedAt: fetchedAt);
    }
  }

  /// Fetches, verifies and caches the signed update manifest.
  ///
  /// Network, signature or validation failures return the last verified cached
  /// manifest (with [failed] set) and never throw or erase the cache.
  static Future<UpdatePolicyState> refresh(
    SettingsProvider settings, {
    bool force = false,
    http.Client? client,
    DateTime? now,
    Map<String, String>? trustedKeys,
  }) async {
    final cached = await loadCached(settings, trustedKeys: trustedKeys);
    final current = (now ?? DateTime.now()).toUtc();
    if (!force && !isCheckDue(settings.lastUpdateManifestCheckAt, current)) {
      return cached;
    }
    await settings.markUpdateManifestChecked(current);
    final keys = trustedKeys ?? officialFeedPublicKeys;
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
        if (feedUrl == null) return cached;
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
        allowUnsignedMigration: false,
        now: current,
      );
      final serial = verified.serial;
      if (serial == null) {
        throw const FormatException(
          'The update manifest lost its signed serial.',
        );
      }
      if (cached.serial != null) {
        if (serial < cached.serial!) {
          throw const FormatException(
            'The signed update manifest is older than the cache.',
          );
        }
        if (serial == cached.serial! &&
            cached.rawPayload != null &&
            cached.rawPayload != verified.payload) {
          throw const FormatException(
            'The signed update manifest reused a serial with new content.',
          );
        }
      }
      final manifest = parseManifest(verified.payload, serial: serial);
      final content = jsonEncode(decoded);
      await settings.cacheUpdateManifest(content, fetchedAt: current);
      await settings.markUpdateManifestSerial(serial);
      return UpdatePolicyState(
        manifest: manifest,
        serial: serial,
        fetchedAt: current,
        rawPayload: verified.payload,
      );
    } catch (error, stack) {
      AppLogger().warning(
        'UpdatePolicyService: could not read the update manifest',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return cached.copyWith(failed: true);
    }
  }
}
