// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../utils/logging.dart';

/// One change of a release, taken from the message of the commit that
/// introduced it.
class ChangelogNote {
  final String title;
  final String? details;

  /// One of: features, improvements, security. Older entries without a
  /// category fall back to improvements.
  final String category;

  const ChangelogNote({
    required this.title,
    this.details,
    this.category = 'improvements',
  });
}

/// One released version of the app and what it brought.
class ChangelogEntry {
  final String version;
  final int build;
  final String? date;
  final List<ChangelogNote> notes;

  const ChangelogEntry({
    required this.version,
    required this.build,
    this.date,
    this.notes = const [],
  });
}

/// Reads the bundled "what's new" file and decides what the user has not
/// seen yet.
///
/// The content lives in `assets/changelog.json` and is written by
/// `scripts/generate_changelog.py` from the commit messages of the release,
/// so the app never shows a changelog that a commit does not describe.
class ChangelogService {
  static const String assetPath = 'assets/changelog.json';

  /// Settings key with the build whose changelog the user has already seen.
  ///
  /// It is device-local state: it describes this installation and not the
  /// person using it, so it is not part of the exported preferences.
  static const String lastSeenBuildKey = 'changelog_last_seen_build';

  /// The build number of the running app, or zero when it cannot be read.
  static Future<int> currentBuild() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return int.tryParse(info.buildNumber) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<List<ChangelogEntry>>? _cache;

  /// The releases the app knows about, oldest first.
  ///
  /// The asset is immutable for a running app and is read from several
  /// places (inbox, app bar, changelog modal), so parse it once.
  static Future<List<ChangelogEntry>> load() {
    final cached = _cache;
    if (cached != null) return cached;
    return _cache = _loadUncached().then((entries) {
      // A failed read is retried next time instead of hiding the changelog for
      // the rest of the session.
      if (entries.isEmpty) _cache = null;
      return entries;
    });
  }

  static Future<List<ChangelogEntry>> _loadUncached() async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      return parse(raw);
    } catch (error, stack) {
      // A missing or broken changelog must never stop the app from opening.
      logError('ChangelogService.load', error, stack);
      return const [];
    }
  }

  @visibleForTesting
  static List<ChangelogEntry> parse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const [];
      final entries = decoded['entries'];
      if (entries is! List) return const [];

      final parsed = <ChangelogEntry>[];
      for (final item in entries.whereType<Map<String, dynamic>>()) {
        final version = item['version']?.toString().trim() ?? '';
        final build = (item['build'] as num?)?.toInt() ?? 0;
        if (version.isEmpty || build <= 0) continue;

        final notes = <ChangelogNote>[];
        final rawNotes = item['notes'];
        if (rawNotes is List) {
          for (final note in rawNotes.whereType<Map<String, dynamic>>()) {
            final title = note['title']?.toString().trim() ?? '';
            if (title.isEmpty) continue;
            final details = note['details']?.toString().trim() ?? '';
            final category = note['category']?.toString().trim() ?? '';
            notes.add(
              ChangelogNote(
                title: title,
                details: details.isEmpty ? null : details,
                category: category.isEmpty ? 'improvements' : category,
              ),
            );
          }
        }

        final date = item['date']?.toString().trim();
        parsed.add(
          ChangelogEntry(
            version: version,
            build: build,
            date: (date == null || date.isEmpty) ? null : date,
            notes: notes,
          ),
        );
      }
      parsed.sort((a, b) => a.build.compareTo(b.build));
      return parsed;
    } catch (error, stack) {
      logError('ChangelogService.parse', error, stack);
      return const [];
    }
  }

  /// The entries the user has not seen yet.
  ///
  /// Without a marker the app is coming from a build that did not have the
  /// changelog yet, so everything up to the current build is new to the user.
  /// A fresh install does not reach this point: the onboarding writes the
  /// marker of the build that set the app up.
  static List<ChangelogEntry> pending({
    required List<ChangelogEntry> entries,
    required int currentBuild,
    required int lastSeenBuild,
  }) {
    if (currentBuild <= 0) return const [];
    if (lastSeenBuild <= 0) {
      return entries.where((entry) => entry.build <= currentBuild).toList();
    }
    return entries
        .where(
          (entry) => entry.build > lastSeenBuild && entry.build <= currentBuild,
        )
        .toList();
  }
}
