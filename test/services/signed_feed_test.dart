// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/signed_feed.dart';

import '../helpers/signed_feed_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('accepts a valid Ed25519 envelope', () async {
    final fixture = await SignedFeedFixture.create();
    const payload = '{"notifications":[]}';
    final envelope = await fixture.envelope(payload, serial: 4);

    final verified = await SignedFeedVerifier.verify(
      envelope,
      trustedKeys: fixture.trustedKeys,
      now: DateTime.utc(2026, 12, 12),
    );

    expect(verified.payload, payload);
    expect(verified.serial, 4);
  });

  test('fails closed when no public key is configured', () async {
    final fixture = await SignedFeedFixture.create();
    final signed = await fixture.envelope('{"notifications":[]}', serial: 2);
    const legacy = '{"notifications":[]}';

    expect(
      () => SignedFeedVerifier.verify(signed, trustedKeys: const {}),
      throwsA(isA<SignedFeedException>()),
    );
    expect(
      () =>
          SignedFeedVerifier.verify(jsonDecode(legacy), trustedKeys: const {}),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('explicit migration mode parses a feed without a key', () async {
    final fixture = await SignedFeedFixture.create();
    const payload = '{"notifications":[]}';
    final envelope = await fixture.envelope(payload, serial: 2);

    final verified = await SignedFeedVerifier.verify(
      envelope,
      trustedKeys: const {},
      allowUnsignedMigration: true,
    );

    expect(verified.payload, payload);
    expect(verified.serial, 2);
  });

  test('rejects a tampered payload', () async {
    final fixture = await SignedFeedFixture.create();
    final envelope = await fixture.envelope('{"notifications":[]}');
    envelope['payload'] = '{"notifications":[{"id":"evil"}]}';

    expect(
      () => SignedFeedVerifier.verify(
        envelope,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 12),
      ),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('rejects an unknown key', () async {
    final fixture = await SignedFeedFixture.create();
    final envelope = await fixture.envelope('{"notifications":[]}');

    expect(
      () => SignedFeedVerifier.verify(
        envelope,
        trustedKeys: const {'another-key': 'AAAA'},
        now: DateTime.utc(2026, 12, 12),
      ),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('legacy unsigned feed needs explicit migration and no keys', () async {
    const legacy = '{"notifications":[]}';
    final decoded = jsonDecode(legacy);

    final accepted = await SignedFeedVerifier.verify(
      decoded,
      trustedKeys: const {},
      allowUnsignedMigration: true,
    );
    expect(accepted.payload, legacy);
    expect(accepted.serial, isNull);

    expect(
      () => SignedFeedVerifier.verify(
        decoded,
        trustedKeys: const {'test-key': 'AAAA'},
        allowUnsignedMigration: true,
      ),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('rejects envelopes with invalid issuedAt', () async {
    final fixture = await SignedFeedFixture.create();
    final payload = '{"notifications":[]}';

    for (final issuedAt in [
      '',
      '2026-12-11',
      '2026-12-11T10:00:00',
      'not-a-date',
    ]) {
      final envelope = await fixture.envelope(payload, issuedAt: issuedAt);
      expect(
        () => SignedFeedVerifier.verify(
          envelope,
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 12),
        ),
        throwsA(isA<SignedFeedException>()),
        reason: issuedAt,
      );
    }
  });

  test('rejects an issuedAt too far in the future', () async {
    final fixture = await SignedFeedFixture.create();
    final envelope = await fixture.envelope(
      '{"notifications":[]}',
      issuedAt: '2026-12-20T10:00:00Z',
    );

    expect(
      () => SignedFeedVerifier.verify(
        envelope,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 12),
      ),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('rejects envelopes without a positive integer serial', () async {
    final fixture = await SignedFeedFixture.create();
    final payload = '{"notifications":[]}';
    final base = await fixture.envelope(payload);
    final missingSerial = Map<String, Object?>.from(base)..remove('serial');
    final variants = <Map<String, Object?>>[
      missingSerial,
      {...base, 'serial': 0},
      {...base, 'serial': '3'},
      {...base, 'serial': null},
    ];
    for (final envelope in variants) {
      expect(
        () => SignedFeedVerifier.verify(
          envelope,
          trustedKeys: fixture.trustedKeys,
          now: DateTime.utc(2026, 12, 12),
        ),
        throwsA(isA<SignedFeedException>()),
      );
    }
  });

  test('rejects an unsupported envelope schema', () async {
    final fixture = await SignedFeedFixture.create();
    final envelope = await fixture.envelope('{"notifications":[]}');
    envelope['schema'] = 99;

    expect(
      () => SignedFeedVerifier.verify(
        envelope,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 12),
      ),
      throwsA(isA<SignedFeedException>()),
    );
  });

  test('schema 2 binds serial, issuedAt and keyId to the signature', () async {
    final fixture = await SignedFeedFixture.create();
    const payload = '{"notifications":[]}';
    final base = await fixture.envelope(payload, serial: 4);
    expect(base['schema'], 2);

    final variants = <Map<String, Object?>>[
      {...base, 'serial': 5},
      {...base, 'issuedAt': '2026-12-11T10:00:00Z'},
      {...base, 'keyId': 'other-key'},
    ];
    for (final envelope in variants) {
      expect(
        () => SignedFeedVerifier.verify(
          envelope,
          trustedKeys: {
            fixture.keyId: fixture.publicKeyBase64,
            'other-key': fixture.publicKeyBase64,
          },
          now: DateTime.utc(2026, 12, 12),
        ),
        throwsA(isA<SignedFeedException>()),
      );
    }
  });

  test(
    'legacy schema 1 envelopes verify their payload but not unsigned metadata',
    () async {
      final fixture = await SignedFeedFixture.create();
      const payload = '{"notifications":[]}';
      final legacy = await fixture.envelope(payload, serial: 3, schema: 1);
      final tampered = {...legacy, 'serial': 999999};

      final verified = await SignedFeedVerifier.verify(
        tampered,
        trustedKeys: fixture.trustedKeys,
        now: DateTime.utc(2026, 12, 12),
      );
      expect(verified.payload, payload);
      expect(verified.serial, isNull);
    },
  );

  test('verifies a signature produced by an external Ed25519 signer', () async {
    const payload = '{"notifications":[]}';
    final envelope = {
      'schema': 1,
      'keyId': 'fixture-key',
      'issuedAt': '2026-12-11T10:00:00Z',
      'serial': 1,
      'payload': payload,
      'signature':
          'mRYWIfaZ29lY89j7NMnJuxXFWRA2fS7sueYHUoNBas+Gqt7LbTDqB1P1LUPruEaT+JyRFtsN0a2ilvfZJ3uKBQ==',
    };
    final verified = await SignedFeedVerifier.verify(
      envelope,
      trustedKeys: const {
        'fixture-key': '6kpsY+KcUgq+9VB7Ey7F+ZVHdq6+vnuSQh7qaRRG0iw=',
      },
      now: DateTime.utc(2026, 12, 12),
    );
    expect(verified.payload, payload);
    expect(verified.serial, isNull);
  });

  test('inspect extracts the payload from a cached envelope', () async {
    final fixture = await SignedFeedFixture.create();
    const payload = '{"notifications":[{"id":"a"}]}';
    final envelope = await fixture.envelope(payload);
    final inspected = SignedFeedVerifier.inspect(jsonEncode(envelope));
    expect(inspected.payload, payload);
  });
}
