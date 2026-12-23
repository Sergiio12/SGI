// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/models/official_notification.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/official_notification_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';

import '../helpers/in_memory_storage_engine.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/signed_feed_fixture.dart';

const String _feed = '''
{
  "version": 1,
  "notifications": [
    {
      "id": "a1",
      "title": "Pautas de medicación",
      "body": "Ya puedes crear pautas con varias horas al día.",
      "publishedAt": "2026-12-10T09:00:00Z",
      "type": "update",
      "url": "https://example.com/update"
    },
    {
      "id": "a2",
      "title": "Festivos por comunidad",
      "body": "Los festivos regionales ya no se mezclan.",
      "publishedAt": "2026-12-09T09:00:00Z",
      "type": "info"
    }
  ]
}
''';

Future<SettingsProvider> _provider() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final provider = SettingsProvider(
    storage: SettingsStorage(InMemoryStorageEngine()),
    secureStore: MemorySecureValueStore(),
  );
  await provider.load();
  await provider.setNotificationsEnabled(false);
  // These tests exercise the legacy GitHub Gist backend explicitly.
  await provider.setOfficialChannelBaseUrl('');
  return provider;
}

const String _feedRawUrl =
    'https://gist.githubusercontent.com/Sergiio12/abc/raw/hash/notifications.json';

http.Client _client(
  String content, {
  int status = 200,
  void Function()? onCall,
}) {
  return MockClient((request) async {
    onCall?.call();
    if (status != 200) return http.Response('error', status);
    // The gist list has no file content; the service reads raw_url next.
    // Response(String) encodes as latin1 unless the headers declare UTF-8;
    // the feed contains accents, so send explicit UTF-8 bytes.
    if (request.url.host == 'gist.githubusercontent.com') {
      return http.Response.bytes(
        utf8.encode(content),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response.bytes(
      utf8.encode(
        jsonEncode([
          {
            'description': OfficialNotificationService.gistDescription,
            'public': true,
            'updated_at': '2026-12-10T10:00:00Z',
            'files': {
              OfficialNotificationService.gistFileName: {
                'raw_url': _feedRawUrl,
              },
            },
          },
        ]),
      ),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OfficialNotificationService.parseFeed', () {
    test('reads the feed newest first with types and links', () {
      final items = OfficialNotificationService.parseFeed(_feed);
      expect(items, hasLength(2));
      expect(items.first.id, 'a1');
      expect(items.first.type, OfficialNotificationType.update);
      expect(items.first.url.toString(), 'https://example.com/update');
      expect(items.last.type, OfficialNotificationType.info);
      expect(items.last.publishedAt, DateTime.utc(2026, 12, 9, 9));
    });

    test('rejects plain http links and keeps the entry', () {
      final items = OfficialNotificationService.parseFeed(
        '{"notifications":[{"id":"x","title":"T","body":"B",'
        '"url":"http://example.com"}]}',
      );
      expect(items.single.url, isNull);
    });

    test('skips invalid entries and duplicates', () {
      final items = OfficialNotificationService.parseFeed(
        '{"notifications":['
        '{"id":"x","title":"T","body":"B"},'
        '{"id":"x","title":"Other","body":"B"},'
        '{"id":"","title":"T","body":"B"},'
        '{"id":"y","title":"","body":"B"},'
        '{"id":"z","title":"T","body":""}'
        ']}',
      );
      expect(items.map((item) => item.id), ['x']);
    });

    test('throws when every entry is invalid so the cache survives', () {
      expect(
        () => OfficialNotificationService.parseFeed(
          '{"notifications":[{"id":"","title":"","body":""}]}',
        ),
        throwsFormatException,
      );
    });

    test('an intentionally empty feed is valid', () {
      expect(
        OfficialNotificationService.parseFeed('{"notifications":[]}'),
        isEmpty,
      );
    });

    test('truncates long fields and removes control characters', () {
      final items = OfficialNotificationService.parseFeed(
        jsonEncode({
          'notifications': [
            {'id': 'x', 'title': 'A' * 200, 'body': 'Hola\u0000 mundo ' * 200},
          ],
        }),
      );
      expect(items.single.title.length, lessThanOrEqualTo(120));
      expect(items.single.body.length, lessThanOrEqualTo(1200));
      expect(items.single.body.contains('\u0000'), isFalse);
    });

    test('truncates on whole emoji without splitting surrogate pairs', () {
      final items = OfficialNotificationService.parseFeed(
        jsonEncode({
          'notifications': [
            {'id': 'x', 'title': '😀' * 200, 'body': 'B'},
          ],
        }),
      );
      final title = items.single.title;
      expect(title.runes.length, lessThanOrEqualTo(120));
      expect(utf8.decode(utf8.encode(title)), title);
      expect(title.endsWith('…'), isTrue);
    });

    test('caps the feed at the maximum number of entries', () {
      final items = OfficialNotificationService.parseFeed(
        jsonEncode({
          'notifications': [
            for (var i = 0; i < OfficialNotificationService.maxItems + 5; i++)
              {'id': 'id-$i', 'title': 'T', 'body': 'B'},
          ],
        }),
      );
      expect(items.length, OfficialNotificationService.maxItems);
    });
  });

  group('OfficialNotificationService.findFeedUrl', () {
    test('picks the newest public gist with the expected description', () {
      final url = OfficialNotificationService.findFeedUrl([
        {
          'description': OfficialNotificationService.gistDescription,
          'public': true,
          'updated_at': '2026-12-01T10:00:00Z',
          'files': {
            OfficialNotificationService.gistFileName: {
              'raw_url': 'https://gist.githubusercontent.com/old',
            },
          },
        },
        {
          'description': OfficialNotificationService.gistDescription,
          'public': true,
          'updated_at': '2026-12-10T10:00:00Z',
          'files': {
            OfficialNotificationService.gistFileName: {
              'raw_url': 'https://gist.githubusercontent.com/new',
            },
          },
        },
        {
          'description': 'SGI official notifications',
          'public': false,
          'files': {
            OfficialNotificationService.gistFileName: {
              'raw_url': 'https://gist.githubusercontent.com/private',
            },
          },
        },
      ]);
      expect(url.toString(), 'https://gist.githubusercontent.com/new');
    });

    test('does not fall back to an older gist when the newest is unusable', () {
      expect(
        OfficialNotificationService.findFeedUrl([
          {
            'description': OfficialNotificationService.gistDescription,
            'public': true,
            'updated_at': '2026-12-01T10:00:00Z',
            'files': {
              OfficialNotificationService.gistFileName: {
                'raw_url': 'https://gist.githubusercontent.com/old',
              },
            },
          },
          {
            'description': OfficialNotificationService.gistDescription,
            'public': true,
            'updated_at': '2026-12-10T10:00:00Z',
            'files': {
              OfficialNotificationService.gistFileName: {
                'raw_url': 'https://example.com/evil',
              },
            },
          },
        ]),
        isNull,
      );
    });

    test('ignores unrelated gists, missing files and non-gist URLs', () {
      expect(
        OfficialNotificationService.findFeedUrl([
          {'description': 'Something else', 'public': true, 'files': {}},
          {
            'description': OfficialNotificationService.gistDescription,
            'public': true,
            'files': {},
          },
          {
            'description': OfficialNotificationService.gistDescription,
            'public': true,
            'files': {
              OfficialNotificationService.gistFileName: {
                'raw_url': 'https://example.com/evil',
              },
            },
          },
        ]),
        isNull,
      );
    });
  });

  group('OfficialNotificationService signed feed', () {
    test('accepts a valid signed feed and keeps its serial', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final envelope = await fixture.envelope(_feed, serial: 3);
      final now = DateTime.utc(2026, 12, 10, 12);

      final feed = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        force: true,
        client: _client(jsonEncode(envelope)),
        now: now,
        trustedKeys: fixture.trustedKeys,
      );

      expect(feed.failed, isFalse);
      expect(feed.items, hasLength(2));
      expect(feed.serial, 3);
      expect(provider.officialNotificationsCache, isNotEmpty);
      provider.dispose();
    });

    test('keeps the cache when a signed payload is tampered with', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final now = DateTime.utc(2026, 12, 10, 12);
      final good = await fixture.envelope(_feed, serial: 5);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        force: true,
        client: _client(jsonEncode(good)),
        now: now,
        trustedKeys: fixture.trustedKeys,
      );

      final tampered = Map<String, Object?>.from(good);
      tampered['payload'] =
          '{"notifications":[{"id":"evil","title":"x","body":"y"}]}';
      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        force: true,
        client: _client(jsonEncode(tampered)),
        now: now.add(const Duration(hours: 1)),
        trustedKeys: fixture.trustedKeys,
      );

      expect(cached.failed, isTrue);
      expect(cached.items, hasLength(2));
      expect(cached.serial, 5);
      provider.dispose();
    });

    test('rejects an older signed serial instead of rolling back', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        force: true,
        client: _client(jsonEncode(await fixture.envelope(_feed, serial: 5))),
        now: now,
        trustedKeys: fixture.trustedKeys,
      );

      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        force: true,
        client: _client(jsonEncode(await fixture.envelope(_feed, serial: 4))),
        now: now.add(const Duration(hours: 1)),
        trustedKeys: fixture.trustedKeys,
      );

      expect(cached.failed, isTrue);
      expect(cached.items, hasLength(2));
      expect(cached.serial, 5);
      provider.dispose();
    });
  });

  group('OfficialNotificationService.refresh', () {
    test('caches the feed and marks every item as delivered', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      final feed = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );

      expect(feed.items, hasLength(2));
      expect(feed.failed, isFalse);
      expect(provider.officialNotificationsCache, isNotEmpty);
      expect(provider.officialNotificationsFetchedAt, now);
      expect(
        provider.officialNotificationDeliveredIds,
        containsAll(['a1', 'a2']),
      );
      expect(
        provider.officialNotificationNotifiedIds,
        containsAll(['a1', 'a2']),
      );
      expect(provider.officialNotificationSeenIds, isEmpty);
      provider.dispose();
    });

    test('uses the cache without a request while the interval holds', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );

      var calls = 0;
      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(_feed, onCall: () => calls++),
        now: now.add(const Duration(minutes: 5)),
      );
      expect(calls, 0);
      expect(cached.items, hasLength(2));
      provider.dispose();
    });

    test('keeps the cached feed when the request fails', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );

      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client('', status: 404),
        now: now.add(const Duration(hours: 1)),
      );
      expect(cached.failed, isTrue);
      expect(cached.items, hasLength(2));
      expect(provider.officialNotificationsCache, isNotEmpty);
      provider.dispose();
    });

    test('keeps the cache when no feed gist exists yet', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );

      final client = MockClient(
        (request) async => http.Response(
          jsonEncode([
            {'description': 'Another gist', 'public': true, 'files': {}},
          ]),
          200,
        ),
      );
      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: client,
        now: now.add(const Duration(hours: 1)),
      );
      expect(cached.failed, isFalse);
      expect(cached.items, hasLength(2));
      provider.dispose();
    });

    test('keeps the cached feed when the gist content is corrupt', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );

      final cached = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client('{not json'),
        now: now.add(const Duration(hours: 1)),
      );
      expect(cached.failed, isTrue);
      expect(cached.items, hasLength(2));
      provider.dispose();
    });

    test('an empty feed clears the list and the cache', () async {
      final provider = await _provider();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client(_feed),
        now: now,
      );
      final empty = await OfficialNotificationService.refresh(
        provider,
        allowUnsignedMigration: true,
        trustedKeys: const {},
        force: true,
        client: _client('{"notifications":[]}'),
        now: now.add(const Duration(hours: 1)),
      );
      expect(empty.items, isEmpty);
      expect(provider.officialNotificationsCache, '{"notifications":[]}');
      expect(provider.officialNotificationDeliveredIds, isEmpty);
      provider.dispose();
    });
  });

  group('OfficialNotificationService hardened cache and replay', () {
    test('fails closed when no public key is configured', () async {
      final provider = await _provider();
      final feed = await OfficialNotificationService.refresh(
        provider,
        force: true,
        client: _client(_feed),
        now: DateTime.utc(2026, 12, 10, 12),
      );
      expect(feed.failed, isTrue);
      expect(feed.items, isEmpty);
      expect(provider.officialNotificationsCache, isEmpty);

      await provider.cacheOfficialNotifications(
        _feed,
        fetchedAt: DateTime.utc(2026, 12, 10, 12),
      );
      final cached = await OfficialNotificationService.loadCached(provider);
      expect(cached.items, isEmpty);
      provider.dispose();
    });

    test('verifies the cached envelope before exposing its items', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final good = await fixture.envelope(_feed, serial: 5);
      await provider.cacheOfficialNotifications(
        jsonEncode(good),
        fetchedAt: DateTime.utc(2026, 12, 10, 12),
      );

      final verified = await OfficialNotificationService.loadCached(
        provider,
        trustedKeys: fixture.trustedKeys,
      );
      expect(verified.items, hasLength(2));
      expect(verified.serial, 5);

      final tampered = Map<String, Object?>.from(good);
      tampered['payload'] =
          '{"notifications":[{"id":"evil","title":"x","body":"y"}]}';
      await provider.cacheOfficialNotifications(
        jsonEncode(tampered),
        fetchedAt: DateTime.utc(2026, 12, 10, 12),
      );
      final rejected = await OfficialNotificationService.loadCached(
        provider,
        trustedKeys: fixture.trustedKeys,
      );
      expect(rejected.items, isEmpty);
      expect(rejected.serial, isNull);
      provider.dispose();
    });

    test('rejects an unsigned cache once keys are configured', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      await provider.cacheOfficialNotifications(
        _feed,
        fetchedAt: DateTime.utc(2026, 12, 10, 12),
      );
      final rejected = await OfficialNotificationService.loadCached(
        provider,
        trustedKeys: fixture.trustedKeys,
      );
      expect(rejected.items, isEmpty);
      provider.dispose();
    });

    test('rejects an unsigned feed over a signed cache', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final now = DateTime.utc(2026, 12, 10, 12);
      await OfficialNotificationService.refresh(
        provider,
        force: true,
        client: _client(jsonEncode(await fixture.envelope(_feed, serial: 5))),
        now: now,
        trustedKeys: fixture.trustedKeys,
        allowUnsignedMigration: true,
      );

      final cached = await OfficialNotificationService.refresh(
        provider,
        force: true,
        client: _client(_feed),
        now: now.add(const Duration(hours: 1)),
        trustedKeys: const {},
        allowUnsignedMigration: true,
      );
      expect(cached.failed, isTrue);
      expect(cached.serial, 5);
      expect(cached.items, hasLength(2));
      provider.dispose();
    });

    test(
      'rejects a signed feed without serial or with future issuedAt',
      () async {
        final provider = await _provider();
        final fixture = await SignedFeedFixture.create();
        final now = DateTime.utc(2026, 12, 10, 12);
        final valid = await fixture.envelope(_feed, serial: 2);
        final missingSerial = Map<String, Object?>.from(valid)
          ..remove('serial');
        final future = await fixture.envelope(
          _feed,
          serial: 3,
          issuedAt: '2026-12-15T10:00:00Z',
        );
        for (final candidate in [missingSerial, future]) {
          final feed = await OfficialNotificationService.refresh(
            provider,
            force: true,
            client: _client(jsonEncode(candidate)),
            now: now,
            trustedKeys: fixture.trustedKeys,
          );
          expect(feed.failed, isTrue);
          expect(provider.officialNotificationsCache, isEmpty);
        }
        provider.dispose();
      },
    );

    test('rejects the same serial with a different payload', () async {
      final provider = await _provider();
      final fixture = await SignedFeedFixture.create();
      final now = DateTime.utc(2026, 12, 10, 12);
      final good = await fixture.envelope(_feed, serial: 5);
      await OfficialNotificationService.refresh(
        provider,
        force: true,
        client: _client(jsonEncode(good)),
        now: now,
        trustedKeys: fixture.trustedKeys,
      );

      final differentPayload = '{"version":1,"notifications":[]}';
      final reused = await fixture.envelope(differentPayload, serial: 5);
      final cached = await OfficialNotificationService.refresh(
        provider,
        force: true,
        client: _client(jsonEncode(reused)),
        now: now.add(const Duration(hours: 1)),
        trustedKeys: fixture.trustedKeys,
      );
      expect(cached.failed, isTrue);
      expect(cached.items, hasLength(2));
      expect(provider.officialNotificationsCache, jsonEncode(good));
      provider.dispose();
    });

    test(
      'accepts a refresh with the same serial and identical payload',
      () async {
        final provider = await _provider();
        final fixture = await SignedFeedFixture.create();
        final now = DateTime.utc(2026, 12, 10, 12);
        final good = await fixture.envelope(_feed, serial: 5);
        await OfficialNotificationService.refresh(
          provider,
          force: true,
          client: _client(jsonEncode(good)),
          now: now,
          trustedKeys: fixture.trustedKeys,
        );

        final refreshed = await OfficialNotificationService.refresh(
          provider,
          force: true,
          client: _client(jsonEncode(good)),
          now: now.add(const Duration(hours: 1)),
          trustedKeys: fixture.trustedKeys,
        );
        expect(refreshed.failed, isFalse);
        expect(refreshed.serial, 5);
        expect(refreshed.items, hasLength(2));
        provider.dispose();
      },
    );

    test(
      'keeps a tray notification pending while notifications are disabled',
      () async {
        final provider = await _provider();
        final fixture = await SignedFeedFixture.create();
        final now = DateTime.utc(2026, 12, 10, 12);
        await OfficialNotificationService.refresh(
          provider,
          force: true,
          client: _client(jsonEncode(await fixture.envelope(_feed, serial: 1))),
          now: now,
          trustedKeys: fixture.trustedKeys,
        );
        expect(
          provider.officialNotificationNotifiedIds,
          containsAll(['a1', 'a2']),
        );

        const updatedFeed = '''
{"version":1,"notifications":[
  {"id":"a1","title":"Pautas de medicación","body":"Ya puedes crear pautas con varias horas al día.","publishedAt":"2026-12-10T09:00:00Z","type":"update"},
  {"id":"a3","title":"Nuevo aviso","body":"Contenido nuevo.","publishedAt":"2026-12-11T09:00:00Z","type":"info"}
]}
''';
        final updated = await OfficialNotificationService.refresh(
          provider,
          force: true,
          client: _client(
            jsonEncode(await fixture.envelope(updatedFeed, serial: 2)),
          ),
          now: now.add(const Duration(hours: 1)),
          trustedKeys: fixture.trustedKeys,
        );
        expect(updated.failed, isFalse);
        expect(provider.officialNotificationDeliveredIds, contains('a3'));
        expect(provider.officialNotificationNotifiedIds, isNot(contains('a3')));
        provider.dispose();
      },
    );
  });
}
