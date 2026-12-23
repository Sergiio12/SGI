// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/changelog_service.dart';

const String _changelog = '''
{
  "entries": [
    {
      "version": "2.1.15-beta",
      "build": 1790509175,
      "date": "2026-10-22",
      "notes": [
        {
          "title": "el buscador de películas vuelve a funcionar",
          "details": "El catálogo de iTunes ya no las sirve."
        },
        {"title": "toda la app respeta el safe area"}
      ]
    },
    {
      "version": "2.1.14-beta",
      "build": 1790509174,
      "date": "2026-10-15",
      "notes": [{"title": "fotos de destinos correctas"}]
    }
  ]
}
''';

void main() {
  // The bundled changelog is read through the asset bundle.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChangelogService.parse', () {
    test('reads the entries and sorts them by build number', () {
      final entries = ChangelogService.parse(_changelog);

      expect(entries, hasLength(2));
      expect(entries.first.version, '2.1.14-beta');
      expect(entries.last.version, '2.1.15-beta');
      expect(entries.last.notes, hasLength(2));
      expect(entries.last.notes.first.title, 'el buscador de películas vuelve a funcionar');
      expect(entries.last.notes.first.details, 'El catálogo de iTunes ya no las sirve.');
      expect(entries.last.notes.last.details, isNull);
    });

    test('ignores malformed entries instead of failing', () {
      final entries = ChangelogService.parse('''
{
  "entries": [
    {"version": "", "build": 1790509175},
    {"version": "2.1.15-beta"},
    {"version": "2.1.15-beta", "build": 1790509175, "notes": "not a list"}
  ]
}
''');

      expect(entries, hasLength(1));
      expect(entries.single.notes, isEmpty);
    });

    test('a broken file does not throw', () {
      expect(ChangelogService.parse('not json'), isEmpty);
      expect(ChangelogService.parse('[]'), isEmpty);
    });
  });

  test('the bundled changelog is readable and keeps its accents', () async {
    final entries = await ChangelogService.load();

    expect(entries, isNotEmpty);
    final text = entries
        .expand((entry) => entry.notes)
        .map((note) => '${note.title} ${note.details ?? ''}')
        .join(' ');
    // A file read with the wrong code page shows these two characters.
    expect(text, isNot(contains('Ã')));
    expect(text, isNot(contains('�')));
  });

  group('ChangelogService.pending', () {    final entries = ChangelogService.parse(_changelog);

    test('an app that comes from a build without changelog sees everything', () {
      final pending = ChangelogService.pending(
        entries: entries,
        currentBuild: 1790509175,
        lastSeenBuild: 0,
      );

      expect(pending.map((entry) => entry.version),
          ['2.1.14-beta', '2.1.15-beta']);
    });

    test('an update shows only the builds the user did not see', () {
      final pending = ChangelogService.pending(
        entries: entries,
        currentBuild: 1790509175,
        lastSeenBuild: 1790509174,
      );

      expect(pending, hasLength(1));
      expect(pending.single.version, '2.1.15-beta');
    });

    test('an update that skips versions shows every version in between', () {
      final pending = ChangelogService.pending(
        entries: entries,
        currentBuild: 1790509175,
        lastSeenBuild: 1790509170,
      );

      expect(pending.map((entry) => entry.version),
          ['2.1.14-beta', '2.1.15-beta']);
    });

    test('the same build or an older one shows nothing', () {
      expect(
        ChangelogService.pending(
          entries: entries,
          currentBuild: 1790509174,
          lastSeenBuild: 1790509174,
        ),
        isEmpty,
      );
      expect(
        ChangelogService.pending(
          entries: entries,
          currentBuild: 1790509170,
          lastSeenBuild: 1790509174,
        ),
        isEmpty,
      );
    });
  });
}
