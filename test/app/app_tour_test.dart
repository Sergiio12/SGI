// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/app_bootstrap.dart';
import 'package:second_brain/config/navigation_tabs.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';
import 'package:second_brain/screen/help/help_screen.dart';
import 'package:second_brain/screen/home_screen.dart';
import 'package:second_brain/screen/settings/settings_screen.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/security/secure_screen_service.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';
import 'package:second_brain/widgets/search_field.dart';

import '../helpers/memory_secure_value_store.dart';

/// Pumps real asynchronous work through the fake clock of a widget test.
///
/// The fake clock does not advance on its own, and real file IO only
/// completes while the test yields to the event loop, so the two are
/// interleaved until [done] reports success or the budget runs out.
///
/// Exceptions reported while pumping are drained here: the environment noise
/// (a font that cannot be downloaded) is dropped, and anything the
/// application actually produced fails the test on the spot.
Future<bool> settleDisk(
  WidgetTester tester,
  bool Function() done, {
  int maxIterations = 600,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var i = 0; i < maxIterations; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(step);
    drainExceptions(tester);
    if (done()) return true;
  }
  return false;
}

/// Advances the clock in fixed steps while still yielding to real IO.
Future<void> pumpSteps(
  WidgetTester tester, {
  int steps = 10,
  Duration step = const Duration(milliseconds: 60),
}) async {
  for (var i = 0; i < steps; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(step);
    drainExceptions(tester);
  }
}

/// Drains the exceptions reported so far. The application must stay silent:
/// any exception fails the test on the spot.
///
/// Returns true when at least one exception had to be taken.
bool drainExceptions(WidgetTester tester) {
  var took = false;
  while (true) {
    final Object? exception = tester.takeException();
    if (exception == null) return took;
    took = true;
    fail('The application reported an exception: $exception');
  }
}

/// Waits until the application stops producing exceptions.
///
/// Anything still in flight (font downloads, provider loads, background
/// backups) has to land while the test can still observe it, otherwise the
/// test framework reports it as a failure after the test completed.
Future<void> settleQuiet(
  WidgetTester tester, {
  int maxIterations = 200,
  int quietNeeded = 15,
}) async {
  var quiet = 0;
  for (var i = 0; i < maxIterations && quiet < quietNeeded; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    quiet = drainExceptions(tester) ? 0 : quiet + 1;
  }
}

/// Guards one tour of the running application.
///
/// Restores the globals the application installs on itself and waits for the
/// asynchronous work still in flight to land while the test can still see it.
Future<void> withAppTour(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final previousErrorWidgetBuilder = ErrorWidget.builder;
  try {
    await body();
    await settleQuiet(tester);
  } finally {
    ErrorWidget.builder = previousErrorWidgetBuilder;
  }
}

Finder _mainFab() => find.byWidgetPredicate(
  (widget) => widget is FloatingActionButton && widget.tooltip != null,
);

Finder _appBarIcon(IconData icon) =>
    find.descendant(of: find.byType(AppBar), matching: find.byIcon(icon));

/// Storage whose first `flushIndex` blocks, to hold the first lifecycle flush
/// open while a second pause arrives.
class _BlockingFlushStorage extends FileStorageService {
  _BlockingFlushStorage({
    required StorageEngine engine,
    required BackupManager backupManager,
  }) : super(engine: engine, backupManager: backupManager);

  final firstFlushStarted = Completer<void>();
  final releaseFirstFlush = Completer<void>();
  int flushCalls = 0;

  @override
  Future<void> flushIndex() async {
    flushCalls++;
    if (flushCalls == 1) {
      firstFlushStarted.complete();
      await releaseFirstFlush.future;
    }
    await super.flushIndex();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const packageInfoChannel = MethodChannel(
    'dev.fluttercommunity.plus/package_info',
  );

  setUpAll(() {
    // The real application downloads Inter at runtime; let the test do the
    // same. The test binding replaces the global HTTP client with one that
    // always answers 400, which would make every text style in the app
    // report a failure, so the real client is restored here.
    HttpOverrides.global = null;
  });

  late Directory tempDir;

  setUp(() {
    // The service keeps a static queue across tests; a future queued in the
    // previous test's fake-async zone must not block the next test's boot.
    SecureScreenService.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('sgi_app_tour_');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, (call) async {
      final directory = Directory(
        '${tempDir.path}${Platform.pathSeparator}${call.method}',
      )..createSync(recursive: true);
      return directory.path;
    });
    messenger.setMockMethodCallHandler(packageInfoChannel, (call) async {
      if (call.method != 'getAll') return null;
      return <String, String>{
        'appName': 'Second Brain',
        'packageName': 'com.sgi.second_brain',
        'version': '0.0.0',
        'buildNumber': '0',
      };
    });
  });

  tearDown(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, null);
    messenger.setMockMethodCallHandler(packageInfoChannel, null);
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {
      // A locked temporary directory must not fail the next test.
    }
  });

  Future<Widget> buildApp(
    WidgetTester tester, {
    FileStorageService Function(
      StorageEngine engine,
      MemorySecureValueStore store,
    )?
    storageBuilder,
  }) async {
    final widget = await tester.runAsync(() async {
      final store = MemorySecureValueStore();
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: store),
      );
      await engine.init(rootPath: tempDir.path);
      final storage =
          storageBuilder?.call(engine, store) ??
          FileStorageService(
            engine: engine,
            backupManager: BackupManager(engine, secureStore: store),
          );
      return AppBootstrap.build(injectedStorage: storage, secureStore: store);
    });
    expect(
      widget,
      isNotNull,
      reason: 'AppBootstrap.build() did not return a widget',
    );
    return widget!;
  }

  /// Boots the application and waits for the handover to [HomeScreen].
  Future<void> bootHome(WidgetTester tester) async {
    final app = await buildApp(tester);
    await tester.pumpWidget(app);
    await pumpSteps(tester, steps: 4);

    final reachedHome = await settleDisk(
      tester,
      () => find.byType(HomeScreen).evaluate().isNotEmpty,
    );

    expect(
      reachedHome,
      isTrue,
      reason: 'The loading screen never handed over to the home screen',
    );
    await pumpSteps(tester, steps: 6);
  }

  testWidgets('the app boots to the home screen', (tester) async {
    await withAppTour(tester, () async {
      await bootHome(tester);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets(
    'hide in multitasking covers the app when it leaves the foreground',
    (tester) async {
      await withAppTour(tester, () async {
        await bootHome(tester);

        final context = tester.element(find.byType(HomeScreen));
        final settings = Provider.of<SettingsProvider>(context, listen: false);
        await settings.setSecureScreen(true);
        // flush() writes through the encrypted store, so it needs real IO
        // instead of the widget test's fake clock.
        await tester.runAsync(settings.flush);
        await pumpSteps(tester, steps: 4);

        // Nothing covers the app while it is in the foreground.
        expect(find.byIcon(Icons.psychology_rounded), findsNothing);

        // The OS takes the app-switcher snapshot while the app is `inactive`.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        expect(find.byIcon(Icons.psychology_rounded), findsOneWidget);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.byIcon(Icons.psychology_rounded), findsNothing);
      });
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets('a second pause while the first flush runs flushes again', (
    tester,
  ) async {
    await withAppTour(tester, () async {
      late _BlockingFlushStorage storage;
      final app = await buildApp(
        tester,
        storageBuilder: (engine, store) {
          storage = _BlockingFlushStorage(
            engine: engine,
            backupManager: BackupManager(engine, secureStore: store),
          );
          return storage;
        },
      );
      await tester.pumpWidget(app);
      await pumpSteps(tester, steps: 4);
      final reachedHome = await settleDisk(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
      );
      expect(reachedHome, isTrue);
      // Let the startup backup finish before counting the ones from pausing.
      await settleQuiet(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final started = await settleDisk(
        tester,
        () => storage.firstFlushStarted.isCompleted,
      );
      expect(started, isTrue, reason: 'The first flush never started');

      // The second pause arrives while the first flush is still waiting.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      await tester.runAsync(() async {
        storage.releaseFirstFlush.complete();
      });
      final flushedTwice = await settleDisk(
        tester,
        () => storage.flushCalls >= 2,
      );
      expect(flushedTwice, isTrue, reason: 'The second pause was dropped');
      expect(storage.flushCalls, 2);

      final backups = await tester.runAsync(
        () => storage.backupManager.listInternalBackups(),
      );
      expect(backups?.length, 1);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  /// Pops whatever dialog or route is on top and lets the transition land.
  Future<void> closeTop(WidgetTester tester) async {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await pumpSteps(tester, steps: 12);
  }

  Future<void> openTabByIcon(WidgetTester tester, IconData icon) async {
    final sidebar = find.byType(NavigationSidebar);
    final destination = find.descendant(
      of: sidebar,
      matching: find.byIcon(icon),
    );
    await tester.ensureVisible(destination.last);
    await pumpSteps(tester, steps: 4);
    await tester.tap(destination.last);
    await pumpSteps(tester, steps: 12);
  }

  testWidgets('the floating + creates a task on the tasks screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await withAppTour(tester, () async {
      await bootHome(tester);
      await openTabByIcon(tester, Icons.checklist_rounded);

      final context = tester.element(find.byType(HomeScreen));
      final l10n = AppLocalizations.of(context);
      await tester.tap(find.byTooltip(l10n.createTask));
      final sheet = await settleDisk(
        tester,
        () => find.widgetWithText(TextField, l10n.createTask)
            .evaluate()
            .isNotEmpty,
      );
      expect(sheet, isTrue, reason: 'The task creation sheet did not open');
      await pumpSteps(tester, steps: 6);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.createTask),
        'Comprar leche',
      );
      await tester.pump();


      await tester.tap(find.widgetWithText(FilledButton, l10n.createTask));

      await pumpSteps(tester, steps: 10);


      final created = await settleDisk(tester, () {
        final tasks = Provider.of<TasksProvider>(
          tester.element(find.byType(HomeScreen)),
          listen: false,
        ).tasks;
        return tasks.any((task) => task.title == 'Comprar leche');
      });
      expect(
        created,
        isTrue,
        reason: 'The task never reached the provider after saving',
      );
      await tester.pump(const Duration(seconds: 5));
      await pumpSteps(tester);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the floating + adapts to the active module', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await withAppTour(tester, () async {
      await bootHome(tester);
      // Visiting the calendar starts a holiday lookup; its pooled HTTP
      // connection would otherwise leave an idle timer after the test.
      final settings = Provider.of<SettingsProvider>(
        tester.element(find.byType(HomeScreen)),
        listen: false,
      );
      await settings.setShowHolidays(false);
      await pumpSteps(tester, steps: 2);
      final l10n = AppLocalizations.of(tester.element(find.byType(HomeScreen)));

      // Dashboard has no creation action of its own.
      expect(_mainFab(), findsNothing);

      final cases = <IconData, String>{
        Icons.checklist_rounded: l10n.createTask,
        Icons.sticky_note_2_outlined: l10n.createNote,
        Icons.folder_open_outlined: l10n.createProject,
        Icons.track_changes_outlined: l10n.createGoal,
      };
      for (final entry in cases.entries) {
        await openTabByIcon(tester, entry.key);
        expect(
          find.byTooltip(entry.value),
          findsOneWidget,
          reason: 'No contextual + for ${entry.value}',
        );
      }

      // Calendar owns its own day creation action.
      await openTabByIcon(tester, Icons.calendar_month_rounded);
      expect(_mainFab(), findsNothing);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
  testWidgets('help opens the help center', (tester) async {
    await withAppTour(tester, () async {
      await bootHome(tester);

      await tester.tap(_appBarIcon(Icons.help_outline_rounded));
      final opened = await settleDisk(
        tester,
        () => find.byType(HelpScreen).evaluate().isNotEmpty,
      );
      expect(opened, isTrue, reason: 'The help center never opened');
      await pumpSteps(tester);

      expect(find.text('Keyboard shortcuts'), findsNothing);
      expect(find.text('Atajos de teclado'), findsNothing);
      expect(find.byKey(const Key('help-search')), findsOneWidget);

      await closeTop(tester);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a success confirmation reserves space above the header', (
    tester,
  ) async {
    await withAppTour(tester, () async {
      await bootHome(tester);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await pumpSteps(tester, steps: 10);
      final drawer = find.byType(Drawer);
      final destination = find.descendant(
        of: drawer,
        matching: find.byIcon(Icons.folder_open_outlined),
      );
      await tester.ensureVisible(destination);
      await pumpSteps(tester, steps: 4);
      await tester.tap(destination);
      await pumpSteps(tester, steps: 12);

      final search = find.byType(AppSearchField);
      expect(search, findsOneWidget);
      final searchTop = tester.getTopLeft(search).dy;

      getGlobalNotificationController()?.showSuccess('Saved from the test');
      await pumpSteps(tester, steps: 10);

      final card = find.byWidgetPredicate(
        (widget) =>
            widget is SystemMessageCard &&
            widget.message.contains('Saved from the test'),
      );
      expect(card, findsOneWidget);
      final movedSearchTop = tester.getTopLeft(search).dy;
      expect(movedSearchTop, greaterThan(searchTop));
      expect(tester.getBottomLeft(card).dy, lessThanOrEqualTo(movedSearchTop));

      getGlobalNotificationController()?.dismissAll();
      await pumpSteps(tester, steps: 10);
      expect(tester.getTopLeft(search).dy, closeTo(searchTop, 1));
      expect(tester.takeException(), isNull);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('every tab renders', (tester) async {
    await withAppTour(tester, () async {
      await bootHome(tester);

      // Visiting the calendar starts a holiday lookup; its pooled HTTP
      // connection would otherwise leave an idle timer after the test.
      final settings = Provider.of<SettingsProvider>(
        tester.element(find.byType(HomeScreen)),
        listen: false,
      );
      await settings.setShowHolidays(false);
      await pumpSteps(tester, steps: 2);

      for (final tab in AppNavTabs.all) {
        await tester.tap(find.byIcon(Icons.menu_rounded));
        await pumpSteps(tester, steps: 10);
        final drawer = find.byType(Drawer);
        expect(
          drawer.evaluate().isNotEmpty,
          isTrue,
          reason: 'Drawer did not open',
        );
        final destination = find.descendant(
          of: drawer,
          matching: find.byIcon(tab.icon),
        );
        await tester.ensureVisible(destination);
        await pumpSteps(tester, steps: 4);
        await tester.tap(destination);
        await pumpSteps(tester, steps: 10);
        expect(
          _appBarIcon(tab.icon).evaluate().isNotEmpty,
          isTrue,
          reason: 'Tab ${tab.id} did not become the active tab',
        );
      }
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('switching tabs keeps each module state', (tester) async {
    await withAppTour(tester, () async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await bootHome(tester);

      // Keep the calendar from fetching holidays: a pooled HTTP connection
      // would leave an idle timer after the widget tree is disposed.
      final settings = Provider.of<SettingsProvider>(
        tester.element(find.byType(HomeScreen)),
        listen: false,
      );
      await settings.setShowHolidays(false);
      await pumpSteps(tester, steps: 2);

      final sidebar = find.byType(NavigationSidebar);

      Future<void> openTab(IconData icon) async {
        final destination = find.descendant(
          of: sidebar,
          matching: find.byIcon(icon),
        );
        await tester.ensureVisible(destination.last);
        await pumpSteps(tester, steps: 4);
        await tester.tap(destination.last);
        await pumpSteps(tester, steps: 12);
      }

      await openTab(Icons.calendar_month_rounded);
      final calendarReady = await settleDisk(
        tester,
        () => find.byType(CalendarScreen).evaluate().isNotEmpty,
      );
      expect(calendarReady, isTrue, reason: 'Calendar did not open');

      final l10n = AppLocalizations.of(
        tester.element(find.byType(CalendarScreen)),
      );

      String monthTitle() {
        final title = find
            .descendant(
              of: find.descendant(
                of: find.byType(CalendarScreen),
                matching: find.byTooltip(l10n.selectMonth),
              ),
              matching: find.byType(Text),
            )
            .first;
        return tester.widget<Text>(title).data ?? '';
      }

      final initialMonth = monthTitle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(CalendarScreen),
              matching: find.byIcon(Icons.chevron_right_rounded),
            )
            .first,
      );
      await pumpSteps(tester, steps: 4);
      final advancedMonth = monthTitle();
      expect(advancedMonth, isNot(initialMonth));

      await openTab(Icons.sticky_note_2_outlined);
      await openTab(Icons.calendar_month_rounded);

      expect(
        monthTitle(),
        advancedMonth,
        reason: 'The calendar lost its selected month after another tab',
      );
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the settings screen opens from the sidebar', (tester) async {
    await withAppTour(tester, () async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await bootHome(tester);

      final sidebar = find.byType(NavigationSidebar);
      expect(
        sidebar.evaluate().isNotEmpty,
        isTrue,
        reason: 'The wide layout did not render the sidebar',
      );

      await tester.tap(
        find
            .descendant(
              of: sidebar,
              matching: find.byIcon(Icons.settings_outlined),
            )
            .last,
      );
      final opened = await settleDisk(
        tester,
        () => find.byType(SettingsScreen).evaluate().isNotEmpty,
      );
      expect(opened, isTrue, reason: 'Settings never opened');

      await closeTop(tester);
      expect(
        find.byType(HomeScreen).evaluate().isNotEmpty,
        isTrue,
        reason: 'The application did not come back after Settings',
      );
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
}
