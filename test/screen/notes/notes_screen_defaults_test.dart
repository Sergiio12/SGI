// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/screen/notes/notes_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

Note _note(
  String id,
  String title,
  DateTime updatedAt, {
  bool isPinned = false,
}) => Note(
  id: id,
  title: title,
  content: 'content-$id',
  emoji: '📝',
  notebook: 'General',
  isPinned: isPinned,
  createdAt: updatedAt,
  updatedAt: updatedAt,
);

void main() {
  late MockStorageService storage;
  late NotesProvider notes;
  late TagsProvider tags;
  late SettingsProvider settings;

  Future<void> pumpNotes(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: NotesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> buildProviders(List<Note> seeded) async {
    storage = MockStorageService();
    await storage.saveNotes(seeded);
    notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    tags = TagsProvider(storage: storage);
    settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
  }

  Future<void> cleanup(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    notes.dispose();
    tags.dispose();
  }

  testWidgets('notes open in the grid view configured as default', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([_note('n1', 'Alpha', DateTime(2026, 10, 1))]);
    await settings.setScreenDefault('notes_view', 'grid');

    await pumpNotes(tester);

    expect(find.byKey(const ValueKey('grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('list')), findsNothing);

    await cleanup(tester);
  });

  testWidgets('the masonry grid fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([
      _note('n1', 'Bienvenido a tu Segundo Cerebro', DateTime(2026, 10, 1)),
      _note('n2', 'Todo en un solo lugar', DateTime(2026, 10, 2)),
      _note('n3', 'Hacer una lista', DateTime(2026, 10, 3)),
      _note('n4', 'Revisión semanal', DateTime(2026, 10, 4)),
    ]);
    await settings.setScreenDefault('notes_view', 'grid');

    await pumpNotes(tester);

    expect(find.byKey(const ValueKey('grid')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });

  testWidgets('changes a note colour from its card', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([
      _note('n1', 'Colourful note', DateTime(2026, 10, 1)),
    ]);
    await settings.setScreenDefault('notes_view', 'grid');

    await pumpNotes(tester);

    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('color-choice-${0xFFF97316}')));
    await tester.pumpAndSettle();

    expect(notes.notes.single.colorValue, 0xFFF97316);

    await cleanup(tester);
  });

  testWidgets('pinned notes use the shared section header', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([
      _note('pinned', 'Pinned note', DateTime(2026, 10, 1), isPinned: true),
      _note('normal', 'Normal note', DateTime(2026, 10, 2)),
    ]);

    await pumpNotes(tester);

    expect(find.text('Ancladas'), findsOneWidget);
    final pinned = tester.getTopLeft(find.text('Pinned note')).dy;
    final normal = tester.getTopLeft(find.text('Normal note')).dy;
    expect(pinned, lessThan(normal));

    await cleanup(tester);
  });

  testWidgets('notes open with the default sort preference applied', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([
      _note('n1', 'Alpha', DateTime(2026, 10, 1)),
      _note('n2', 'Bravo', DateTime(2026, 10, 2)),
      _note('n3', 'Charlie', DateTime(2026, 10, 3)),
    ]);
    await settings.setScreenDefault('notes_sort', 'title');
    await settings.setScreenDefault('notes_view', 'list');

    await pumpNotes(tester);

    final alpha = tester.getTopLeft(find.text('Alpha'));
    final bravo = tester.getTopLeft(find.text('Bravo'));
    final charlie = tester.getTopLeft(find.text('Charlie'));
    expect(alpha.dy, lessThan(bravo.dy));
    expect(bravo.dy, lessThan(charlie.dy));

    await cleanup(tester);
  });
}
