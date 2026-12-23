// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/providers/trash_provider.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';
import '../helpers/mock_storage_service.dart';

final _disposables = <void Function()>[];

void _track(void Function() dispose) => _disposables.add(dispose);

Future<void> _cleanup() async {
  for (final dispose in _disposables) {
    dispose();
  }
  _disposables.clear();
}

Future<SettingsProvider> _pumpSidebar(
  WidgetTester tester, {
  SettingsProvider? settings,
}) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final storage = MockStorageService();
  final tasks = TasksProvider(storage: storage);
  await tasks.loadTasks();
  _track(tasks.dispose);
  final trash = TrashProvider(storage: storage);
  await trash.loadTrash();
  _track(trash.dispose);
  final notes = NotesProvider(storage: storage);
  await notes.loadNotes();
  _track(notes.dispose);

  final owned = settings == null;
  final activeSettings = settings ??
      SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
  if (owned) _track(activeSettings.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TasksProvider>.value(value: tasks),
        ChangeNotifierProvider<TrashProvider>.value(value: trash),
        ChangeNotifierProvider<NotesProvider>.value(value: notes),
        ChangeNotifierProvider<SettingsProvider>.value(value: activeSettings),
      ],
      child: const MaterialApp(
        locale: Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NavigationSidebar(
            currentIndex: 0,
            onItemSelected: _ignoreSelection,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return activeSettings;
}

void _ignoreSelection(int index) {}

Finder _sectionIsCollapsed() => find.byWidgetPredicate(
      (widget) =>
          widget is AnimatedCrossFade &&
          widget.crossFadeState == CrossFadeState.showSecond,
    );

Finder _sectionIsExpanded() => find.byWidgetPredicate(
      (widget) =>
          widget is AnimatedCrossFade &&
          widget.crossFadeState == CrossFadeState.showFirst,
    );

void main() {
  tearDown(_cleanup);
  testWidgets('sidebar restores the persisted width and section state',
      (tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    _track(settings.dispose);
    await settings.setSidebarWidth(320);
    await settings.setSidebarPlanningExpanded(false);

    await _pumpSidebar(tester, settings: settings);

    expect(tester.getSize(find.byType(NavigationSidebar)).width, 320);
    // The planning section is collapsed while the main menu stays expanded.
    expect(_sectionIsCollapsed(), findsOneWidget);
    expect(_sectionIsExpanded(), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _cleanup();
  });

  testWidgets('resizing the sidebar persists the new width',
      (tester) async {
    final settings = await _pumpSidebar(tester);
    expect(tester.getSize(find.byType(NavigationSidebar)).width, 240);

    final center = tester.getCenter(find.byType(NavigationSidebar));
    final gesture = await tester.startGesture(Offset(center.dx + 40, center.dy));
    await gesture.moveBy(const Offset(80, 0));
    await gesture.up();
    await tester.pump();

    expect(settings.sidebarWidth, 320);

    await tester.pumpWidget(const SizedBox.shrink());
    await _cleanup();
  });

  testWidgets('collapsing a sidebar section persists the state',
      (tester) async {
    final settings = await _pumpSidebar(tester);
    expect(_sectionIsCollapsed(), findsNothing);
    expect(_sectionIsExpanded(), findsNWidgets(2));

    await tester.tap(find.text('PLANIFICACIÓN'));
    await tester.pump();
    expect(settings.sidebarPlanningExpanded, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpSidebar(tester, settings: settings);
    expect(_sectionIsCollapsed(), findsOneWidget);
    expect(_sectionIsExpanded(), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _cleanup();
  });

  testWidgets('hidden tabs are excluded from the sidebar', (tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    _track(settings.dispose);
    await settings.setHiddenTabs(['diary', 'trips']);

    await _pumpSidebar(tester, settings: settings);

    expect(find.text('Diario'), findsNothing);
    expect(find.text('Viajes'), findsNothing);
    expect(find.text('Tareas'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _cleanup();
  });
}
