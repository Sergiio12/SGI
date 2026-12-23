// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/trash_provider.dart';
import 'package:second_brain/widgets/app_chrome.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/mock_storage_service.dart';

Future<Widget> _chromeApp(
  List<ChangeNotifier> owned, {
  Widget? child,
  bool showHeader = false,
}) async {
  final storage = MockStorageService();
  final tasks = TasksProvider(storage: storage);
  await tasks.loadTasks();
  final notes = NotesProvider(storage: storage);
  await notes.loadNotes();
  final trash = TrashProvider(storage: storage);
  final settings = SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );
  await settings.load();
  owned.addAll([tasks, notes, trash, settings]);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TasksProvider>.value(value: tasks),
      ChangeNotifierProvider<NotesProvider>.value(value: notes),
      ChangeNotifierProvider<TrashProvider>.value(value: trash),
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
    ],
    child: MaterialApp(
      locale: const Locale('es'),
      theme: BrainTheme.darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppChromeShell(
        showHeader: showHeader,
        child:
            child ??
            const Scaffold(body: Center(child: Text('DETALLE'))),
      ),
    ),
  );
}

void main() {
  testWidgets('chrome keeps the professional header and footer on phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final owned = <ChangeNotifier>[];
    addTearDown(() {
      for (final provider in owned) {
        provider.dispose();
      }
    });
    await tester.pumpWidget(await _chromeApp(owned, showHeader: true));
    await tester.pumpAndSettle();

    expect(find.byType(AppChromeHeader), findsOneWidget);
    expect(find.byType(AppChromeFooter), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppChromeHeader),
        matching: find.text('Panel'),
      ),
      findsOneWidget,
    );
    expect(find.text('DETALLE'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
  });

  testWidgets('chrome keeps header and sidebar on desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final owned = <ChangeNotifier>[];
    addTearDown(() {
      for (final provider in owned) {
        provider.dispose();
      }
    });
    await tester.pumpWidget(await _chromeApp(owned, showHeader: true));
    await tester.pumpAndSettle();

    expect(find.byType(AppChromeHeader), findsOneWidget);
    expect(find.byType(AppChromeFooter), findsNothing);
    expect(find.text('DETALLE'), findsOneWidget);
  });

  testWidgets('pushed screens keep a single header owned by the screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final owned = <ChangeNotifier>[];
    addTearDown(() {
      for (final provider in owned) {
        provider.dispose();
      }
    });
    await tester.pumpWidget(
      await _chromeApp(
        owned,
        child: Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: const Center(child: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppChromeHeader), findsNothing);
    expect(find.byType(AppBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Settings'),
      ),
      findsOneWidget,
    );
    expect(find.byType(AppChromeFooter), findsOneWidget);
    expect(find.text('CONTENIDO'), findsOneWidget);
  });
}
