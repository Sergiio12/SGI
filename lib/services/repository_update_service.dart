// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/logging.dart';
import 'network/sgi_http.dart';

/// A new commit pushed to the original repository tagged #MAJOR or #MINOR.
class RequiredCommit {
  final String sha;
  final String shortSha;
  final String subject;
  final String tag;
  final String? date;
  final String url;

  const RequiredCommit({
    required this.sha,
    required this.shortSha,
    required this.subject,
    required this.tag,
    required this.url,
    this.date,
  });
}

/// Detects new #MAJOR / #MINOR commits in the original SGI repository after
/// the installed build commit. Such commits make updating the app mandatory.
abstract final class RepositoryUpdateService {
  static const String owner = 'Sergiio12';
  static const String repo = 'SGI';
  static const String repositoryUrl = 'https://github.com/$owner/$repo';
  static const String releasesUrl = '$repositoryUrl/releases';
  static const String _apiBase = 'https://api.github.com/repos/$owner/$repo';

  static final RegExp _tagPattern = RegExp(
    r'#\s*(MAJOR|MINOR)\b',
    caseSensitive: false,
  );
  static final RegExp _commitPattern = RegExp(r'^[0-9a-fA-F]{7,40}$');

  static const Map<String, String> _headers = {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  @visibleForTesting
  static List<RequiredCommit> parseCompareResponse(Object? data) {
    if (data is! Map) return const [];
    final commits = data['commits'];
    if (commits is! List) return const [];
    return _parseCommits(commits);
  }

  static List<RequiredCommit> _parseCommits(Iterable<dynamic> commits) {
    final out = <RequiredCommit>[];
    for (final raw in commits) {
      if (raw is! Map) continue;
      final commit = raw['commit'];
      if (commit is! Map) continue;
      final message = commit['message']?.toString() ?? '';
      final match = _tagPattern.firstMatch(message);
      if (match == null) continue;
      final sha = raw['sha']?.toString().trim() ?? '';
      if (sha.isEmpty) continue;
      final subject = message.split('\n').first.trim();
      final committer = commit['committer'];
      final author = commit['author'];
      final date =
          (committer is Map ? committer['date']?.toString() : null) ??
          (author is Map ? author['date']?.toString() : null);
      final url = raw['html_url']?.toString() ?? '$repositoryUrl/commit/$sha';
      out.add(
        RequiredCommit(
          sha: sha,
          shortSha: sha.length <= 7 ? sha : sha.substring(0, 7),
          subject: subject,
          tag: '#${match.group(1)!.toUpperCase()}',
          date: date,
          url: url,
        ),
      );
    }
    return out;
  }

  /// Returns tagged commits newer than [installedCommit] (embedded at build
  /// time). Returns an empty list for dev builds, private/offline repos or
  /// network errors so the app never bricks without a published update.
  static Future<List<RequiredCommit>> fetchRequiredCommits({
    http.Client? client,
    String? installedCommit,
    int installedBuild = 0,
  }) async {
    final commit = installedCommit?.trim() ?? '';
    if (!_commitPattern.hasMatch(commit)) return const [];
    try {
      final repoData = await SgiHttp.getJson(
        Uri.parse(_apiBase),
        headers: _headers,
        timeout: const Duration(seconds: 12),
        maxBytes: 128 * 1024,
        client: client,
      );
      final defaultBranch = repoData is Map
          ? repoData['default_branch']?.toString().trim() ?? ''
          : '';
      final branch = defaultBranch.isEmpty ? 'HEAD' : defaultBranch;
      final data = await SgiHttp.getJson(
        Uri.parse('$_apiBase/compare/$commit...$branch'),
        headers: _headers,
        timeout: const Duration(seconds: 12),
        maxBytes: 4 * 1024 * 1024,
        client: client,
      );
      return parseCompareResponse(data);
    } catch (error, stack) {
      AppLogger().warning(
        'RepositoryUpdateService: could not compare repository commits',
        category: LogCategory.network,
        zone: LogZone.sync,
        error: error,
        stack: stack,
      );
      return const [];
    }
  }
}
