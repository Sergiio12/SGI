// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/app_update_service.dart';

import '../helpers/signed_feed_fixture.dart';

String _rawUrl(String sha) =>
    'https://gist.githubusercontent.com/Sergiio12/$sha/raw/$sha/announcement.json';

Map<String, dynamic> _gist({
  required String sha,
  String title = 'feat: new engine',
  String? details,
  String? publishedAt,
  String description = AppUpdateService.gistDescription,
  String updatedAt = '2026-12-01T10:00:00Z',
  String? htmlUrl,
  String? rawUrl,
  bool public = true,
}) {
  return {
    'description': description,
    'public': public,
    'updated_at': updatedAt,
    'html_url': htmlUrl ?? 'https://gist.github.com/Sergiio12/$sha',
    'files': {
      AppUpdateService.gistFileName: {'raw_url': rawUrl ?? _rawUrl(sha)},
    },
  };
}

http.Client _client(
  List<Map<String, dynamic>> gists,
  Map<String, String> rawBodies, {
  void Function(http.Request)? onList,
}) {
  return MockClient((request) async {
    if (request.url.host == 'gist.githubusercontent.com') {
      final body = rawBodies[request.url.toString()];
      if (body == null) return http.Response('missing', 404);
      return http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    onList?.call(request);
    return http.Response.bytes(
      utf8.encode(jsonEncode(gists)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

void main() {
  group('AppUpdateService.fetchLatestMajor', () {
    test('reads the newest matching gist through its raw file', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [
            _gist(
              sha: 'old',
              title: 'feat: old change',
              updatedAt: '2026-11-01T10:00:00Z',
            ),
            _gist(sha: 'other', description: 'Unrelated public gist'),
            _gist(
              sha: 'major',
              title: 'feat: new engine',
              details: 'Details line\nMore',
              publishedAt: '2026-12-01T09:30:00Z',
              updatedAt: '2026-12-01T09:31:00Z',
            ),
          ],
          {
            _rawUrl('old'): jsonEncode({'sha': 'old', 'title': 'old'}),
            _rawUrl('major'): jsonEncode({
              'sha': 'major',
              'title': 'feat: new engine',
              'details': 'Details line\nMore',
              'publishedAt': '2026-12-01T09:30:00Z',
            }),
          },
        ),
      );

      expect(announcement, isNotNull);
      expect(announcement!.sha, 'major');
      expect(announcement.title, 'feat: new engine');
      expect(announcement.details, 'Details line\nMore');
      expect(announcement.publishedAt, DateTime.utc(2026, 12, 1, 9, 30));
      expect(
        announcement.url.toString(),
        'https://gist.github.com/Sergiio12/major',
      );
    });

    test('accepts a signed announcement when a key is configured', () async {
      final fixture = await SignedFeedFixture.create();
      final payload = jsonEncode({
        'sha': 'major',
        'title': 'feat: signed change',
        'details': 'Signed details',
        'publishedAt': '2026-12-01T09:30:00Z',
      });
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        client: _client(
          [_gist(sha: 'major')],
          {_rawUrl('major'): jsonEncode(await fixture.envelope(payload))},
        ),
        trustedKeys: fixture.trustedKeys,
      );

      expect(announcement, isNotNull);
      expect(announcement!.sha, 'major');
      expect(announcement.title, 'feat: signed change');
      expect(announcement.details, 'Signed details');
      expect(announcement.serial, 1);
    });

    test('rejects an unsigned feed once a key is configured', () async {
      final fixture = await SignedFeedFixture.create();
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        client: _client(
          [_gist(sha: 'legacy')],
          {
            _rawUrl('legacy'): jsonEncode({
              'sha': 'legacy',
              'title': 'legacy change',
            }),
          },
        ),
        trustedKeys: fixture.trustedKeys,
      );

      expect(announcement, isNull);
    });

    test('asks the public gists endpoint for the announcements', () async {
      http.Request? listRequest;
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [_gist(sha: 'abc', title: 'feat: from the network')],
          {
            _rawUrl('abc'): jsonEncode({
              'sha': 'abc',
              'title': 'feat: from the network',
            }),
          },
          onList: (request) => listRequest = request,
        ),
      );

      expect(listRequest?.url.host, 'api.github.com');
      expect(listRequest?.url.path, '/users/Sergiio12/gists');
      expect(listRequest?.url.queryParameters['per_page'], '100');
      expect(listRequest?.headers['Accept'], 'application/vnd.github+json');
      expect(announcement?.sha, 'abc');
    });

    test(
      'does not fall back to an older gist when the newest is malformed',
      () async {
        final announcement = await AppUpdateService.fetchLatestMajor(
          allowUnsignedMigration: true,
          trustedKeys: const {},
          client: _client(
            [
              _gist(sha: 'broken', updatedAt: '2026-12-02T10:00:00Z'),
              _gist(
                sha: 'valid',
                title: 'feat: valid announcement',
                updatedAt: '2026-12-01T10:00:00Z',
              ),
            ],
            {
              _rawUrl('broken'): 'not json',
              _rawUrl('valid'): jsonEncode({
                'sha': 'valid',
                'title': 'feat: valid announcement',
              }),
            },
          ),
        );

        expect(announcement, isNull);
      },
    );

    test(
      'does not fall back when the newest signed gist fails verification',
      () async {
        final fixture = await SignedFeedFixture.create();
        final validPayload = jsonEncode({
          'sha': 'older',
          'title': 'feat: older valid announcement',
        });
        final tampered = await fixture.envelope(
          jsonEncode({'sha': 'other', 'title': 'feat: other'}),
        );
        tampered['payload'] = jsonEncode({
          'sha': 'newer',
          'title': 'feat: newer forged',
        });
        final announcement = await AppUpdateService.fetchLatestMajor(
          client: _client(
            [
              _gist(sha: 'newer', updatedAt: '2026-12-02T10:00:00Z'),
              _gist(sha: 'older', updatedAt: '2026-12-01T10:00:00Z'),
            ],
            {
              _rawUrl('newer'): jsonEncode(tampered),
              _rawUrl('older'): jsonEncode(
                await fixture.envelope(validPayload),
              ),
            },
          ),
          trustedKeys: fixture.trustedKeys,
        );
        expect(announcement, isNull);
      },
    );

    test(
      'fails closed without configured keys unless migration is explicit',
      () async {
        final announcement = await AppUpdateService.fetchLatestMajor(
          client: _client(
            [_gist(sha: 'legacy')],
            {
              _rawUrl('legacy'): jsonEncode({
                'sha': 'legacy',
                'title': 'legacy change',
              }),
            },
          ),
        );
        expect(announcement, isNull);
      },
    );

    test('rejects an older serial than the accepted minimum', () async {
      final fixture = await SignedFeedFixture.create();
      final payload = jsonEncode({
        'sha': 'major',
        'title': 'feat: signed change',
      });
      final announcement = await AppUpdateService.fetchLatestMajor(
        client: _client(
          [_gist(sha: 'major')],
          {
            _rawUrl('major'): jsonEncode(
              await fixture.envelope(payload, serial: 4),
            ),
          },
        ),
        trustedKeys: fixture.trustedKeys,
        minSerial: 5,
      );
      expect(announcement, isNull);
    });

    test('ignores private gists even if the description matches', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [_gist(sha: 'private', public: false)],
          {
            _rawUrl('private'): jsonEncode({
              'sha': 'private',
              'title': 'private announcement',
            }),
          },
        ),
      );
      expect(announcement, isNull);
    });

    test('truncates titles and details without splitting emojis', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [_gist(sha: 'emoji')],
          {
            _rawUrl('emoji'): jsonEncode({
              'sha': 'emoji',
              'title': '😀' * 200,
              'details': '🚀' * 800,
            }),
          },
        ),
      );
      expect(announcement, isNotNull);
      for (final value in [announcement!.title, announcement.details!]) {
        expect(value.runes.length, lessThanOrEqualTo(600));
        expect(utf8.decode(utf8.encode(value)), value);
        expect(value.endsWith('…'), isTrue);
      }
      expect(announcement.title.runes.length, lessThanOrEqualTo(140));
    });

    test('ignores malformed gists and files', () async {
      expect(
        await AppUpdateService.fetchLatestMajor(
          allowUnsignedMigration: true,
          trustedKeys: const {},
          client: _client(
            [
              _gist(sha: 'wrong', description: 'Other'),
              _gist(sha: 'no-raw', rawUrl: ''),
              _gist(sha: 'no-sha'),
              _gist(sha: 'no-title', title: ''),
              _gist(sha: 'empty'),
            ],
            {
              _rawUrl('no-sha'): jsonEncode({'title': 'no sha'}),
              _rawUrl('no-title'): jsonEncode({'sha': 'no-title', 'title': ''}),
              _rawUrl('empty'): jsonEncode(<String, dynamic>{}),
            },
          ),
        ),
        isNull,
      );
    });

    test('does not trust a non-gist html_url', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [_gist(sha: 'abc123', htmlUrl: 'https://example.com/evil')],
          {
            _rawUrl('abc123'): jsonEncode({'sha': 'abc123', 'title': 'change'}),
          },
        ),
      );

      expect(announcement!.url.toString(), 'https://gist.github.com/Sergiio12');
    });

    test('caps long titles and details', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: _client(
          [_gist(sha: 'long')],
          {
            _rawUrl('long'): jsonEncode({
              'sha': 'long',
              'title': List.filled(40, 'title ').join(),
              'details': List.filled(120, 'detail ').join(),
            }),
          },
        ),
      );

      expect(announcement, isNotNull);
      expect(announcement!.title.length, lessThanOrEqualTo(140));
      expect(announcement.details!.length, lessThanOrEqualTo(600));
    });

    test('returns null instead of failing when the network is down', () async {
      final announcement = await AppUpdateService.fetchLatestMajor(
        allowUnsignedMigration: true,
        trustedKeys: const {},
        client: MockClient((_) async => throw http.ClientException('offline')),
      );

      expect(announcement, isNull);
    });
  });

  group('AppUpdateService.isNewerThanBuild', () {
    final announcement = AppUpdateAnnouncement(
      sha: 'abc',
      title: 'change',
      publishedAt: DateTime.utc(2026, 12, 1, 10),
      url: Uri.parse('https://gist.github.com/Sergiio12/abc'),
    );

    test('keeps changes committed after the installed build', () {
      final olderBuild =
          DateTime.utc(2026, 12, 1, 9).millisecondsSinceEpoch ~/ 1000;
      expect(
        AppUpdateService.isNewerThanBuild(announcement, olderBuild),
        isTrue,
      );
    });

    test('hides changes already included in the installed build', () {
      final newerBuild =
          DateTime.utc(2026, 12, 2).millisecondsSinceEpoch ~/ 1000;
      expect(
        AppUpdateService.isNewerThanBuild(announcement, newerBuild),
        isFalse,
      );
    });

    test('stays permissive when the build format is unknown', () {
      expect(AppUpdateService.isNewerThanBuild(announcement, 0), isTrue);
    });
  });

  group('AppUpdateService offering', () {
    final announcement = AppUpdateAnnouncement(
      sha: 'abc',
      title: 'change',
      publishedAt: DateTime.utc(2026, 12, 1, 10),
      url: Uri.parse('https://gist.github.com/Sergiio12/abc'),
    );

    test('throttles GitHub checks for one hour', () {
      final now = DateTime.utc(2026, 12, 1, 12);

      expect(AppUpdateService.isCheckDue(null, now), isTrue);
      expect(
        AppUpdateService.isCheckDue(
          now.subtract(const Duration(minutes: 59)),
          now,
        ),
        isFalse,
      );
      expect(
        AppUpdateService.isCheckDue(
          now.subtract(const Duration(hours: 1)),
          now,
        ),
        isTrue,
      );
      // A clock moved backwards must not block checks until it catches up.
      expect(
        AppUpdateService.isCheckDue(now.add(const Duration(minutes: 5)), now),
        isTrue,
      );
    });

    test('never offers the same commit twice', () {
      expect(
        AppUpdateService.shouldOffer(
          announcement: announcement,
          installedBuild: 0,
          lastSeenSha: 'abc',
        ),
        isFalse,
      );
      expect(
        AppUpdateService.shouldOffer(
          announcement: announcement,
          installedBuild: 0,
          lastSeenSha: '',
        ),
        isTrue,
      );
    });

    test('does not offer changes already inside the installed build', () {
      final newerBuild =
          DateTime.utc(2026, 12, 2).millisecondsSinceEpoch ~/ 1000;

      expect(
        AppUpdateService.shouldOffer(
          announcement: announcement,
          installedBuild: newerBuild,
          lastSeenSha: '',
        ),
        isFalse,
      );
    });
  });
}
