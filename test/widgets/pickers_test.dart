// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/notebook_info.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/widgets/notebook_picker.dart';
import 'package:second_brain/widgets/project_picker.dart';

import '../helpers/mock_storage_service.dart';

Widget _host({
  required Widget Function(BuildContext context) builder,
  List<ChangeNotifierProvider<ChangeNotifier>> providers = const [],
}) {
  return MultiProvider(
    providers: providers,
    child: MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: Scaffold(body: Builder(builder: builder)),
    ),
  );
}

void main() {
  testWidgets('project picker filters and returns the chosen project', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final now = DateTime(2030);
    await storage.saveProjects([
      Project(
        id: 'p1',
        title: 'Alpha',
        createdAt: now,
        updatedAt: now,
      ),
      Project(
        id: 'p2',
        title: 'Beta',
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    addTearDown(projects.dispose);
    String? picked = 'unset';

    await tester.pumpWidget(
      _host(
        providers: [
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
        ],
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              picked = await showProjectPickerModal(
                context,
                selectedProjectId: 'p1',
                allowAll: true,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField), 'bet');
    await tester.pump();
    expect(find.text('Alpha'), findsNothing);
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    expect(picked, 'p2');
  });

  testWidgets('notebook picker selects and creates notebooks', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    await storage.saveNotebooks([
      NotebookInfo(name: 'Trabajo', colorHex: '3B82F6'),
      NotebookInfo(name: 'Personal', colorHex: '10B981'),
    ]);
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    addTearDown(notes.dispose);
    String? picked = 'unset';

    await tester.pumpWidget(
      _host(
        providers: [ChangeNotifierProvider<NotesProvider>.value(value: notes)],
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              picked = await showNotebookPickerModal(
                context,
                selectedNotebook: 'Trabajo',
                allowAll: true,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Personal'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Personal'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -80));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();
    expect(picked, 'Personal');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo cuaderno...'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Estudios');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(notes.notebooks, contains('Estudios'));
    expect(picked, 'Estudios');
  });
}
