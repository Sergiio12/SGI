// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/services/update_policy_service.dart';

import '../helpers/in_memory_storage_engine.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/signed_feed_fixture.dart';

Map<String, dynamic> _manifestPayload({
  int latestBuild = 2000,
  String latestVersion = '7.2.0',
  int minSupportedBuild = 1000,
  String minSupportedVersion = '7.0.0',
  String policy = 'optional',
  String? mandatoryFrom,
  int sizeBytes = 12,
  String sha256 =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  String packageName = UpdatePolicyService.expectedPackageName,
  String signerSha256 = UpdatePolicyService.officialSignerSha256,
  List<int> revokedVersionCodes = const [],
}) => {
  'schema': 1,
  'channel': 'stable',
  'latestVersion': latestVersion,
  'latestBuild': latestBuild,
  'minSupportedVersion': minSupportedVersion,
  'minSupportedBuild': minSupportedBuild,
  'policy': policy,
  'mandatoryFrom': ?mandatoryFrom,
  'downloadUrl':
      'https://github.com/Sergiio12/SGI/releases/download/v7.2.0/SGI-7.2.0.apk',
  'sizeBytes': sizeBytes,
  'sha256': sha256,
  'notes': 'Notas de la versión',
  'reason': 'Correcciones importantes',
  'publishedAt': '2026-12-14T10:00:00Z',
  'apkAssetName': 'SGI-7.2.0.apk',
  'packageName': packageName,
  'signerSha256': signerSha256,
  'revokedVersionCodes': revokedVersionCodes,
};

Future<SettingsProvider> _provider() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final provider = SettingsProvider(
    storage: SettingsStorage(InMemoryStorageEngine()),
    secureStore: MemorySecureValueStore(),
  );
  await provider.load();
  // These tests exercise the legacy GitHub Gist backend explicitly.
  await provider.setOfficialChannelBaseUrl('');
  return provider;
}

const String _rawUrl =
    'https://gist.githubusercontent.com/Sergiio12/abc/raw/hash/update-manifest.json';

http.Client _gistClient(
  String envelopeJson, {
  int status = 200,
  bool listOnly = false,
  String updatedAt = '2026-12-14T10:00:00Z',
}) {
  return MockClient((request) async {
    if (status != 200) return http.Response('error', status);
    if (request.url.host == 'gist.githubusercontent.com') {
      if (listOnly) return http.Response('missing', 404);
      return http.Response.bytes(
        utf8.encode(envelopeJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response.bytes(
      utf8.encode(
        jsonEncode([
          {
            'description': UpdatePolicyService.gistDescription,
            'public': true,
            'updated_at': updatedAt,
            'files': {
              UpdatePolicyService.gistFileName: {'raw_url': _rawUrl},
            },
          },
        ]),
      ),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

Future<String> _sha(List<int> bytes) async {
  final digest = await Sha256().hash(bytes);
  return digest.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UpdatePolicyService.parseManifest', () {
    test('parses a consistent manifest', () {
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(policy: 'recommended')),
        serial: 4,
      );
      expect(manifest.latestVersion, '7.2.0');
      expect(manifest.latestBuild, 2000);
      expect(manifest.minSupportedBuild, 1000);
      expect(manifest.policy, UpdatePolicyLevel.recommended);
      expect(manifest.serial, 4);
      expect(manifest.apkAssetName, 'SGI-7.2.0.apk');
      expect(manifest.packageName, UpdatePolicyService.expectedPackageName);
      expect(manifest.signerSha256, UpdatePolicyService.officialSignerSha256);
      expect(manifest.revokedVersionCodes, isEmpty);
    });

    test('rejects inconsistent or unsafe manifests', () {
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(minSupportedBuild: 3000)),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(minSupportedVersion: '8.0.0')),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(sha256: 'xyz')),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({
            ..._manifestPayload(),
            'downloadUrl': 'http://example.com/app.apk',
          }),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({..._manifestPayload(), 'schema': 2}),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({..._manifestPayload(), 'apkAssetName': '../evil.apk'}),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({..._manifestPayload(), 'policy': 'whatever'}),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({
            ..._manifestPayload(),
            'sizeBytes': UpdatePolicyService.maxUpdateBytes + 1,
          }),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(packageName: 'com.other.package')),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(signerSha256: 'not-a-sha')),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(signerSha256: 'b' * 64)),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode(_manifestPayload(revokedVersionCodes: [2000])),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(
        () => UpdatePolicyService.parseManifest(
          jsonEncode({..._manifestPayload(), 'revokedVersionCodes': null}),
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
    });
  });

  group('UpdatePolicyService.decide', () {
    final base = UpdatePolicyService.parseManifest(
      jsonEncode(_manifestPayload()),
    );
    final now = DateTime.utc(2026, 12, 20);

    test('covers optional, recommended and up-to-date', () {
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: base,
          now: now,
        ),
        UpdateAction.optional,
      );
      final recommended = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(policy: 'recommended')),
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: recommended,
          now: now,
        ),
        UpdateAction.recommended,
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 2000,
          installedVersion: '7.2.0',
          manifest: base,
          now: now,
        ),
        UpdateAction.upToDate,
      );
    });

    test('mandatory policy, minimum build and mandatoryFrom are enforced', () {
      final mandatory = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(policy: 'mandatory')),
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: mandatory,
          now: now,
        ),
        UpdateAction.mandatory,
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 900,
          installedVersion: '6.9.0',
          manifest: base,
          now: now,
        ),
        UpdateAction.mandatory,
      );
      final dated = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(mandatoryFrom: '2027-01-01T00:00:00Z')),
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: dated,
          now: now,
        ),
        UpdateAction.optional,
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: dated,
          now: DateTime.utc(2027, 1, 2),
        ),
        UpdateAction.mandatory,
      );
    });

    test('a revoked installed build becomes mandatory', () {
      final revoked = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(revokedVersionCodes: [1500])),
      );
      expect(
        UpdatePolicyService.decide(
          installedBuild: 1500,
          installedVersion: '7.1.0',
          manifest: revoked,
          now: now,
        ),
        UpdateAction.mandatory,
      );
    });
  });

  group('UpdatePolicyService.refresh', () {
    test(
      'accepts a valid signed manifest, caches it and verifies again',
      () async {
        final fixture = await SignedFeedFixture.create();
        final payload = jsonEncode(_manifestPayload());
        final envelope = await fixture.envelope(payload, serial: 3);
        final provider = await _provider();
        final state = await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient(jsonEncode(envelope)),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 12),
        );
        expect(state.manifest, isNotNull);
        expect(state.serial, 3);
        expect(state.failed, isFalse);
        expect(state.manifest!.latestBuild, 2000);
        expect(provider.updateManifestCache, isNotEmpty);
        expect(provider.lastUpdateManifestSerial, 3);

        final cached = await UpdatePolicyService.loadCached(
          provider,
          trustedKeys: fixture.trustedKeys,
        );
        expect(cached.manifest?.latestVersion, '7.2.0');
        expect(cached.serial, 3);
      },
    );

    test('rejects unsigned feeds, unknown keys and bad signatures', () async {
      final fixture = await SignedFeedFixture.create();
      final other = await SignedFeedFixture.create();
      final provider = await _provider();
      final unsigned = await UpdatePolicyService.refresh(
        provider,
        force: true,
        client: _gistClient(jsonEncode(_manifestPayload())),
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 12),
      );
      expect(unsigned.manifest, isNull);
      expect(unsigned.failed, isTrue);

      final payload = jsonEncode(_manifestPayload());
      final unknownEnvelope = await fixture.envelope(payload, serial: 1);
      final unknown = await UpdatePolicyService.refresh(
        provider,
        force: true,
        client: _gistClient(jsonEncode(unknownEnvelope)),
        trustedKeys: other.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 12),
      );
      expect(unknown.manifest, isNull);
      expect(unknown.failed, isTrue);

      final badSignature = await fixture.envelope(
        payload,
        serial: 1,
        signatureOverride: 'AAAA',
      );
      final invalid = await UpdatePolicyService.refresh(
        provider,
        force: true,
        client: _gistClient(jsonEncode(badSignature)),
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 12),
      );
      expect(invalid.manifest, isNull);
      expect(invalid.failed, isTrue);
    });

    test(
      'rejects serial rollback and serial reuse with different content',
      () async {
        final fixture = await SignedFeedFixture.create();
        final provider = await _provider();
        final payload5 = jsonEncode(_manifestPayload(latestBuild: 2000));
        final envelope5 = await fixture.envelope(payload5, serial: 5);
        final first = await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient(jsonEncode(envelope5)),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 12),
        );
        expect(first.serial, 5);

        final payload4 = jsonEncode(_manifestPayload(latestBuild: 3000));
        final envelope4 = await fixture.envelope(payload4, serial: 4);
        final rollback = await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient(jsonEncode(envelope4)),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 13),
        );
        expect(rollback.failed, isTrue);
        expect(rollback.serial, 5);
        expect(rollback.manifest?.latestBuild, 2000);

        final payload5b = jsonEncode(_manifestPayload(latestBuild: 4000));
        final envelope5b = await fixture.envelope(payload5b, serial: 5);
        final reused = await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient(jsonEncode(envelope5b)),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 14),
        );
        expect(reused.failed, isTrue);
        expect(reused.manifest?.latestBuild, 2000);
      },
    );

    test(
      'network failure keeps the cached manifest and marks failed',
      () async {
        final fixture = await SignedFeedFixture.create();
        final provider = await _provider();
        final payload = jsonEncode(_manifestPayload());
        final envelope = await fixture.envelope(payload, serial: 2);
        await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient(jsonEncode(envelope)),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 12),
        );
        final failed = await UpdatePolicyService.refresh(
          provider,
          force: true,
          client: _gistClient('', status: 404),
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 14, 13),
        );
        expect(failed.failed, isTrue);
        expect(failed.manifest, isNotNull);
        expect(failed.manifest!.latestBuild, 2000);
      },
    );

    test('verifyDownloadedBytes checks size and SHA-256', () async {
      final bytes = List<int>.generate(12, (i) => i);
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(_manifestPayload(sha256: await _sha(bytes))),
      );
      await UpdatePolicyService.verifyDownloadedBytes(bytes, manifest);
      expect(
        () => UpdatePolicyService.verifyDownloadedBytes([1, 2, 3], manifest),
        throwsA(isA<UpdatePolicyException>()),
      );
      final tampered = List<int>.from(bytes)..[0] = 99;
      await expectLater(
        UpdatePolicyService.verifyDownloadedBytes(tampered, manifest),
        throwsA(isA<UpdatePolicyException>()),
      );
    });
  });

  group('UpdatePolicyService.downloadUpdate', () {
    Future<Directory> tempDir() async {
      final dir = await Directory.systemTemp.createTemp('sgi_update_test_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      return dir;
    }

    http.Client bytesClient(List<int> bytes, {int status = 200}) =>
        MockClient((request) async => http.Response.bytes(bytes, status));

    List<File> filesIn(Directory root) {
      final dir = Directory(
        '${root.path}/${UpdatePolicyService.updateDirectoryName}',
      );
      if (!dir.existsSync()) return const [];
      return dir.listSync().whereType<File>().toList();
    }

    test('downloads, verifies size and SHA-256 and returns the file', () async {
      final bytes = List<int>.generate(64, (i) => i);
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(
          _manifestPayload(sizeBytes: bytes.length, sha256: await _sha(bytes)),
        ),
      );
      final root = await tempDir();

      final file = await UpdatePolicyService.downloadUpdate(
        manifest,
        client: bytesClient(bytes),
        directory: root,
      );

      expect(file.existsSync(), isTrue);
      expect(file.path.endsWith('SGI-7.2.0.apk'), isTrue);
      expect(await file.readAsBytes(), bytes);
      expect(filesIn(root).map((f) => f.uri.pathSegments.last), [
        'SGI-7.2.0.apk',
      ]);
    });

    test('rejects a tampered body and deletes the partial download', () async {
      final bytes = List<int>.generate(64, (i) => i);
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(
          _manifestPayload(sizeBytes: bytes.length, sha256: await _sha(bytes)),
        ),
      );
      final tampered = List<int>.from(bytes)..[0] = 99;
      final root = await tempDir();

      await expectLater(
        UpdatePolicyService.downloadUpdate(
          manifest,
          client: bytesClient(tampered),
          directory: root,
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(filesIn(root), isEmpty);
    });

    test('rejects a size mismatch and an oversized body', () async {
      final bytes = List<int>.generate(64, (i) => i);
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(
          _manifestPayload(sizeBytes: bytes.length, sha256: await _sha(bytes)),
        ),
      );
      final root = await tempDir();

      await expectLater(
        UpdatePolicyService.downloadUpdate(
          manifest,
          client: bytesClient(bytes.sublist(0, 10)),
          directory: root,
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      await expectLater(
        UpdatePolicyService.downloadUpdate(
          manifest,
          client: bytesClient([...bytes, 1, 2, 3]),
          directory: root,
        ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        UpdatePolicyService.downloadUpdate(
          manifest,
          client: bytesClient(const [], status: 404),
          directory: root,
        ),
        throwsA(isA<Exception>()),
      );
      expect(filesIn(root), isEmpty);
    });

    test('rejects an APK when the native signature check fails', () async {
      final bytes = List<int>.generate(64, (i) => i);
      final manifest = UpdatePolicyService.parseManifest(
        jsonEncode(
          _manifestPayload(sizeBytes: bytes.length, sha256: await _sha(bytes)),
        ),
      );
      final root = await tempDir();
      await expectLater(
        UpdatePolicyService.downloadUpdate(
          manifest,
          client: bytesClient(bytes),
          directory: root,
          verifyFile: (file) async => false,
        ),
        throwsA(isA<UpdatePolicyException>()),
      );
      expect(filesIn(root), isEmpty);
    });
  });

  group('UpdatePolicyService validation and cache edges', () {
    test('rejects malformed manifests across every field', () {
      for (final raw in <String>['not json', '[]', '{"schema":1}']) {
        expect(
          () => UpdatePolicyService.parseManifest(raw),
          throwsA(isA<UpdatePolicyException>()),
        );
      }
      final invalid = <Map<String, dynamic>>[
        {..._manifestPayload(), 'channel': 'bad channel'},
        {..._manifestPayload(), 'latestVersion': 'not-a-version'},
        {..._manifestPayload(), 'latestVersion': ''},
        {..._manifestPayload(), 'minSupportedVersion': 'nope'},
        {..._manifestPayload(), 'latestBuild': 0},
        {..._manifestPayload(), 'minSupportedBuild': -1},
        {..._manifestPayload(), 'sizeBytes': 0},
        {..._manifestPayload(), 'mandatoryFrom': 'not-a-date'},
        {..._manifestPayload(), 'downloadUrl': 'https://'},
        {..._manifestPayload(), 'downloadUrl': 'https://example.com/a b.apk'},
        {..._manifestPayload(), 'notes': 'x' * 4001},
        {..._manifestPayload(), 'reason': 'x' * 121},
        {..._manifestPayload(), 'publishedAt': 'not-a-date'},
        {..._manifestPayload(), 'apkAssetName': r'bad\name.apk'},
        {..._manifestPayload(), 'apkAssetName': 'bad name.apk'},
        {
          ..._manifestPayload(),
          'revokedVersionCodes': [0],
        },
        {
          ..._manifestPayload(),
          'revokedVersionCodes': [1500, 1500],
        },
      ];
      for (final payload in invalid) {
        expect(
          () => UpdatePolicyService.parseManifest(jsonEncode(payload)),
          throwsA(isA<UpdatePolicyException>()),
          reason: payload.toString(),
        );
      }
    });

    test('accepts omitted optional fields and normalizes values', () {
      final payload = _manifestPayload()
        ..remove('policy')
        ..remove('apkAssetName')
        ..remove('notes')
        ..remove('reason')
        ..remove('publishedAt')
        ..remove('mandatoryFrom')
        ..['signerSha256'] = UpdatePolicyService.officialSignerSha256
            .toUpperCase();
      final manifest = UpdatePolicyService.parseManifest(jsonEncode(payload));
      expect(manifest.policy, UpdatePolicyLevel.optional);
      expect(manifest.apkAssetName, isNull);
      expect(manifest.notes, isEmpty);
      expect(manifest.reason, isEmpty);
      expect(manifest.publishedAt, isNull);
      expect(manifest.mandatoryFrom, isNull);
      expect(manifest.signerSha256, UpdatePolicyService.officialSignerSha256);
    });

    test('loadCached ignores malformed or tampered cached envelopes', () async {
      final fixture = await SignedFeedFixture.create();
      final provider = await _provider();
      await provider.cacheUpdateManifest(
        'not-json',
        fetchedAt: DateTime.utc(2026, 12, 14, 12),
      );
      var cached = await UpdatePolicyService.loadCached(
        provider,
        trustedKeys: fixture.trustedKeys,
      );
      expect(cached.manifest, isNull);
      expect(cached.serial, isNull);

      final envelope = await fixture.envelope(
        jsonEncode(_manifestPayload()),
        serial: 3,
      );
      final tampered = Map<String, dynamic>.from(envelope)
        ..['signature'] = 'AAAA';
      await provider.cacheUpdateManifest(
        jsonEncode(tampered),
        fetchedAt: DateTime.utc(2026, 12, 14, 12),
      );
      cached = await UpdatePolicyService.loadCached(
        provider,
        trustedKeys: fixture.trustedKeys,
      );
      expect(cached.manifest, isNull);
    });

    test('refresh respects the throttle unless forced', () async {
      final fixture = await SignedFeedFixture.create();
      final provider = await _provider();
      final envelope = await fixture.envelope(
        jsonEncode(_manifestPayload()),
        serial: 3,
      );
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        if (request.url.host == 'gist.githubusercontent.com') {
          return http.Response.bytes(
            utf8.encode(jsonEncode(envelope)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode([
              {
                'description': UpdatePolicyService.gistDescription,
                'public': true,
                'updated_at': '2026-12-14T10:00:00Z',
                'files': {
                  UpdatePolicyService.gistFileName: {'raw_url': _rawUrl},
                },
              },
            ]),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final first = await UpdatePolicyService.refresh(
        provider,
        force: true,
        client: client,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 12),
      );
      expect(first.manifest, isNotNull);
      expect(calls, 2);
      final throttled = await UpdatePolicyService.refresh(
        provider,
        client: client,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 13),
      );
      expect(throttled.serial, 3);
      expect(calls, 2);
      final forced = await UpdatePolicyService.refresh(
        provider,
        force: true,
        client: client,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 14, 13),
      );
      expect(forced.serial, 3);
      expect(calls, 4);
    });

    test('downloadUpdate rejects a non-https URL before touching disk', () async {
      const manifest = SignedUpdateManifest(
        channel: 'stable',
        latestVersion: '1.0.0',
        latestBuild: 2,
        minSupportedVersion: '1.0.0',
        minSupportedBuild: 1,
        policy: UpdatePolicyLevel.optional,
        downloadUrl: 'http://example.com/app.apk',
        sizeBytes: 1,
        sha256:
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        packageName: UpdatePolicyService.expectedPackageName,
        signerSha256:
            'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      );
      await expectLater(
        UpdatePolicyService.downloadUpdate(manifest),
        throwsA(isA<UpdatePolicyException>()),
      );
    });
  });
}
