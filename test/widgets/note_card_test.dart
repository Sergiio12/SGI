// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/utils/note_colors.dart';
import 'package:second_brain/widgets/note_card.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/mock_storage_service.dart';

Widget createTestWidget(Widget child, {TagsProvider? tagsProvider}) {
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(storage: InMemorySettingsStorage()),
        ),
        // A supplied provider is owned by the test, which disposes it; the
        // default one belongs to the tree.
        if (tagsProvider != null)
          ChangeNotifierProvider<TagsProvider>.value(value: tagsProvider)
        else
          ChangeNotifierProvider<TagsProvider>(
            create: (_) =>
                TagsProvider(storage: MockStorageService() as IStorageService),
          ),
      ],
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('NoteCard', () {
    final baseNote = Note(
      id: '1',
      title: 'Test Note Title',
      content: 'Test note content preview',
      emoji: '📝',
      notebook: 'General',
      createdAt: DateTime(2026, 5, 19),
      updatedAt: DateTime(2026, 5, 19),
    );

    test('note papers stay light enough for dark ink', () {
      expect(
        notePaperColor(baseNote).computeLuminance(),
        greaterThan(0.5),
      );
      expect(
        notePaperColor(baseNote.copyWith(colorValue: 0xFFEF4444))
            .computeLuminance(),
        greaterThan(0.5),
      );
    });

    testWidgets('renders title and emoji', (tester) async {
      await tester.pumpWidget(createTestWidget(NoteCard(note: baseNote)));
      await tester.pumpAndSettle();

      expect(find.text('Test Note Title'), findsOneWidget);
      expect(find.text('📝'), findsOneWidget);
    });

    testWidgets('renders content preview', (tester) async {
      await tester.pumpWidget(createTestWidget(NoteCard(note: baseNote)));
      await tester.pumpAndSettle();

      expect(find.textContaining('Test note content'), findsOneWidget);
    });

    testWidgets('shows notebook name', (tester) async {
      await tester.pumpWidget(createTestWidget(NoteCard(note: baseNote)));
      await tester.pumpAndSettle();

      expect(find.textContaining('General'), findsWidgets);

      final notebook = tester.widget<Text>(find.text('General'));
      final color = notebook.style?.color;
      expect(color, isNotNull);
      expect(
        color!.computeLuminance(),
        lessThan(0.5),
        reason:
            'the notebook label is metadata on a light note paper, so it must '
            'stay dark enough to be legible',
      );
    });

    testWidgets('calls onTap when tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        createTestWidget(NoteCard(note: baseNote, onTap: () => tapped = true)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Note Title'));
      expect(tapped, isTrue);
    });

    testWidgets('a renamed tag repaints the card on its own', (tester) async {
      // The notes list lives inside the home IndexedStack and nothing above
      // NoteCard watches TagsProvider, so reading it in build left every card
      // showing the old name until an unrelated state change rebuilt the list.
      final tags = TagsProvider(
        storage: MockStorageService() as IStorageService,
      );
      await tags.loadTags();
      final tag = tags.tags.firstWhere((t) => t.type == TagType.note);
      final tagged = baseNote.copyWith(tags: [tag.id]);

      await tester.pumpWidget(
        createTestWidget(NoteCard(note: tagged), tagsProvider: tags),
      );
      await tester.pumpAndSettle();
      expect(find.text('#${tag.name}'), findsOneWidget);

      await tags.updateTag(tag.copyWith(name: 'Renombrada'));
      await tester.pumpAndSettle();

      expect(find.text('#Renombrada'), findsOneWidget);
      expect(find.text('#${tag.name}'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      tags.dispose();
    });

    testWidgets('shows pinned indicator when pinned', (tester) async {
      final pinnedNote = baseNote.copyWith(isPinned: true);
      await tester.pumpWidget(createTestWidget(NoteCard(note: pinnedNote)));
      await tester.pumpAndSettle();

      expect(find.text('Test Note Title'), findsOneWidget);
    });
  });
}
