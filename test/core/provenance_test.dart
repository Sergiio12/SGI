// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/provenance.dart';

void main() {
  group('SgiProvenance', () {
    test('badge exposes author and license identifier', () {
      expect(SgiProvenance.author, 'Sergio Asensio Rodriguez');
      expect(SgiProvenance.licenseId, 'PolyForm-Noncommercial-1.0.0');
      expect(SgiProvenance.repository, 'https://github.com/Sergiio12/SGI');
      expect(SgiProvenance.badge, contains(SgiProvenance.author));
      expect(SgiProvenance.badge, contains('PolyForm-Noncommercial-1.0.0'));
      expect(SgiProvenance.badge, contains('2026'));
    });

    test('fingerprint is deterministic and 64 lowercase hex characters', () async {
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const version = '2.1.14-beta+1790509174';

      final first = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );
      final second = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );

      expect(first, second);
      expect(first, hasLength(64));
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(first), isTrue);
    });

    test('fingerprint changes with commit and with version', () async {
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const otherCommit = '94ec16538a0d3993513388967fe9825376d33e9a';
      const version = '2.1.14-beta+1790509174';

      final base = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );
      final byCommit = await SgiProvenance.fingerprint(
        buildCommit: otherCommit,
        buildVersion: version,
      );
      final byVersion = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: '2.1.15',
      );

      expect(byCommit, isNot(base));
      expect(byVersion, isNot(base));
      expect(byCommit, isNot(byVersion));
    });

    test('short fingerprint is the first 16 characters', () async {
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const version = '2.1.14-beta+1790509174';

      final full = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );
      final short = await SgiProvenance.shortFingerprint(
        buildCommit: commit,
        buildVersion: version,
      );

      expect(short, full.substring(0, 16));
    });

    test('verify accepts the recomputed value and rejects tampering', () async {
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const version = '2.1.14-beta+1790509174';

      final claimed = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );

      expect(
        await SgiProvenance.verify(
          claimed: claimed,
          buildCommit: commit,
          buildVersion: version,
        ),
        isTrue,
      );
      expect(
        await SgiProvenance.verify(
          claimed: claimed.toUpperCase(),
          buildCommit: commit,
          buildVersion: version,
        ),
        isFalse,
      );
      expect(
        await SgiProvenance.verify(
          claimed: claimed.substring(0, claimed.length - 1),
          buildCommit: commit,
          buildVersion: version,
        ),
        isFalse,
      );
      expect(
        await SgiProvenance.verify(
          claimed: claimed,
          buildCommit: '94ec16538a0d3993513388967fe9825376d33e9a',
          buildVersion: version,
        ),
        isFalse,
      );
    });

    test('fingerprint matches the Python verifier (cross-implementation)',
        () async {
      // scripts/verify_provenance.py must produce the exact same digest for the
      // same inputs. If the payload shape changes in lib/core/provenance.dart,
      // this test fails and the Python script has to be updated in lockstep.
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const version = '2.1.14-beta+1790509174';
      const expectedFromPython =
          'b22bd9062c72c624dc11b3ef3f6e16dd7091e65849f7ef0ac38f6c1da567a451';

      final actual = await SgiProvenance.fingerprint(
        buildCommit: commit,
        buildVersion: version,
      );

      expect(actual, expectedFromPython);
    });

    test('payload hash is reproducible from the canonical JSON tuple', () async {
      // Independent recomputation of the same commitment, to prove the value is
      // derived from public data only (no secret, no device identifier).
      const commit = 'e89b0554f54c2b8e880b76dc49b7f22eb37b61ed';
      const version = '2.1.14-beta+1790509174';

      final payload = '{"author":"${SgiProvenance.author}",'
          '"repository":"${SgiProvenance.repository}",'
          '"license":"${SgiProvenance.licenseId}",'
          '"commit":"$commit",'
          '"version":"$version"}';
      final digest = await Sha256().hash(payload.codeUnits);
      final hex = digest.bytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();

      expect(
        await SgiProvenance.fingerprint(
          buildCommit: commit,
          buildVersion: version,
        ),
        hex,
      );
    });
  });

  group('BuildProvenance', () {
    test('defaults to a development build without dart-define', () {
      expect(BuildProvenance.commit, 'dev');
      expect(BuildProvenance.version, 'dev');
      expect(BuildProvenance.isDevBuild, isTrue);
      expect(BuildProvenance.shortCommit, 'dev');
    });

    test('shortCommit keeps seven characters and leaves short values alone', () {
      expect(BuildProvenance.shortenCommit('abc1234def5678'), 'abc1234');
      expect(BuildProvenance.shortenCommit('abc1234'), 'abc1234');
      expect(BuildProvenance.shortenCommit('dev'), 'dev');
    });
  });
}
