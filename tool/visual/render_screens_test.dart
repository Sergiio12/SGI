// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
//
// Headless visual harness. Boots the real application against a temporary
// encrypted store seeded with demo data and writes PNG renders of every
// top-level module to `screenshots/`, so UI work can be reviewed without a
// device.
//
// Run with:
//   flutter test tool/visual/render_screens_test.dart
//
// Each render boots the app with a different landing tab. Driving the running
// app with synthetic taps or key events was unreliable in the test binding
// (the first interaction after the loading route hands over to the shell never
// resolved), while booting straight into a destination is deterministic and
// covers the same pixels.
//
// This file lives outside `test/` on purpose: it produces artefacts and takes
// minutes, so it must not be part of the regular `flutter test` suite.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/app_bootstrap.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/game_item.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/gym_entry.dart';
import 'package:second_brain/models/media_item.dart';
import 'package:second_brain/models/medication.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/parking_record.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/models/trip.dart';
import 'package:second_brain/providers/books_provider.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/game_provider.dart';
import 'package:second_brain/providers/gym_provider.dart';
import 'package:second_brain/providers/media_provider.dart';
import 'package:second_brain/providers/medications_provider.dart';
import 'package:second_brain/providers/parking_provider.dart';
import 'package:second_brain/providers/trips_provider.dart';
import 'package:second_brain/screen/home_screen.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/services/network/sgi_http.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/security/secure_screen_service.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';

import '../../test/helpers/memory_secure_value_store.dart';

/// Cached official feed so the inbox render shows real cards without a GitHub
/// request. The check timestamp is also seeded so the screen uses the cache.
const String _demoOfficialNotifications = '''
{
  "version": 1,
  "notifications": [
    {
      "id": "demo-1",
      "title": "Pautas de medicación y récords de gimnasio",
      "body": "La nueva versión añade pautas con varias horas al día, tomas previstas y récords personales de peso.",
      "publishedAt": "2026-12-08T09:00:00Z",
      "type": "update",
      "url": "https://example.com/update"
    },
    {
      "id": "demo-2",
      "title": "Festivos por comunidad autónoma",
      "body": "Los festivos regionales ya no se mezclan: elige tu comunidad en Ajustes > Región.",
      "publishedAt": "2026-12-05T09:00:00Z",
      "type": "info"
    },
    {
      "id": "demo-3",
      "title": "Mantenimiento del catálogo",
      "body": "La búsqueda de películas y series puede tardar unos minutos durante la actualización del catálogo.",
      "publishedAt": "2026-11-28T09:00:00Z",
      "type": "warning"
    }
  ]
}
''';

/// Section ids whose "Did you know...?" banner is hidden in renders so the
/// screenshots show the module content, not onboarding tips.
final String _demoSeenSectionTips = jsonEncode(const [
  'dashboard',
  'calendar',
  'tasks',
  'projects',
  'goals',
  'notes',
  'diary',
  'finance',
  'trips',
  'parking',
  'media',
  'games',
  'books',
  'medications',
  'gym',
]);
const String kOutDir = 'screenshots';
const Key kShotKey = ValueKey<String>('visual-harness-root');

/// Every framework error raised while rendering one screen.
///
/// This is the point of the harness: a clipped row or a broken subtree must be
/// a result, not something to drain and forget. The previous version did
/// `while (tester.takeException() != null) {}`, which is why it reported twelve
/// successful renders while the phone build was unusable.
final List<String> _renderErrors = <String>[];

/// Material icon font shipped with the SDK. Without it every icon renders as a
/// hollow box and the renders are useless for reviewing hierarchy.
const String _materialIconsPath =
    r'C:\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const packageInfoChannel = MethodChannel(
    'dev.fluttercommunity.plus/package_info',
  );

  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    // The calendar and a few optional features issue real requests. Answer
    // them locally so no socket/timer outlives a render.
    // ignore: invalid_use_of_visible_for_testing_member
    SgiHttp.setClientForTest(MockClient((_) async => http.Response('', 404)));
    // Logs format timestamps with DateFormat; without locale data the boot
    // helper throws before the first frame and nothing can be rendered.
    await initializeDateFormatting();
    await _loadAssetFont('Inter', const [
      'assets/fonts/Inter.ttf',
      'assets/fonts/Inter-Italic.ttf',
    ]);
    await _loadAssetFont('Roboto', const [
      'assets/fonts/Roboto.ttf',
      'assets/fonts/Roboto-Italic.ttf',
    ]);
    await _loadAssetFont('Poppins', const [
      'assets/fonts/Poppins-Regular.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Bold.ttf',
    ]);
    await _loadAssetFont('Nunito', const ['assets/fonts/Nunito.ttf']);
    await _loadAssetFont('Lora', const ['assets/fonts/Lora.ttf']);
    await _loadFileFont('MaterialIcons', _materialIconsPath);
    // Notes and diary show emoji; without this fallback they render as tofu.
    await _loadFileFont('Segoe UI Emoji', r'C:\Windows\Fonts\seguiemj.ttf');
    Directory(kOutDir).createSync(recursive: true);
  });

  setUp(() {
    // Static queue shared between tests in the same isolate: without this the
    // second render awaits a future chained to the previous test's zone.
    // ignore: invalid_use_of_visible_for_testing_member
    SecureScreenService.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('sgi_visual_');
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
        'version': '7.0.0',
        // The inbox only lists changelog entries up to the running build, and
        // 0 hid the whole version history from the render.
        'buildNumber': '1795691273',
      };
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, null);
    messenger.setMockMethodCallHandler(packageInfoChannel, null);
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {
      // A locked temporary directory must not fail the next render.
    }
  });

  Future<void> render(
    WidgetTester tester, {
    required String name,
    required String tab,
    String? route,
    Object? routeArguments,
    Size logicalSize = const Size(390, 844),
    bool light = false,
    String? tapAfterRoute,
    Future<void> Function(WidgetTester tester)? afterPump,
    Map<String, dynamic> settingsOverrides = const {},
  }) async {
    _renderErrors.clear();
    final previousErrorWidgetBuilder = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = previousErrorWidgetBuilder);
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = Size(
      logicalSize.width * 2,
      logicalSize.height * 2,
    );
    addTearDown(tester.view.reset);

    final app = await tester.runAsync(() async {
      final store = MemorySecureValueStore();
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: store),
      );
      await engine.init(rootPath: tempDir.path);
      final storage = FileStorageService(
        engine: engine,
        backupManager: BackupManager(engine, secureStore: store),
      );
      await storage.init();
      await _seedStorage(storage);
      await SettingsStorage(engine).setAll(<String, dynamic>{
        'landing_tab_id': tab,
        'theme_mode': light ? 'light' : 'dark',
        'official_notifications_cache': _demoOfficialNotifications,
        'official_notifications_fetched_at_ms':
            DateTime.now().millisecondsSinceEpoch,
        'official_notifications_last_check_ms':
            DateTime.now().millisecondsSinceEpoch,
        // The harness renders the module, not the "what's new" modal.
        'changelog_last_seen_build': 9999999999,
        'app_update_alerts_enabled': false,
        'app_update_last_check_ms': DateTime.now().millisecondsSinceEpoch,
        'section_tips_seen': _demoSeenSectionTips,
        ...settingsOverrides,
      });
      return AppBootstrap.build(injectedStorage: storage, secureStore: store);
    });

    await tester.pumpWidget(RepaintBoundary(key: kShotKey, child: app!));
    await _waitForHome(tester);
    await _waitForModules(tester);
    if (route != null) {
      final context = tester.element(find.byType(HomeScreen));
      Navigator.of(context).pushNamed(route, arguments: routeArguments);
      await _pumpFrames(tester, 40);
    }
    if (tapAfterRoute != null) {
      final target = find.text(tapAfterRoute);
      if (target.evaluate().isNotEmpty) {
        await tester.tap(target.first);
        await _pumpFrames(tester, 30);
      }
    }
    if (afterPump != null) {
      await afterPump(tester);
      await _pumpFrames(tester, 20);
    }
    await _pumpFrames(tester, 30);
    await _capture(tester, name);
    _writeRenderErrorReport(name);
    // A render with a broken layout is not a successful render, even when the
    // PNG exists. This assertion is what turns the next UI regression into a
    // red test instead of a surprise on the phone.
    expect(
      _hasLayoutErrors,
      isFalse,
      reason: '$name produced framework errors; see $kOutDir/render_errors.txt',
    );
    // Let short background work land while the test can still observe it,
    // then dispose the tree to cancel the providers' timers. The old
    // _settleQuiet loop could leave a guarded pump pending and time out the
    // whole visual suite.
    // The screenshot is already on disk. Unmount through runAsync: disposing
    // the provider tree on the fake-async zone can block on real file I/O.
    // GlobalIndex schedules a short save timer outside the widget tree. Cancel
    // and flush it before unmounting, or the test binding reports a pending
    // timer after disposal.
    // Let short timers (the index save and settings debounce) fire while the
    // tree is still alive, then unmount. This avoids the pending-timer check
    // after disposal without awaiting real file I/O in the fake-async zone.
    // Unmount so provider retry/day timers do not trip the pending-timer
    // invariant after the screenshot. Real file I/O stays off the fake zone.
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('dashboard-phone', (tester) async {
    await render(tester, name: '00-dashboard-phone', tab: 'dashboard');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('tasks-phone', (tester) async {
    await render(tester, name: '01-tasks-phone', tab: 'tasks');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('notes-phone', (tester) async {
    await render(tester, name: '02-notes-phone', tab: 'notes');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('calendar-phone', (tester) async {
    await render(tester, name: '03-calendar-phone', tab: 'calendar');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('projects-phone', (tester) async {
    await render(tester, name: '04-projects-phone', tab: 'projects');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('finance-phone', (tester) async {
    await render(tester, name: '05-finance-phone', tab: 'finance');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('goals-phone', (tester) async {
    await render(tester, name: '06-goals-phone', tab: 'goals');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('media-phone', (tester) async {
    await render(tester, name: '07-media-phone', tab: 'media');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('books-phone', (tester) async {
    await render(tester, name: '08-books-phone', tab: 'books');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('diary-phone', (tester) async {
    await render(tester, name: '13-diary-phone', tab: 'diary');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trips-phone', (tester) async {
    await render(tester, name: '14-trips-phone', tab: 'trips');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('dashboard-no-navbar-labels', (tester) async {
    await render(
      tester,
      name: '18-dashboard-no-navbar-labels',
      tab: 'dashboard',
      logicalSize: const Size(390, 900),
      settingsOverrides: const {'navbar_labels_mode': 'never'},
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('resume-last-tab', (tester) async {
    await render(
      tester,
      name: '19-resume-gym',
      tab: 'dashboard',
      logicalSize: const Size(390, 900),
      settingsOverrides: const {'resume_last_tab': true, 'last_tab_id': 'gym'},
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('behavior-settings-tall', (tester) async {
    await render(
      tester,
      name: '16-behavior-settings',
      tab: 'dashboard',
      route: AppRoutes.behavior,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('navbar-settings-tall', (tester) async {
    await render(
      tester,
      name: '17-navbar-settings',
      tab: 'dashboard',
      route: AppRoutes.navbarConfig,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('appearance-settings-tall', (tester) async {
    await render(
      tester,
      name: '15-appearance-settings',
      tab: 'dashboard',
      route: AppRoutes.appearance,
      logicalSize: const Size(390, 1780),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('dashboard desktop', (tester) async {
    await render(
      tester,
      name: '10-dashboard-desktop',
      tab: 'dashboard',
      logicalSize: const Size(1360, 900),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('tasks desktop', (tester) async {
    await render(
      tester,
      name: '11-tasks-desktop',
      tab: 'tasks',
      logicalSize: const Size(1360, 900),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('dashboard light desktop', (tester) async {
    await render(
      tester,
      name: '20-dashboard-light-desktop',
      tab: 'dashboard',
      logicalSize: const Size(1360, 900),
      light: true,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('tasks light phone', (tester) async {
    await render(
      tester,
      name: '21-tasks-light-phone',
      tab: 'tasks',
      light: true,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('medications-phone', (tester) async {
    await render(
      tester,
      name: '40-medications-phone',
      tab: 'medications',
      logicalSize: const Size(390, 1200),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('gym-phone', (tester) async {
    await render(
      tester,
      name: '41-gym-phone',
      tab: 'gym',
      logicalSize: const Size(390, 1200),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('gym-progress-phone', (tester) async {
    await render(
      tester,
      name: '42-gym-progress-phone',
      tab: 'gym',
      logicalSize: const Size(390, 1200),
      tapAfterRoute: 'Progreso',
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('inbox', (tester) async {
    await render(
      tester,
      name: '30-inbox-phone',
      tab: 'dashboard',
      route: AppRoutes.inbox,
      logicalSize: const Size(390, 1500),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('search', (tester) async {
    await render(
      tester,
      name: '31-search-phone',
      tab: 'dashboard',
      route: AppRoutes.search,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('stats', (tester) async {
    await render(
      tester,
      name: '32-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.stats,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('task metrics', (tester) async {
    await render(
      tester,
      name: '50-task-metrics-phone',
      tab: 'dashboard',
      route: AppRoutes.statsTasks,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('goal metrics', (tester) async {
    await render(
      tester,
      name: '51-goal-metrics-phone',
      tab: 'dashboard',
      route: AppRoutes.statsGoals,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('finance stats', (tester) async {
    await render(
      tester,
      name: '52-finance-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsFinance,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('media stats', (tester) async {
    await render(
      tester,
      name: '53-media-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsMedia,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trips stats', (tester) async {
    await render(
      tester,
      name: '54-trips-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsTrips,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('progress', (tester) async {
    await render(
      tester,
      name: '33-progress-phone',
      tab: 'dashboard',
      route: AppRoutes.progress,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('notifications', (tester) async {
    await render(
      tester,
      name: '35-notifications-phone',
      tab: 'dashboard',
      route: AppRoutes.notifications,
      logicalSize: const Size(390, 2200),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('privacy', (tester) async {
    await render(
      tester,
      name: '36-privacy-phone',
      tab: 'dashboard',
      route: AppRoutes.privacy,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('data', (tester) async {
    await render(
      tester,
      name: '37-data-phone',
      tab: 'dashboard',
      route: AppRoutes.data,
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('games phone', (tester) async {
    await render(
      tester,
      name: '09-games-phone',
      tab: 'games',
      logicalSize: const Size(390, 1000),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('parking phone', (tester) async {
    await render(
      tester,
      name: '12-parking-phone',
      tab: 'parking',
      logicalSize: const Size(390, 1000),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('settings', (tester) async {
    await render(
      tester,
      name: '60-settings-phone',
      tab: 'dashboard',
      route: AppRoutes.settings,
      logicalSize: const Size(390, 1800),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trash', (tester) async {
    await render(
      tester,
      name: '61-trash-phone',
      tab: 'dashboard',
      route: AppRoutes.trash,
      logicalSize: const Size(390, 1000),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('task detail', (tester) async {
    await render(
      tester,
      name: '62-task-detail-phone',
      tab: 'tasks',
      route: AppRoutes.taskDetail,
      routeArguments: 'demo-task-1',
      logicalSize: const Size(390, 2000),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('project detail', (tester) async {
    await render(
      tester,
      name: '63-project-detail-phone',
      tab: 'projects',
      route: AppRoutes.projectDetail,
      routeArguments: 'demo-project',
      logicalSize: const Size(390, 2200),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('goal detail', (tester) async {
    await render(
      tester,
      name: '64-goal-detail-phone',
      tab: 'goals',
      route: AppRoutes.goalDetail,
      routeArguments: 'demo-goal-1',
      logicalSize: const Size(390, 1800),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('event detail', (tester) async {
    await render(
      tester,
      name: '65-event-detail-phone',
      tab: 'calendar',
      route: AppRoutes.eventDetail,
      routeArguments: 'demo-event-1',
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('note detail', (tester) async {
    await render(
      tester,
      name: '66-note-detail-phone',
      tab: 'notes',
      route: AppRoutes.noteDetail,
      routeArguments: 'demo-note-1',
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('note editor', (tester) async {
    await render(
      tester,
      name: '67-note-editor-phone',
      tab: 'notes',
      route: AppRoutes.noteEditor,
      routeArguments: 'demo-note-1',
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trip detail', (tester) async {
    await render(
      tester,
      name: '68-trip-detail-phone',
      tab: 'trips',
      route: AppRoutes.tripDetail,
      routeArguments: 'demo-trip-1',
      logicalSize: const Size(390, 1800),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('diary entry', (tester) async {
    await render(
      tester,
      name: '69-diary-entry-phone',
      tab: 'diary',
      route: AppRoutes.diaryEntry,
      routeArguments: 'demo-diary-1',
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('help', (tester) async {
    await render(
      tester,
      name: '70-help-phone',
      tab: 'dashboard',
      route: AppRoutes.help,
      logicalSize: const Size(390, 2400),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('about', (tester) async {
    await render(
      tester,
      name: '71-about-phone',
      tab: 'dashboard',
      route: AppRoutes.about,
      logicalSize: const Size(390, 1800),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('license', (tester) async {
    await render(
      tester,
      name: '72-license-phone',
      tab: 'dashboard',
      route: AppRoutes.license,
      logicalSize: const Size(390, 2000),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('preferences', (tester) async {
    await render(
      tester,
      name: '73-preferences-phone',
      tab: 'dashboard',
      route: AppRoutes.preferences,
      logicalSize: const Size(390, 1400),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('data sources', (tester) async {
    await render(
      tester,
      name: '74-data-sources-phone',
      tab: 'dashboard',
      route: AppRoutes.dataSources,
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('widgets preview', (tester) async {
    await render(
      tester,
      name: '75-widgets-phone',
      tab: 'dashboard',
      route: AppRoutes.widgets,
      logicalSize: const Size(390, 1400),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('permissions', (tester) async {
    await render(
      tester,
      name: '76-permissions-phone',
      tab: 'dashboard',
      route: AppRoutes.permissions,
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('notification content', (tester) async {
    await render(
      tester,
      name: '77-notification-content-phone',
      tab: 'dashboard',
      route: AppRoutes.notificationContent,
      logicalSize: const Size(390, 1800),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('accessibility settings', (tester) async {
    await render(
      tester,
      name: '78-accessibility-phone',
      tab: 'dashboard',
      route: AppRoutes.accessibilitySettings,
      logicalSize: const Size(390, 1400),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('regional settings', (tester) async {
    await render(
      tester,
      name: '79-regional-phone',
      tab: 'dashboard',
      route: AppRoutes.regionalSettings,
      logicalSize: const Size(390, 1600),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('project stats', (tester) async {
    await render(
      tester,
      name: '80-project-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsProjects,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('note stats', (tester) async {
    await render(
      tester,
      name: '81-note-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsNotes,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('game stats', (tester) async {
    await render(
      tester,
      name: '82-game-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsGames,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('book stats', (tester) async {
    await render(
      tester,
      name: '83-book-stats-phone',
      tab: 'dashboard',
      route: AppRoutes.statsBooks,
      logicalSize: const Size(390, 1100),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('quick capture menu', (tester) async {
    await render(
      tester,
      name: '84-quick-capture-phone',
      tab: 'dashboard',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.tap(find.byType(FloatingActionButton));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('quick task sheet', (tester) async {
    await render(
      tester,
      name: '85-quick-task-phone',
      tab: 'dashboard',
      logicalSize: const Size(390, 1200),
      afterPump: (tester) async {
        await tester.tap(find.byType(FloatingActionButton));
        await _pumpFrames(tester, 20);
        await tester.tap(find.byKey(const ValueKey('quick-capture-task')));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('tasks list phone', (tester) async {
    await render(
      tester,
      name: '01b-tasks-list-phone',
      tab: 'tasks',
      afterPump: (tester) async {
        final list = find.text('Lista');
        if (list.evaluate().isNotEmpty) {
          await tester.tap(list.first);
          await _pumpFrames(tester, 30);
        }
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('tasks agenda scrolled with messages', (tester) async {
    addTearDown(() => AppPermissions.status.value = null);
    await render(
      tester,
      name: '01c-tasks-agenda-scrolled-phone',
      tab: 'tasks',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        AppPermissions.status.value = const AppPermissionStatus(
          notifications: false,
          exactAlarms: true,
          location: true,
        );
        await _pumpFrames(tester, 20);
        await tester.drag(
          find.byKey(const ValueKey('tasks-agenda')),
          const Offset(0, -300),
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('notes scrolled with messages', (tester) async {
    await render(
      tester,
      name: '02c-notes-scrolled-phone',
      tab: 'notes',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -300),
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trips scrolled', (tester) async {
    await render(
      tester,
      name: '14d-trips-scrolled-phone',
      tab: 'trips',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.dragFrom(const Offset(195, 600), const Offset(0, -300));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('data sources scrolled', (tester) async {
    await render(
      tester,
      name: '74b-data-sources-scrolled-phone',
      tab: 'dashboard',
      route: AppRoutes.dataSources,
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('notes selection header', (tester) async {
    await render(
      tester,
      name: '02b-notes-selection-phone',
      tab: 'notes',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        final note = find.text('Resumen de la reunion');
        if (note.evaluate().isNotEmpty) {
          await tester.longPress(note.first);
          await _pumpFrames(tester, 30);
        }
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trips accumulated messages', (tester) async {
    addTearDown(() => AppPermissions.status.value = null);
    await render(
      tester,
      name: '14c-trips-accumulated-phone',
      tab: 'trips',
      logicalSize: const Size(390, 1400),
      afterPump: (tester) async {
        AppPermissions.status.value = const AppPermissionStatus(
          notifications: true,
          exactAlarms: true,
          location: false,
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trips selection header', (tester) async {
    await render(
      tester,
      name: '14b-trips-selection-phone',
      tab: 'trips',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        final trip = find.text('Escapada a la costa');
        if (trip.evaluate().isNotEmpty) {
          await tester.longPress(trip.first);
          await _pumpFrames(tester, 30);
        }
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('task selection header', (tester) async {
    await render(
      tester,
      name: '86-task-selection-phone',
      tab: 'tasks',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        final task = find.text('Revisar el diseno del panel');
        if (task.evaluate().isNotEmpty) {
          await tester.longPress(task.first);
          await _pumpFrames(tester, 30);
        }
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('book form', (tester) async {
    await render(
      tester,
      name: '87-book-form-phone',
      tab: 'books',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('media form', (tester) async {
    await render(
      tester,
      name: '88-media-form-phone',
      tab: 'media',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('game form', (tester) async {
    await render(
      tester,
      name: '89-game-form-phone',
      tab: 'games',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('trip form', (tester) async {
    await render(
      tester,
      name: '90-trip-form-phone',
      tab: 'trips',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('project form', (tester) async {
    await render(
      tester,
      name: '91-project-form-phone',
      tab: 'projects',
      logicalSize: const Size(390, 1600),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('goal form', (tester) async {
    await render(
      tester,
      name: '92-goal-form-phone',
      tab: 'goals',
      logicalSize: const Size(390, 1600),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('gym form', (tester) async {
    await render(
      tester,
      name: '93-gym-form-phone',
      tab: 'gym',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('medication form', (tester) async {
    await render(
      tester,
      name: '94-medication-form-phone',
      tab: 'medications',
      logicalSize: const Size(390, 1500),
      afterPump: (tester) async {
        final add = find.byIcon(Icons.add_rounded);
        if (add.evaluate().isNotEmpty) await tester.tap(add.first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 90)));

  // Help gallery slides. Copy these renders to `assets/help/` keeping the
  // same names: the guided tour shows them inside a 390x844 phone frame and
  // scrolls the taller Settings slide.
  for (final entry in const <String, String>{
    'dashboard': 'dashboard',
    'calendar': 'calendar',
    'tasks': 'tasks',
    'projects': 'projects',
    'goals': 'goals',
    'notes': 'notes',
    'diary': 'diary',
    'finance': 'finance',
    'trips': 'trips',
    'parking': 'parking',
    'media': 'media',
    'games': 'games',
    'books': 'books',
    'medications': 'medications',
    'gym': 'gym',
  }.entries) {
    testWidgets('help ${entry.key}', (tester) async {
      await render(
        tester,
        name: 'help-${entry.key}',
        tab: entry.value,
        // The list view shows task cards better than the default agenda.
        afterPump: entry.key != 'tasks'
            ? null
            : (tester) async {
                final list = find.text('Lista');
                if (list.evaluate().isNotEmpty) {
                  await tester.tap(list.first);
                  await _pumpFrames(tester, 30);
                }
              },
      );
    }, timeout: const Timeout(Duration(seconds: 90)));
  }

  testWidgets('help settings', (tester) async {
    await render(
      tester,
      name: 'help-settings',
      tab: 'dashboard',
      route: AppRoutes.settings,
      logicalSize: const Size(390, 1950),
    );
  }, timeout: const Timeout(Duration(seconds: 90)));
}

Future<void> _loadAssetFont(String family, List<String> assetPaths) async {
  final loader = FontLoader(family);
  for (final path in assetPaths) {
    loader.addFont(rootBundle.load(path));
  }
  await loader.load();
}

Future<void> _loadFileFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) {
    // ignore: avoid_print
    print('font not found, icons may render as boxes: $path');
    return;
  }
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

/// Pumps frames while allowing real file IO to complete until the home shell
/// is actually on screen.
///
/// Checking for `HomeScreen` alone is not enough: it is mounted behind the
/// loading route while the encrypted store is still being prepared.
Future<void> _waitForHome(
  WidgetTester tester, {
  int maxIterations = 600,
}) async {
  for (var i = 0; i < maxIterations; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    _collectRenderErrors(tester);
    final home = find.byType(HomeScreen).evaluate().isNotEmpty;
    final navReady =
        find.byType(BottomNavigationBar).evaluate().isNotEmpty ||
        find.byType(NavigationSidebar).evaluate().isNotEmpty;
    if (home && navReady) {
      await tester.pump(const Duration(milliseconds: 400));
      return;
    }
  }
  // ignore: avoid_print
  print('warning: home shell never appeared');
}

/// Lets the background module loads finish so the screenshots show data
/// instead of the dashboard's loading placeholders.
Future<void> _waitForModules(WidgetTester tester) async {
  for (var i = 0; i < 200; i++) {
    if (find.byType(HomeScreen).evaluate().isEmpty) return;
    final context = tester.element(find.byType(HomeScreen));
    final loaded =
        context.read<BooksProvider>().isLoaded &&
        context.read<DiaryProvider>().isLoaded &&
        context.read<EventsProvider>().isLoaded &&
        context.read<FinanceProvider>().isLoaded &&
        context.read<GameProvider>().isLoaded &&
        context.read<GymProvider>().isLoaded &&
        context.read<MediaProvider>().isLoaded &&
        context.read<MedicationsProvider>().isLoaded &&
        context.read<ParkingProvider>().isLoaded &&
        context.read<TripsProvider>().isLoaded;
    if (loaded) {
      // FinanceProvider flips isLoaded before its post-load work notifies, so
      // let the providers finish notifying and the module cards repaint.
      for (var extra = 0; extra < 4; extra++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 60));
        _collectRenderErrors(tester);
      }
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 80));
    _collectRenderErrors(tester);
  }
}

/// Pumps a number of frames without waiting on real IO.
Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    _collectRenderErrors(tester);
  }
}

/// Drains the pending framework errors into [_renderErrors].
///
/// `MissingPluginException` is the only kind filtered out of the verdict: it
/// says that a platform channel has no implementation in the headless binding,
/// not that the layout is wrong. It still lands in the report file.
void _collectRenderErrors(WidgetTester tester) {
  Object? error;
  while ((error = tester.takeException()) != null) {
    _renderErrors.add(error.toString());
  }
}

/// Writes every collected error, including the environment-only ones.
void _writeRenderErrorReport(String screen) {
  final file = File('$kOutDir/render_errors.txt');
  final buffer = StringBuffer()
    ..writeln('# $screen')
    ..writeln(_renderErrors.isEmpty ? 'no framework errors' : '');
  for (final error in _renderErrors) {
    buffer.writeln('- ${error.replaceAll('\n', ' ')}');
  }
  buffer.writeln();
  file.writeAsStringSync(buffer.toString(), mode: FileMode.append);
}

bool get _hasLayoutErrors =>
    _renderErrors.any((error) => !error.contains('MissingPluginException'));

Future<void> _seedStorage(FileStorageService storage) async {
  final now = DateTime.now();
  DateTime at(int dayOffset, int hour, [int minute = 0]) =>
      DateTime(now.year, now.month, now.day + dayOffset, hour, minute);

  final project = Project(
    id: 'demo-project',
    title: 'Lanzamiento SGI',
    description: 'Preparar la version publica del segundo cerebro.',
    objective: 'Cerrar la deuda de interfaz antes de la 2.2.',
    emoji: '🚀',
    colorValue: 0xFF9D4EDD,
    createdAt: now,
    updatedAt: now,
    tags: const ['producto'],
  );
  await storage.saveProjects([project]);

  await storage.saveTasks([
    Task(
      id: 'demo-task-1',
      title: 'Revisar el diseno del panel',
      description: 'Ajustar jerarquia, espaciados y contraste.',
      priority: TaskPriority.high,
      dueDate: at(0, 18),
      tags: const ['diseno'],
      projectId: project.id,
      createdAt: now,
      updatedAt: now,
    ),
    Task(
      id: 'demo-task-2',
      title: 'Enviar informe mensual',
      priority: TaskPriority.urgent,
      dueDate: at(-1, 12),
      tags: const ['trabajo'],
      createdAt: now,
      updatedAt: now,
    ),
    Task(
      id: 'demo-task-3',
      title: 'Llamar al gestor',
      priority: TaskPriority.medium,
      dueDate: at(0, 11),
      tags: const ['finanzas'],
      createdAt: now,
      updatedAt: now,
    ),
    Task(
      id: 'demo-task-4',
      title: 'Comprar bombillas',
      priority: TaskPriority.low,
      dueDate: at(2, 10),
      tags: const ['casa'],
      createdAt: now,
      updatedAt: now,
    ),
    Task(
      id: 'demo-task-5',
      title: 'Preparar la revision semanal',
      priority: TaskPriority.medium,
      dueDate: at(3, 9),
      status: TaskStatus.inProgress,
      projectId: project.id,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveNotes([
    Note(
      id: 'demo-note-1',
      title: 'Ideas para la app',
      content:
          'Grafo de contexto, captura rapida con lenguaje natural y '
          'revision semanal guiada.',
      notebook: 'Ideas',
      tags: const ['producto'],
      isPinned: true,
      emoji: '💡',
      createdAt: now,
      updatedAt: now,
    ),
    Note(
      id: 'demo-note-2',
      title: 'Resumen de la reunion',
      content: 'Pendiente de procesar en la bandeja de entrada.',
      notebook: 'Inbox',
      emoji: '📥',
      createdAt: now.subtract(const Duration(hours: 2)),
      updatedAt: now.subtract(const Duration(hours: 2)),
    ),
    Note(
      id: 'demo-note-3',
      title: 'Receta de pan de masa madre',
      content: '500 g de harina, 350 g de agua, 100 g de masa madre.',
      notebook: 'Personal',
      emoji: '🍞',
      createdAt: now.subtract(const Duration(days: 1)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
  ]);

  await storage.saveGoals([
    Goal(
      id: 'demo-goal-1',
      title: 'Publicar la version 2.2',
      description: 'Cerrar la deuda de interfaz y de notificaciones.',
      metricLabel: 'porcentaje',
      targetValue: 100,
      currentValue: 35,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  // Seeded with stable category ids so the demo store needs no migration.
  await storage.saveFinanceCategories(FinanceCategoryModel.defaults());
  await storage.saveFinanceTransactions([
    FinanceTransaction(
      id: 'demo-fin-income',
      amount: 2500,
      type: TransactionType.income,
      category: 'Salario',
      categoryId: 'cat_income_salary',
      description: 'Nómina de octubre',
      date: at(-5, 9),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-freelance',
      amount: 650,
      type: TransactionType.income,
      category: 'Freelance',
      categoryId: 'cat_income_freelance',
      description: 'Diseño de identidad',
      date: at(-12, 12),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-housing',
      amount: 780,
      type: TransactionType.expense,
      category: 'Vivienda',
      categoryId: 'cat_expense_housing',
      description: 'Alquiler de noviembre',
      date: at(-8, 10),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-food',
      amount: 210.40,
      type: TransactionType.expense,
      category: 'Comida',
      categoryId: 'cat_expense_food',
      description: 'Supermercado y comidas',
      date: at(-3, 19),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-transport',
      amount: 85.20,
      type: TransactionType.expense,
      category: 'Transporte',
      categoryId: 'cat_expense_transport',
      description: 'Abono de transporte',
      date: at(-6, 8),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-services',
      amount: 132.60,
      type: TransactionType.expense,
      category: 'Servicios',
      categoryId: 'cat_expense_utilities',
      description: 'Luz, agua e internet',
      date: at(-4, 11),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-fun',
      amount: 48.90,
      type: TransactionType.expense,
      category: 'Entretenimiento',
      categoryId: 'cat_expense_entertainment',
      description: 'Cine y libros',
      date: at(-2, 20),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-aug-income',
      amount: 2350,
      type: TransactionType.income,
      category: 'Salario',
      categoryId: 'cat_income_salary',
      description: 'Nómina de agosto',
      date: at(-95, 9),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-aug-expense',
      amount: 1210,
      type: TransactionType.expense,
      category: 'Vivienda',
      categoryId: 'cat_expense_housing',
      description: 'Gastos de agosto',
      date: at(-92, 10),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-sep-income',
      amount: 2480,
      type: TransactionType.income,
      category: 'Salario',
      categoryId: 'cat_income_salary',
      description: 'Nómina de septiembre',
      date: at(-65, 9),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-sep-expense',
      amount: 1380,
      type: TransactionType.expense,
      category: 'Comida',
      categoryId: 'cat_expense_food',
      description: 'Gastos de septiembre',
      date: at(-62, 10),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-oct-income',
      amount: 2510,
      type: TransactionType.income,
      category: 'Salario',
      categoryId: 'cat_income_salary',
      description: 'Nómina de octubre',
      date: at(-35, 9),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'demo-fin-oct-expense',
      amount: 1100,
      type: TransactionType.expense,
      category: 'Servicios',
      categoryId: 'cat_expense_utilities',
      description: 'Gastos de octubre',
      date: at(-32, 10),
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveDiaryEntries([
    DiaryEntry(
      id: 'demo-diary-1',
      title: 'Cierre del viernes',
      content:
          'He terminado la semana con la sensación de haber avanzado en lo '
          'importante. Quedan dos revisiones abiertas para el lunes, pero el '
          'trabajo de diseño ya está cerrado y documentado.',
      date: at(0, 21),
      mood: 'happy',
      rating: 4,
      isPinned: true,
      tags: const ['personal'],
      createdAt: now,
      updatedAt: now,
    ),
    DiaryEntry(
      id: 'demo-diary-2',
      title: 'Ideas para el fin de semana',
      content:
          'Quiero reservar una mañana para leer sin pantallas, preparar una '
          'comida larga y ordenar las fotos del último viaje.',
      date: at(-1, 22),
      mood: 'grateful',
      rating: 5,
      createdAt: now.subtract(const Duration(days: 1)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
    DiaryEntry(
      id: 'demo-diary-3',
      title: 'Una tarde tranquila',
      content:
          'Paseo largo, café y una conversación sin prisa. Nada pendiente.',
      date: at(-2, 18),
      mood: 'neutral',
      rating: 3,
      createdAt: now.subtract(const Duration(days: 2)),
      updatedAt: now.subtract(const Duration(days: 2)),
    ),
  ]);

  await storage.saveTrips([
    Trip(
      id: 'demo-trip-1',
      title: 'Escapada a la costa',
      description: 'Cuatro días de mar, paseos y lectura.',
      destination: 'San Sebastián',
      startDate: at(12, 9),
      endDate: at(16, 20),
      status: TripStatus.pending,
      tags: const ['vacaciones'],
      createdAt: now,
      updatedAt: now,
    ),
    Trip(
      id: 'demo-trip-2',
      title: 'Fin de semana en la montaña',
      description: 'Ruta corta y refugio.',
      destination: 'Pirineos',
      startDate: at(32, 9),
      endDate: at(34, 18),
      status: TripStatus.pending,
      createdAt: now,
      updatedAt: now,
    ),
    Trip(
      id: 'demo-trip-3',
      title: 'Londres',
      description: 'Museos, mercados y mucho té.',
      destination: 'Londres',
      startDate: at(-60, 9),
      endDate: at(-55, 20),
      status: TripStatus.completed,
      rating: 5,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveMediaItems([
    MediaItem(
      id: 'demo-media-1',
      title: 'Severance',
      mediaType: MediaType.tv,
      externalId: 1,
      status: MediaStatus.watching,
      overview: 'Una oficina donde la memoria se separa en dos vidas.',
      genres: const ['Drama', 'Misterio'],
      externalRating: 8.7,
      seasonCount: 2,
      episodeCount: 19,
      createdAt: now,
      updatedAt: now,
    ),
    MediaItem(
      id: 'demo-media-2',
      title: 'Dune: Parte dos',
      mediaType: MediaType.movie,
      externalId: 2,
      status: MediaStatus.planToWatch,
      overview: 'La continuación de la saga de Arrakis.',
      genres: const ['Ciencia ficción'],
      externalRating: 8.5,
      createdAt: now,
      updatedAt: now,
    ),
    MediaItem(
      id: 'demo-media-3',
      title: 'The Bear',
      mediaType: MediaType.tv,
      externalId: 3,
      status: MediaStatus.completed,
      genres: const ['Comedia', 'Drama'],
      externalRating: 8.6,
      personalRating: 5,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveGameItems([
    GameItem(
      id: 'demo-game-1',
      title: 'Hades II',
      platforms: const ['PC', 'Switch'],
      externalId: 1,
      status: GameStatus.playing,
      genres: const ['Roguelike', 'Acción'],
      externalRating: 9.0,
      personalRating: 5,
      createdAt: now,
      updatedAt: now,
    ),
    GameItem(
      id: 'demo-game-2',
      title: 'Elden Ring',
      platforms: const ['PS5', 'PC'],
      externalId: 2,
      overview: 'Tierras Intermedias, jefes y exploración libre.',
      status: GameStatus.completed,
      genres: const ['RPG', 'Mundo abierto'],
      externalRating: 9.5,
      personalRating: 5,
      createdAt: now,
      updatedAt: now,
    ),
    GameItem(
      id: 'demo-game-3',
      title: 'Hollow Knight: Silksong',
      platforms: const ['PC', 'Switch'],
      externalId: 3,
      status: GameStatus.planToPlay,
      genres: const ['Metroidvania'],
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveBooks([
    Book(
      id: 'demo-book-1',
      title: 'El nombre del viento',
      author: 'Patrick Rothfuss',
      description: 'La historia de Kvothe, contada por él mismo.',
      pageCount: 880,
      currentPage: 420,
      status: BookStatus.reading,
      categories: const ['Fantasía'],
      startedAt: at(-14, 8),
      createdAt: now,
      updatedAt: now,
    ),
    Book(
      id: 'demo-book-2',
      title: 'Sapiens',
      author: 'Yuval Noah Harari',
      pageCount: 496,
      status: BookStatus.completed,
      categories: const ['Historia'],
      personalRating: 4,
      createdAt: now,
      updatedAt: now,
    ),
    Book(
      id: 'demo-book-3',
      title: 'La ciudad y sus muros inciertos',
      author: 'Haruki Murakami',
      status: BookStatus.wantToRead,
      categories: const ['Novela'],
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveGymEntries([
    GymEntry(
      id: 'demo-gym-1',
      title: 'Fuerza · Tren superior',
      activity: GymActivity.strength,
      date: at(0, 7),
      durationMinutes: 55,
      intensity: 4,
      exercises: const [
        GymExercise(name: 'Press banca', sets: 4, reps: 8, weightKg: 60),
        GymExercise(name: 'Remo con barra', sets: 4, reps: 10, weightKg: 45),
        GymExercise(name: 'Press militar', sets: 3, reps: 10, weightKg: 30),
      ],
      createdAt: now,
      updatedAt: now,
    ),
    GymEntry(
      id: 'demo-gym-2',
      title: 'Cardio suave',
      activity: GymActivity.cardio,
      date: at(-2, 8),
      durationMinutes: 35,
      intensity: 2,
      createdAt: now,
      updatedAt: now,
    ),
    GymEntry(
      id: 'demo-gym-3',
      title: 'Movilidad',
      activity: GymActivity.mobility,
      date: at(-4, 8),
      durationMinutes: 25,
      intensity: 1,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveMedications([
    Medication(
      id: 'demo-med-1',
      name: 'Vitamina D',
      dose: '1 cápsula',
      takenAt: at(0, 8),
      createdAt: now,
      updatedAt: now,
    ),
    Medication(
      id: 'demo-med-2',
      name: 'Magnesio',
      dose: '1 comprimido',
      kind: MedicationKind.supplement,
      takenAt: at(0, 14),
      createdAt: now,
      updatedAt: now,
    ),
    Medication(
      id: 'demo-med-3',
      name: 'Vitamina D',
      dose: '1 cápsula',
      takenAt: at(-1, 8),
      createdAt: now,
      updatedAt: now,
    ),
    Medication(
      id: 'demo-plan-1',
      name: 'Omeprazol',
      dose: '20 mg',
      isPlan: true,
      scheduleTimes: const ['08:00', '20:00'],
      planActive: true,
      takenAt: at(-10, 8),
      createdAt: now,
      updatedAt: now,
    ),
    Medication(
      id: 'demo-plan-2',
      name: 'Enalapril',
      dose: '10 mg',
      isPlan: true,
      scheduleTimes: const ['09:00'],
      planActive: true,
      takenAt: at(-10, 9),
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveParkingRecords([
    ParkingRecord(
      id: 'demo-parking-1',
      latitude: 40.4168,
      longitude: -3.7038,
      address: 'Calle Gran Vía 28, Madrid',
      parkedAt: now.subtract(const Duration(hours: 2)),
      spotLabel: 'B2 · 14',
      vehiclePlate: '1234 ABC',
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    ParkingRecord(
      id: 'demo-parking-2',
      latitude: 40.423,
      longitude: -3.712,
      address: 'Plaza de España, Madrid',
      parkedAt: at(-2, 10),
      leftAt: at(-2, 14),
      isActive: false,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveEvents([
    Event(
      id: 'demo-event-1',
      title: 'Revisión semanal',
      description: 'Cerrar la semana y planificar la siguiente.',
      startDate: at(0, 18),
      endDate: at(0, 19),
      eventType: EventType.personal,
      createdAt: now,
      updatedAt: now,
    ),
    Event(
      id: 'demo-event-2',
      title: 'Cumpleaños de Ana',
      startDate: at(2, 20),
      allDay: true,
      eventType: EventType.birthday,
      createdAt: now,
      updatedAt: now,
    ),
    Event(
      id: 'demo-event-3',
      title: 'Cena con el equipo',
      startDate: at(5, 21),
      eventType: EventType.social,
      location: 'La Cocina de Marta',
      createdAt: now,
      updatedAt: now,
    ),
  ]);
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(kShotKey),
    );
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      // ignore: avoid_print
      print('capture failed: $name');
      return;
    }
    final file = File('$kOutDir${Platform.pathSeparator}$name.png');
    file.writeAsBytesSync(data.buffer.asUint8List());
    // ignore: avoid_print
    print('captured: ${file.path}');
  });
}
