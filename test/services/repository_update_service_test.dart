// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:second_brain/services/official_channel.dart';
import 'package:second_brain/services/repository_update_service.dart';

void main() {
  test('default channel points to original SGI repository raw channel', () {
    expect(
      OfficialChannel.defaultRepositoryBaseUrl,
      'https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel',
    );
    expect(
      OfficialChannel.fileUri(
        OfficialChannel.defaultRepositoryBaseUrl,
        'update-manifest.json',
      ).toString(),
      'https://raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel/update-manifest.json',
    );
  });

  test('parses #MAJOR and #MINOR commits and ignores untagged ones', () {
    final data = {
      'commits': [
        {
          'sha': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'html_url': 'https://github.com/Sergiio12/SGI/commit/aaaa',
          'commit': {
            'message': 'feat: #MAJOR nuevo motor\n\nDetalles',
            'committer': {'date': '2026-12-15T10:00:00Z'},
          },
        },
        {
          'sha': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'commit': {
            'message': 'fix: #minor mejora pequeña',
            'author': {'date': '2026-12-15T11:00:00Z'},
          },
        },
        {
          'sha': 'cccccccccccccccccccccccccccccccccccccccc',
          'commit': {'message': 'chore: sin etiqueta'},
        },
      ],
    };
    final commits = RepositoryUpdateService.parseCompareResponse(data);
    expect(commits, hasLength(2));
    expect(commits[0].tag, '#MAJOR');
    expect(commits[0].shortSha, 'aaaaaaa');
    expect(commits[0].subject, 'feat: #MAJOR nuevo motor');
    expect(commits[0].url, 'https://github.com/Sergiio12/SGI/commit/aaaa');
    expect(commits[1].tag, '#MINOR');
    expect(commits[1].url, contains('/commit/bbbb'));
  });

  test(
    'fetchRequiredCommits resolves default branch and calls compare API',
    () async {
      final requested = <String>[];
      final client = MockClient((request) async {
        requested.add(request.url.toString());
        if (request.url.path == '/repos/Sergiio12/SGI') {
          return http.Response(
            jsonEncode({'default_branch': 'desarrollo'}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path ==
            '/repos/Sergiio12/SGI/compare/1234567890abcdef1234567890abcdef12345678...desarrollo') {
          return http.Response(
            jsonEncode({
              'commits': [
                {
                  'sha': '1234567890abcdef1234567890abcdef12345678',
                  'commit': {
                    'message': 'feat: #MAJOR cambio remoto',
                    'committer': {'date': '2026-12-15T10:00:00Z'},
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('not found', 404);
      });
      final commits = await RepositoryUpdateService.fetchRequiredCommits(
        client: client,
        installedCommit: '1234567890abcdef1234567890abcdef12345678',
      );
      expect(requested.first, 'https://api.github.com/repos/Sergiio12/SGI');
      expect(
        requested.last,
        contains(
          '/compare/1234567890abcdef1234567890abcdef12345678...desarrollo',
        ),
      );
      expect(commits.single.tag, '#MAJOR');
    },
  );

  test('dev builds and network failures return no required commits', () async {
    expect(
      await RepositoryUpdateService.fetchRequiredCommits(
        installedCommit: 'dev',
      ),
      isEmpty,
    );
    final failing = MockClient((_) async => http.Response('error', 404));
    expect(
      await RepositoryUpdateService.fetchRequiredCommits(
        client: failing,
        installedCommit: '1234567890abcdef1234567890abcdef12345678',
      ),
      isEmpty,
    );
  });
}
