// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/app_control_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';

import '../helpers/in_memory_storage_engine.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/signed_feed_fixture.dart';

Future<SettingsProvider> _provider() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final provider = SettingsProvider(
    storage: SettingsStorage(InMemoryStorageEngine()),
    secureStore: MemorySecureValueStore(),
  );
  await provider.load();
  await provider.setOfficialChannelBaseUrl('https://canal.example/sgi');
  return provider;
}

const String _basePayload =
    '{"schema":1,"maintenance":false,"maintenanceMessage":"Aviso",'
    '"disabledModules":["games"],"updatedAt":"2026-12-18T10:00:00Z"}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    AppControlService.current.value = RemoteAppControl.allowAll;
  });

  test('parses maintenance and disabled modules safely', () {
    final control = AppControlService.parsePayload(
      '{"schema":1,"maintenance":true,"maintenanceMessage":"Mantenimiento",'
      '"disabledModules":["notes","gym"],"updatedAt":"2026-12-18T10:00:00Z"}',
      serial: 4,
    );
    expect(control.maintenance, isTrue);
    expect(control.maintenanceMessage, 'Mantenimiento');
    expect(control.disabledModules, {'notes', 'gym'});
    expect(control.serial, 4);
    expect(control.isModuleEnabled('dashboard'), isTrue);
    expect(control.isModuleEnabled('tasks'), isTrue);
    expect(control.isModuleEnabled('notes'), isFalse);

    expect(
      () => AppControlService.parsePayload(
        '{"schema":1,"maintenance":false,"disabledModules":["dashboard"]}',
      ),
      throwsFormatException,
    );
    expect(
      () => AppControlService.parsePayload(
        '{"schema":1,"maintenance":false,"disabledModules":["unknown"]}',
      ),
      throwsFormatException,
    );
    expect(
      () => AppControlService.parsePayload('{"schema":2,"maintenance":false}'),
      throwsFormatException,
    );
    expect(
      () => AppControlService.parsePayload(
        '{"schema":1,"maintenance":true,"maintenanceMessage":""}',
      ),
      throwsFormatException,
    );
  });

  test('refreshes, verifies and caches the signed app control', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final client = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://canal.example/sgi/app-config.json',
      );
      final envelope = await fixture.envelope(_basePayload, serial: 3);
      return http.Response(
        jsonEncode(envelope),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final control = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12),
    );
    expect(control.serial, 3);
    expect(control.disabledModules, {'games'});
    expect(AppControlService.current.value.disabledModules, {'games'});
    expect(provider.lastAppControlSerial, 3);
    expect(provider.appControlCache, isNotEmpty);
    final cached = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12, 5),
    );
    expect(cached.disabledModules, {'games'});
    expect(cached.serial, 3);
  });

  test('bad signature fails open to the last valid cache', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final good = MockClient((_) async {
      final envelope = await fixture.envelope(_basePayload, serial: 3);
      return http.Response(jsonEncode(envelope), 200);
    });
    await AppControlService.refresh(
      provider,
      force: true,
      client: good,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12),
    );
    final bad = MockClient((_) async {
      final envelope = await fixture.envelope(
        _basePayload,
        serial: 4,
        signatureOverride: 'aW52YWxpZA==',
      );
      return http.Response(jsonEncode(envelope), 200);
    });
    final result = await AppControlService.refresh(
      provider,
      force: true,
      client: bad,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 13),
    );
    expect(result.serial, 3);
    expect(result.disabledModules, {'games'});
    expect(provider.lastAppControlSerial, 3);
  });

  test('applies the verified cache before a due network refresh', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final envelope = await fixture.envelope(_basePayload, serial: 3);
    await provider.cacheAppControl(
      jsonEncode(envelope),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    await provider.markAppControlChecked(DateTime.utc(2026, 12, 18, 10));
    AppControlService.current.value = RemoteAppControl.allowAll;
    final pending = Completer<http.Response>();
    final client = MockClient((_) => pending.future);

    final refreshing = AppControlService.refresh(
      provider,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );
    await Future<void>.delayed(Duration.zero);
    expect(AppControlService.current.value.serial, 3);
    expect(AppControlService.current.value.disabledModules, {'games'});

    pending.complete(http.Response(jsonEncode(envelope), 200));
    await refreshing;
  });

  test('stale cached maintenance expires after maxCacheAge', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final maintenance = '{"schema":1,"maintenance":true,'
        '"maintenanceMessage":"Mantenimiento",'
        '"disabledModules":["games"],"updatedAt":"2026-12-18T10:00:00Z"}';
    await provider.cacheAppControl(
      jsonEncode(await fixture.envelope(maintenance, serial: 3)),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    final stale = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 21, 11),
    );
    expect(stale.maintenance, isFalse);
    expect(stale.disabledModules, isEmpty);
    expect(stale.serial, 3);
    final fresh = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 21, 9),
    );
    expect(fresh.maintenance, isTrue);
    expect(fresh.disabledModules, {'games'});
  });

  test('a legacy cache without a cached-at timestamp is stale', () async {
    final fixture = await SignedFeedFixture.create();
    final maintenance = '{"schema":1,"maintenance":true,'
        '"maintenanceMessage":"Mantenimiento",'
        '"disabledModules":["games"],"updatedAt":"2026-12-18T10:00:00Z"}';
    final engine = InMemoryStorageEngine();
    final storage = SettingsStorage(engine);
    await storage.load();
    await storage.setString(
      'app_control_cache',
      jsonEncode(await fixture.envelope(maintenance, serial: 3)),
    );
    await storage.setInt('app_control_last_serial', 3);
    await storage.setInt(
      'app_control_last_check_ms',
      DateTime.utc(2026, 12, 18, 10).millisecondsSinceEpoch,
    );
    final provider = SettingsProvider(
      storage: storage,
      secureStore: MemorySecureValueStore(),
    );
    await provider.load();

    final control = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );

    expect(provider.appControlCachedAt, isNull);
    expect(control.maintenance, isFalse);
    expect(control.disabledModules, isEmpty);
  });

  test('failed refresh does not extend the cached maintenance window', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final maintenance = '{"schema":1,"maintenance":true,'
        '"maintenanceMessage":"Mantenimiento",'
        '"disabledModules":["games"],"updatedAt":"2026-12-18T10:00:00Z"}';
    await provider.cacheAppControl(
      jsonEncode(await fixture.envelope(maintenance, serial: 3)),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    final failing = MockClient((_) async => http.Response('offline', 503));
    final failed = await AppControlService.refresh(
      provider,
      force: true,
      client: failing,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );
    expect(failed.maintenance, isTrue);
    final stale = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 21, 11),
    );
    expect(stale.maintenance, isFalse);
  });

  test('rejects serial rollback and serial reuse with new payload', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    var serial = 5;
    var payload = _basePayload;
    final client = MockClient((_) async {
      final envelope = await fixture.envelope(payload, serial: serial);
      return http.Response(jsonEncode(envelope), 200);
    });
    await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12),
    );
    serial = 4;
    final older = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12, 5),
    );
    expect(older.serial, 5);
    serial = 5;
    payload = _basePayload.replaceAll('games', 'gym');
    final reused = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12, 10),
    );
    expect(reused.disabledModules, {'games'});
  });

  test('rejects malformed app-control payloads', () {
    for (final raw in <String>['not json', '[]']) {
      expect(
        () => AppControlService.parsePayload(raw),
        throwsFormatException,
      );
    }
    final invalid = <Map<String, dynamic>>[
      {'schema': 1, 'maintenance': 'yes'},
      {
        'schema': 1,
        'maintenance': true,
        'maintenanceMessage': 'x' * 501,
      },
      {'schema': 1, 'maintenance': false, 'disabledModules': 'games'},
      {'schema': 1, 'maintenance': false, 'disabledModules': [42]},
      {
        'schema': 1,
        'maintenance': true,
        'maintenanceMessage': 'Aviso',
        'updatedAt': 'not-a-date',
      },
    ];
    for (final payload in invalid) {
      expect(
        () => AppControlService.parsePayload(jsonEncode(payload)),
        throwsFormatException,
        reason: payload.toString(),
      );
    }
    final parsed = AppControlService.parsePayload(
      jsonEncode({
        'schema': 1,
        'maintenance': false,
        'maintenanceMessage': '  Aviso  ',
        'disabledModules': ['', ' notes '],
        'updatedAt': '',
      }),
      serial: 2,
    );
    expect(parsed.maintenanceMessage, 'Aviso');
    expect(parsed.disabledModules, {'notes'});
    expect(parsed.updatedAt, isNull);
    expect(parsed.isModuleEnabled('dashboard'), isTrue);
    expect(parsed.isModuleEnabled('notes'), isFalse);
  });

  test('ignores corrupt cache safely', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    await provider.cacheAppControl(
      'not-json',
      serial: 2,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    final cached = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );
    expect(cached.maintenance, isFalse);
    expect(cached.disabledModules, isEmpty);
    final envelope = await fixture.envelope(_basePayload, serial: 3);
    final tampered = Map<String, dynamic>.from(envelope)
      ..['signature'] = 'AAAA';
    await provider.cacheAppControl(
      jsonEncode(tampered),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 11),
    );
    final stillAllowed = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );
    expect(stillAllowed.maintenance, isFalse);
  });

  test('refresh throttles remote checks unless forced', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final envelope = await fixture.envelope(_basePayload, serial: 3);
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response(jsonEncode(envelope), 200);
    });
    final first = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12),
    );
    expect(first.serial, 3);
    expect(calls, 1);
    final throttled = await AppControlService.refresh(
      provider,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12, 5),
    );
    expect(throttled.serial, 3);
    expect(calls, 1);
    final forced = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 12, 5),
    );
    expect(forced.serial, 3);
    expect(calls, 2);
  });

  test('refresh after cache expiry renews the control from the channel', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    final maintenance = '{"schema":1,"maintenance":true,'
        '"maintenanceMessage":"Mantenimiento",'
        '"disabledModules":["games"],"updatedAt":"2026-12-18T10:00:00Z"}';
    await provider.cacheAppControl(
      jsonEncode(await fixture.envelope(maintenance, serial: 3)),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    final freshEnvelope = await fixture.envelope(maintenance, serial: 4);
    final client = MockClient(
      (_) async => http.Response(jsonEncode(freshEnvelope), 200),
    );
    final renewed = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 21, 11),
    );
    expect(renewed.maintenance, isTrue);
    expect(renewed.disabledModules, {'games'});
    expect(provider.appControlCachedAt, DateTime.utc(2026, 12, 21, 11));
    final cached = await AppControlService.loadCached(
      provider,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 21, 12),
    );
    expect(cached.maintenance, isTrue);
  });

  test('an explicit empty channel keeps the legacy cached state without network', () async {
    final fixture = await SignedFeedFixture.create();
    final provider = await _provider();
    await provider.setOfficialChannelBaseUrl('');
    final image = '{"schema":1,"maintenance":false,'
        '"disabledModules":["notes"],"updatedAt":"2026-12-18T10:00:00Z"}';
    await provider.cacheAppControl(
      jsonEncode(await fixture.envelope(image, serial: 3)),
      serial: 3,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    final client = MockClient((_) async => throw StateError('network used'));
    final result = await AppControlService.refresh(
      provider,
      force: true,
      client: client,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 18, 11),
    );
    expect(result.disabledModules, {'notes'});
  });

  test('markAppControlChecked does not extend the cache timestamp', () async {
    final provider = await _provider();
    await provider.cacheAppControl(
      'cache',
      serial: 2,
      checkedAt: DateTime.utc(2026, 12, 18, 10),
    );
    await provider.markAppControlChecked(DateTime.utc(2026, 12, 18, 11));
    expect(provider.appControlCachedAt, DateTime.utc(2026, 12, 18, 10));
    expect(provider.lastAppControlCheckAt, DateTime.utc(2026, 12, 18, 11));
  });

}
