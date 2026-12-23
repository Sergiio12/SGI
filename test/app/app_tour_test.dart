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
import 'package:second_brain/features/finance/presentation/widgets/transaction_dialog.dart';
import 'package:second_brain/screen/help/help_screen.dart';
import 'package:second_brain/screen/home_screen.dart';
import 'package:second_brain/screen/settings/settings_screen.dart';
import 'package:second_brain/screen/trips/trip_form_sheet.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/security/secure_screen_service.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';
import 'package:second_brain/widgets/search_field.dart';
import 'package:second_brain/widgets/quick_capture_sheet.dart';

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

Finder _captureAction(String type) =>
    find.byKey(ValueKey('quick-capture-$type'));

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

  /// Opens the quick capture menu and waits for its destinations to settle.
  Future<void> openQuickCaptureMenu(WidgetTester tester) async {
    await tester.tap(_mainFab());
    final opened = await settleDisk(
      tester,
      () => _captureAction('task').evaluate().isNotEmpty,
    );
    expect(opened, isTrue, reason: 'The quick capture menu did not open');
    await pumpSteps(tester, steps: 6);
  }

  /// Pops whatever dialog or route is on top and lets the transition land.
  Future<void> closeTop(WidgetTester tester) async {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await pumpSteps(tester, steps: 12);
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

  testWidgets('quick capture creates a task', (tester) async {
    await withAppTour(tester, () async {
      await bootHome(tester);
      await openQuickCaptureMenu(tester);

      await tester.tap(_captureAction('task'));
      final sheet = find.byType(QuickCaptureSheet);
      final sheetShown = await settleDisk(
        tester,
        () => sheet.evaluate().isNotEmpty,
      );
      expect(sheetShown, isTrue, reason: 'The quick task sheet did not open');
      await pumpSteps(tester);

      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'Comprar leche mañana !alta #casa',
      );
      await tester.pump();
      await tester.tap(
        find.descendant(of: sheet, matching: find.byType(FilledButton)),
      );

      final created = await settleDisk(tester, () {
        if (sheet.evaluate().isNotEmpty) return false;
        final tasks = tester
            .element(find.byType(HomeScreen))
            .read<TasksProvider>()
            .tasks;
        return tasks.any((task) => task.title == 'Comprar leche');
      });

      expect(
        created,
        isTrue,
        reason: 'The task never reached the provider after saving',
      );
      final saved = tester
          .element(find.byType(HomeScreen))
          .read<TasksProvider>()
          .tasks
          .firstWhere((task) => task.title == 'Comprar leche');
      expect(saved.priority, TaskPriority.high);
      final casa = tester
          .element(find.byType(HomeScreen))
          .read<TagsProvider>()
          .tags
          .firstWhere((tag) => tag.name == 'casa');
      expect(casa.type, TagType.task);
      expect(saved.tags, contains(casa.id));
      expect(saved.dueDate, isNotNull);
      expect(saved.isDateOnlyDue, isTrue);

      // Let any toast raised by the save play out so it cannot cover the
      // screen for the next interaction.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      await pumpSteps(tester);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('every quick capture destination opens', (tester) async {
    await withAppTour(tester, () async {
      await bootHome(tester);

      Future<void> visitCapture(
        String type,
        Finder Function() opened, {
        required String name,
      }) async {
        await openQuickCaptureMenu(tester);
        await tester.tap(_captureAction(type));
        final appeared = await settleDisk(
          tester,
          () => opened().evaluate().isNotEmpty,
        );
        expect(appeared, isTrue, reason: 'The $name destination never opened');
        await pumpSteps(tester);
        await closeTop(tester);
      }

      await visitCapture(
        'note',
        () => find.byKey(const ValueKey('quick-create-sheet')),
        name: 'note',
      );
      await visitCapture(
        'task',
        () => find.byType(QuickCaptureSheet),
        name: 'task',
      );
      await visitCapture(
        'project',
        () => find.byKey(const ValueKey('quick-create-sheet')),
        name: 'project',
      );
      await visitCapture(
        'goal',
        () => find.byKey(const ValueKey('quick-create-sheet')),
        name: 'goal',
      );
      await visitCapture(
        'diary',
        () => find.byKey(const ValueKey('quick-create-sheet')),
        name: 'diary',
      );
      await visitCapture(
        'finance',
        () => find.byType(TransactionDialog),
        name: 'finance',
      );
      await visitCapture(
        'trip',
        () => find.byType(TripFormSheet),
        name: 'trip',
      );
    });
  }, timeout: const Timeout(Duration(minutes: 5)));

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
