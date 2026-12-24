// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/app_update_service.dart';
import 'package:second_brain/services/official_channel.dart';
import 'package:second_brain/services/official_notification_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/services/update_policy_service.dart';

import '../helpers/in_memory_storage_engine.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/signed_feed_fixture.dart';

const String _base = 'https://canal.example.com/sgi';

Future<SettingsProvider> _provider() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final provider = SettingsProvider(
    storage: SettingsStorage(InMemoryStorageEngine()),
    secureStore: MemorySecureValueStore(),
  );
  await provider.load();
  await provider.setNotificationsEnabled(false);
  return provider;
}

Map<String, dynamic> _manifestPayload() => {
  'schema': 1,
  'channel': 'stable',
  'latestVersion': '7.2.0',
  'latestBuild': 2000,
  'minSupportedVersion': '7.0.0',
  'minSupportedBuild': 1000,
  'policy': 'optional',
  'downloadUrl': '$_base/apk/SGI-7.2.0.apk',
  'sizeBytes': 12,
  'sha256': 'a' * 64,
  'notes': 'Notas',
  'reason': 'Motivo',
  'publishedAt': '2026-12-14T10:00:00Z',
  'apkAssetName': 'SGI-7.2.0.apk',
  'packageName': 'es.sgi.system',
  'signerSha256': UpdatePolicyService.officialSignerSha256,
  'revokedVersionCodes': const <int>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OfficialChannel URL validation', () {
    test('normalizes trailing slashes and accepts only https or empty', () {
      expect(
        OfficialChannel.normalizeBaseUrl(' https://a.example/sgi/// '),
        'https://a.example/sgi',
      );
      expect(OfficialChannel.isValidBaseUrl(''), isTrue);
      expect(OfficialChannel.isValidBaseUrl('https://a.example/sgi'), isTrue);
      expect(OfficialChannel.isValidBaseUrl('http://a.example/sgi'), isFalse);
      expect(OfficialChannel.isValidBaseUrl('https://'), isFalse);
      expect(OfficialChannel.isValidBaseUrl('https://a.example/s gi'), isFalse);
      expect(
        OfficialChannel.isValidBaseUrl(
          'https://a.example/sgi'.replaceFirst(
            'a.example',
            'user:pass@a.example',
          ),
        ),
        isFalse,
      );
      expect(
        OfficialChannel.isValidBaseUrl('https://a.example/sgi?x=1'),
        isFalse,
      );
      expect(
        OfficialChannel.isValidBaseUrl('https://a.example/sgi#frag'),
        isFalse,
      );
      expect(
        OfficialChannel.isValidBaseUrl('https://a.example/sgi/../other'),
        isFalse,
      );
      expect(
        OfficialChannel.defaultRepositoryBaseUrl,
        'https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel',
      );
      expect(
        OfficialChannel.fileUri(
          'https://a.example/sgi/',
          'notifications.json',
        ).toString(),
        'https://a.example/sgi/notifications.json',
      );
    });
  });

  test(
    'malformed stored channel falls back to the repository channel',
    () async {
      final storage = SettingsStorage(InMemoryStorageEngine());
      await storage.load();
      await storage.setString(
        SettingsProvider.officialChannelBaseUrlKey,
        'http://insecure.example/channel',
      );
      final provider = SettingsProvider(
        storage: storage,
        secureStore: MemorySecureValueStore(),
      );
      await provider.load();
      expect(
        provider.officialChannelBaseUrl,
        OfficialChannel.defaultRepositoryBaseUrl,
      );
      provider.dispose();
    },
  );

  test('self-hosted channel serves notices without touching GitHub', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    await provider.setOfficialChannelBaseUrl(_base);
    final payload = jsonEncode({
      'version': 1,
      'notifications': [
        {
          'id': 'ch1',
          'title': 'Aviso del canal propio',
          'body': 'Sin GitHub ni tokens',
          'publishedAt': '2026-12-14T10:00:00Z',
          'type': 'info',
        },
      ],
    });
    final envelope = await fixture.envelope(payload, serial: 4);
    final requested = <Uri>[];
    final client = MockClient((request) async {
      requested.add(request.url);
      expect(request.url.toString(), '$_base/notifications.json');
      return http.Response.bytes(
        utf8.encode(jsonEncode(envelope)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final feed = await OfficialNotificationService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 14, 12),
    );
    expect(feed.failed, isFalse);
    expect(feed.items.single.title, 'Aviso del canal propio');
    expect(feed.serial, 4);
    expect(requested.single.host, 'canal.example.com');
    provider.dispose();
  });

  test('self-hosted channel serves #MAJOR without GitHub', () async {
    final fixture = await SignedFeedFixture.create();
    final payload = jsonEncode({
      'sha': 'abc123',
      'title': 'Cambio oficial',
      'details': 'Detalles',
      'publishedAt': '2026-12-14T10:00:00Z',
    });
    final envelope = await fixture.envelope(payload, serial: 2);
    final client = MockClient((request) async {
      expect(request.url.toString(), '$_base/announcement.json');
      return http.Response.bytes(
        utf8.encode(jsonEncode(envelope)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final announcement = await AppUpdateService.fetchLatestMajor(
      client: client,
      trustedKeys: fixture.trustedKeys,
      channelBaseUrl: _base,
      minSerial: 2,
      now: DateTime.utc(2026, 12, 14, 12),
    );
    expect(announcement, isNotNull);
    expect(announcement!.title, 'Cambio oficial');
    expect(announcement.serial, 2);
    expect(announcement.url.toString(), _base);
  });

  test('self-hosted channel serves the signed update manifest', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    await provider.setOfficialChannelBaseUrl(_base);
    final envelope = await fixture.envelope(
      jsonEncode(_manifestPayload()),
      serial: 6,
    );
    final client = MockClient((request) async {
      expect(request.url.toString(), '$_base/update-manifest.json');
      return http.Response.bytes(
        utf8.encode(jsonEncode(envelope)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final state = await UpdatePolicyService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 14, 12),
    );
    expect(state.failed, isFalse);
    expect(state.serial, 6);
    expect(state.manifest?.latestVersion, '7.2.0');
    expect(state.manifest?.downloadUrl, '$_base/apk/SGI-7.2.0.apk');
    provider.dispose();
  });

  test(
    'changing the channel backend clears cached feeds and serials',
    () async {
      final provider = await _provider();
      await provider.cacheOfficialNotifications(
        '{"old":true}',
        fetchedAt: DateTime.utc(2026, 12, 14),
      );
      await provider.cacheUpdateManifest(
        '{"old":true}',
        fetchedAt: DateTime.utc(2026, 12, 14),
      );
      await provider.markUpdateManifestSerial(9);
      await provider.cacheAppControl(
        '{"old":true}',
        serial: 4,
        checkedAt: DateTime.utc(2026, 12, 14),
      );
      await provider.setOfficialChannelBaseUrl(_base);
      expect(provider.officialChannelBaseUrl, _base);
      expect(provider.officialNotificationsCache, isEmpty);
      expect(provider.updateManifestCache, isEmpty);
      expect(provider.lastUpdateManifestSerial, 0);
      expect(provider.appControlCache, isEmpty);
      expect(provider.lastAppControlSerial, 0);
      expect(provider.appControlCachedAt, isNull);
      provider.dispose();
    },
  );
}
