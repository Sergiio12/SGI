// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/screen/notes/note_editor_screen.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late NotesProvider notes;
  late TagsProvider tags;
  late ProjectsProvider projects;
  late SettingsProvider settings;

  Future<void> pumpEditor(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    storage = MockStorageService();
    notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    tags = TagsProvider(storage: storage);
    projects = ProjectsProvider(storage: storage);
    settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IStorageService>.value(value: storage),
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NoteEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> cleanup(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    projects.dispose();
    tags.dispose();
    notes.dispose();
  }

  testWidgets('the content field fills the writing area above the save bar', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(390, 844));

    expect(find.textContaining('Cuaderno'), findsOneWidget);
    expect(find.textContaining('Etiquetas'), findsOneWidget);

    final content = tester.widget<TextField>(find.byType(TextField).last);
    expect(content.expands, isTrue);
    expect(content.minLines, isNull);
    expect(content.maxLines, isNull);

    final contentBox = tester.getSize(find.byType(TextField).last);
    expect(
      contentBox.height,
      greaterThan(300),
      reason: 'the old editor only reserved eight text lines',
    );
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });

  testWidgets('attachments open in a sheet and keep the editor visible', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(390, 844));

    await tester.tap(find.byTooltip('Archivos adjuntos'));
    await tester.pumpAndSettle();

    expect(
      find.text('Esta nota todavía no tiene archivos adjuntos.'),
      findsOneWidget,
    );
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });

  testWidgets('the writing column stays readable on wide screens', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(1600, 1000));

    final width = tester.getSize(find.byType(TextField).last).width;
    expect(width, lessThanOrEqualTo(860));
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });

  testWidgets('the keyboard keeps the writing area and save action visible', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(390, 844));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(TextField).last).height, greaterThan(80));
    expect(find.text('Guardado'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });

  testWidgets('formatting toolbar wraps and prefixes note content', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(390, 844));

    final content = find.byType(TextField).last;
    await tester.enterText(content, 'hola');
    tester.widget<TextField>(content).controller!.selection =
        const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pump();
    await tester.tap(find.byTooltip('Negrita'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(content).controller!.text, '**hola**');

    await tester.tap(find.byTooltip('Lista con viñetas'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(content).controller!.text, '• **hola**');
    expect(tester.takeException(), isNull);

    await cleanup(tester);
  });
}
