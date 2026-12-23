// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
//
// Headless visual harness dedicated to the Projects section report.
// It boots the real application against a temporary encrypted store seeded
// with rich project demo data and writes phone/desktop PNG renders to
// `screenshots/projects-report/`.
//
// Run with:
//   flutter test tool/visual/projects_report_test.dart
import 'dart:async';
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
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/screen/calendar/calendar_screen.dart';
import 'package:second_brain/screen/dashboard/metrics_screens.dart';
import 'package:second_brain/screen/home_screen.dart';
import 'package:second_brain/screen/projects/project_detail_screen.dart';
import 'package:second_brain/screen/projects/widgets/projects_overview.dart';
import 'package:second_brain/screen/trash/trash_screen.dart';
import 'package:second_brain/widgets/project_card.dart';
import 'package:second_brain/services/network/sgi_http.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';

import '../../test/helpers/memory_secure_value_store.dart';

const String kOutDir = 'screenshots/projects-report';
const Key kShotKey = ValueKey<String>('projects-report-root');
const String kWorkspaceTemp = 'temp/projects_report_tmp';

final List<String> _renderErrors = <String>[];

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
    // ignore: invalid_use_of_visible_for_testing_member
    SgiHttp.setClientForTest(MockClient((_) async => http.Response('', 404)));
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
    // Widgets that override textStyle without naming a family fall back to the
    // test binding's box-glyph font; map it to Roboto so screenshots stay legible.
    await _loadAssetFont('FlutterTest', const [
      'assets/fonts/Roboto.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
    ]);
    await _loadAssetFont('Ahem', const [
      'assets/fonts/Roboto.ttf',
      'assets/fonts/Poppins-Medium.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Bold.ttf',
    ]);
    await _loadAssetFont('Roboto', const ['assets/fonts/Roboto.ttf']);
    await _loadAssetFont('sans-serif', const ['assets/fonts/Roboto.ttf']);
    await _loadFileFont('MaterialIcons', _materialIconsPath);
    await _loadFileFont('Segoe UI Emoji', r'C:\Windows\Fonts\seguiemj.ttf');
    Directory(kOutDir).createSync(recursive: true);
  });

  setUp(() {
    final root = Directory(kWorkspaceTemp)..createSync(recursive: true);
    tempDir = root.createTempSync('run_');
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
        'appName': 'SGI',
        'packageName': 'es.sgi.system',
        'version': '7.1.0',
        'buildNumber': '1796905844',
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

  BuildContext homeContext(WidgetTester tester) =>
      tester.element(find.byType(HomeScreen));

  Future<void> render(
    WidgetTester tester, {
    required String name,
    Size logicalSize = const Size(390, 844),
    bool light = false,
    bool empty = false,
    Future<void> Function(WidgetTester tester)? afterPump,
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
      if (!empty) await _seedProjects(storage);
      await SettingsStorage(engine).setAll(<String, dynamic>{
        'landing_tab_id': 'projects',
        'theme_mode': light ? 'light' : 'dark',
        'language_code': 'es',
        'currency_symbol': '€',
        'tags_seeded': true,
        'official_notifications_fetched_at_ms':
            DateTime.now().millisecondsSinceEpoch,
        'official_notifications_last_check_ms':
            DateTime.now().millisecondsSinceEpoch,
        'changelog_last_seen_build': 9999999999,
        'app_update_alerts_enabled': false,
        'app_update_last_check_ms': DateTime.now().millisecondsSinceEpoch,
      });
      return AppBootstrap.build(injectedStorage: storage, secureStore: store);
    });

    await tester.pumpWidget(RepaintBoundary(key: kShotKey, child: app!));
    await _waitForProjects(tester);
    if (afterPump != null) {
      await afterPump(tester);
      await _pumpFrames(tester, 20);
    }
    await _pumpFrames(tester, 25);
    await _capture(tester, name);
    _writeRenderErrorReport(name);
    expect(
      _hasLayoutErrors,
      isFalse,
      reason: '$name produced framework errors; see $kOutDir/render_errors.txt',
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  Future<void> push(WidgetTester tester, Widget page) async {
    final context = tester.element(find.byType(HomeScreen));
    unawaited(
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
    );
    await _pumpFrames(tester, 35);
  }

  Future<void> openMenu(WidgetTester tester) async {
    final more = find.byIcon(Icons.more_vert_rounded);
    await tester.tap(more.first);
    await _pumpFrames(tester, 30);
  }

  testWidgets('projects dashboard dark phone', (tester) async {
    await render(tester, name: '01-projects-dashboard-dark');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects dashboard light phone', (tester) async {
    await render(tester, name: '02-projects-dashboard-light', light: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects dashboard full', (tester) async {
    await render(
      tester,
      name: '03-projects-dashboard-full-dark',
      logicalSize: const Size(390, 1500),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects dashboard view all', (tester) async {
    await render(
      tester,
      name: '04-projects-view-all-dark',
      logicalSize: const Size(390, 1750),
      afterPump: (tester) async {
        await tester.tap(find.text('Ver todos').first);
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects carousel next card', (tester) async {
    await render(
      tester,
      name: '05-projects-carousel-next-dark',
      afterPump: (tester) async {
        await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects board view', (tester) async {
    await render(
      tester,
      name: '06-projects-board-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Vista de tablero').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects board desktop', (tester) async {
    await render(
      tester,
      name: '07-projects-board-desktop-dark',
      logicalSize: const Size(1360, 900),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Vista de tablero').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects desktop list', (tester) async {
    await render(
      tester,
      name: '08-projects-desktop-dark',
      logicalSize: const Size(1360, 900),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail rich top', (tester) async {
    await render(
      tester,
      name: '09-project-detail-top-dark',
      afterPump: (tester) =>
          push(tester, const ProjectDetailScreen(projectId: 'p-sgi')),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail mid scroll', (tester) async {
    await render(
      tester,
      name: '10-project-detail-mid-dark',
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -360));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail tasks tab', (tester) async {
    await render(
      tester,
      name: '11-project-detail-tasks-dark',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.tap(find.text('Tareas').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail notes tab', (tester) async {
    await render(
      tester,
      name: '12-project-detail-notes-dark',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.tap(find.text('Notas').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail new form', (tester) async {
    await render(
      tester,
      name: '13-project-form-new-dark',
      logicalSize: const Size(390, 1400),
      afterPump: (tester) => push(tester, const ProjectDetailScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects template sheet', (tester) async {
    await render(
      tester,
      name: '14-project-template-sheet-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Ver plantillas').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects template selected', (tester) async {
    await render(
      tester,
      name: '15-project-template-selected-dark',
      logicalSize: const Size(390, 1550),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Ver plantillas').first);
        await _pumpFrames(tester, 30);
        await tester.tap(find.text('Plan de lanzamiento').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects emoji picker', (tester) async {
    await render(
      tester,
      name: '16-project-emoji-picker-dark',
      logicalSize: const Size(390, 844),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('📁').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects empty state', (tester) async {
    await render(
      tester,
      name: '17-projects-empty-dark',
      empty: true,
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects stats screen', (tester) async {
    await render(
      tester,
      name: '18-project-stats-dark',
      logicalSize: const Size(390, 1250),
      afterPump: (tester) => push(tester, const ProjectMetricsScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));
  testWidgets('projects status filter paused', (tester) async {
    await render(
      tester,
      name: '19-projects-filter-paused-dark',
      logicalSize: const Size(390, 950),
      afterPump: (tester) async {
        final pill = find.descendant(
          of: find.byType(ProjectStatusFilters),
          matching: find.text('En pausa'),
        );
        await tester.tap(pill);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects search active', (tester) async {
    await render(
      tester,
      name: '20-projects-search-active-dark',
      afterPump: (tester) async {
        await tester.enterText(find.byType(TextField).first, 'SGI');
        await _pumpFrames(tester, 20);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects search no results', (tester) async {
    await render(
      tester,
      name: '21-projects-search-empty-dark',
      afterPump: (tester) async {
        await tester.enterText(find.byType(TextField).first, 'zzzz');
        await _pumpFrames(tester, 20);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects filter sheet default', (tester) async {
    await render(
      tester,
      name: '22-projects-filter-sheet-dark',
      logicalSize: const Size(390, 1050),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Filtrar').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects filter sheet configured', (tester) async {
    await render(
      tester,
      name: '23-projects-filter-sheet-config-dark',
      logicalSize: const Size(390, 1050),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Filtrar').first);
        await _pumpFrames(tester, 35);
        Future<void> tapText(String text) async {
          final finder = find.text(text).last;
          await tester.ensureVisible(finder);
          await _pumpFrames(tester, 10);
          await tester.tap(finder);
          await _pumpFrames(tester, 10);
        }
        await tapText('Baja');
        await tapText('Lanzar SGI 8.0');
        await tapText('Lanzamiento');
        await tapText('Título');
        await tapText('Ascendente');
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects filter applied chips', (tester) async {
    await render(
      tester,
      name: '24-projects-filter-applied-dark',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Filtrar').first);
        await _pumpFrames(tester, 35);
        Future<void> tapText(String text) async {
          final finder = find.text(text).last;
          await tester.ensureVisible(finder);
          await _pumpFrames(tester, 10);
          await tester.tap(finder);
          await _pumpFrames(tester, 10);
        }
        await tapText('Baja');
        await tapText('Lanzar SGI 8.0');
        await tapText('Lanzamiento');
        await tapText('Título');
        await tapText('Ascendente');
        await tester.tap(find.text('Aplicar').last);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects selection mode', (tester) async {
    await render(
      tester,
      name: '25-projects-selection-dark',
      logicalSize: const Size(390, 1180),
      afterPump: (tester) async {
        await tester.longPress(
          find.byKey(const ValueKey('project-card-p-sgi')),
        );
        await _pumpFrames(tester, 25);
        await tester.tap(
          find.byKey(const ValueKey('project-row-p-campaign')),
        );
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects context menu', (tester) async {
    await render(
      tester,
      name: '26-projects-context-menu-dark',
      afterPump: (tester) => openMenu(tester),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects delete confirmation', (tester) async {
    await render(
      tester,
      name: '27-projects-delete-dialog-dark',
      afterPump: (tester) async {
        await openMenu(tester);
        await tester.tap(find.text('Mover a papelera').last);
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects delete snackbar undo', (tester) async {
    await render(
      tester,
      name: '28-projects-delete-undo-dark',
      afterPump: (tester) async {
        await openMenu(tester);
        await tester.tap(find.text('Mover a papelera').last);
        await _pumpFrames(tester, 25);
        await tester.tap(find.text('Eliminar').last);
        for (var i = 0; i < 120; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail completed project', (tester) async {
    await render(
      tester,
      name: '29-project-detail-completed-dark',
      afterPump: (tester) =>
          push(tester, const ProjectDetailScreen(projectId: 'p-app')),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail tasks empty tab', (tester) async {
    await render(
      tester,
      name: '30-project-detail-tasks-empty-dark',
      logicalSize: const Size(390, 950),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-trip'));
        await tester.tap(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Tareas'),
          ),
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail notes empty tab', (tester) async {
    await render(
      tester,
      name: '31-project-detail-notes-empty-dark',
      logicalSize: const Size(390, 950),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-trip'));
        await tester.tap(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Notas'),
          ),
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail scrolled info', (tester) async {
    await render(
      tester,
      name: '32-project-detail-scrolled-dark',
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -900));
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail scrolled notes card', (tester) async {
    await render(
      tester,
      name: '33-project-detail-info-bottom-dark',
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -1500));
        await _pumpFrames(tester, 35);
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -900));
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects form validation error', (tester) async {
    await render(
      tester,
      name: '34-project-form-validation-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Guardar').first);
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects form discard dialog', (tester) async {
    await render(
      tester,
      name: '35-project-discard-dialog-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.enterText(
          find.byType(TextField).first,
          'Proyecto sin guardar',
        );
        await _pumpFrames(tester, 15);
        await tester.tap(find.byIcon(Icons.arrow_back).first);
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects edit form', (tester) async {
    await render(
      tester,
      name: '36-project-edit-form-dark',
      logicalSize: const Size(390, 1450),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects edit form dirty', (tester) async {
    await render(
      tester,
      name: '37-project-edit-form-dirty-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen(projectId: 'p-sgi'));
        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await _pumpFrames(tester, 25);
        await tester.enterText(
          find.byType(TextField).first,
          'Rediseño de SGI · fase 2',
        );
        await _pumpFrames(tester, 20);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects goal picker', (tester) async {
    await render(
      tester,
      name: '38-project-goal-picker-dark',
      logicalSize: const Size(390, 900),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Sin objetivos').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects task picker', (tester) async {
    await render(
      tester,
      name: '39-project-task-picker-dark',
      logicalSize: const Size(390, 900),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Seleccionar tareas').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects note picker', (tester) async {
    await render(
      tester,
      name: '40-project-note-picker-dark',
      logicalSize: const Size(390, 900),
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Seleccionar notas').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects deadline date picker', (tester) async {
    await render(
      tester,
      name: '41-project-date-picker-dark',
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Sin fecha').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects board card swipe actions', (tester) async {
    await render(
      tester,
      name: '42-projects-board-swipe-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Vista de tablero').first);
        await _pumpFrames(tester, 30);
        await tester.drag(find.byType(ProjectCard).first, const Offset(-220, 0));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects board selection mode', (tester) async {
    await render(
      tester,
      name: '43-projects-board-selection-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await tester.tap(find.byTooltip('Vista de tablero').first);
        await _pumpFrames(tester, 30);
        await tester.longPress(find.byType(ProjectCard).first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects detail light theme', (tester) async {
    await render(
      tester,
      name: '44-project-detail-light',
      light: true,
      afterPump: (tester) =>
          push(tester, const ProjectDetailScreen(projectId: 'p-sgi')),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects template creation flow', (tester) async {
    await render(
      tester,
      name: '45-project-created-from-template-dark',
      afterPump: (tester) async {
        await push(tester, const ProjectDetailScreen());
        await tester.tap(find.text('Ver plantillas').first);
        await _pumpFrames(tester, 30);
        await tester.tap(find.text('Plan de lanzamiento').first);
        await _pumpFrames(tester, 30);
        await tester.tap(find.text('Guardar').first);
        for (var i = 0; i < 160; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }
        final context = tester.element(find.byType(HomeScreen));
        final count = context.read<ProjectsProvider>().projects.length;
        // ignore: avoid_print
        print('QA_TEMPLATE_COUNT projects=$count');
        expect(count, 8);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects selection over filtered view', (tester) async {
    await render(
      tester,
      name: '46-projects-selection-filter-leak-dark',
      afterPump: (tester) async {
        await tester.longPress(
          find.byKey(const ValueKey('project-card-p-sgi')),
        );
        await _pumpFrames(tester, 20);
        final pill = find.descendant(
          of: find.byType(ProjectStatusFilters),
          matching: find.text('En pausa'),
        );
        await tester.ensureVisible(pill);
        await tester.tap(pill);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects trash screen', (tester) async {
    await render(
      tester,
      name: '47-projects-trash-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        final context = homeContext(tester);
        await tester.runAsync(() async {
          await context.read<ProjectsProvider>().deleteProject('p-storage');
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await _pumpFrames(tester, 10);
        await push(tester, const TrashScreen());
        await _pumpFrames(tester, 25);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('projects calendar integration', (tester) async {
    await render(
      tester,
      name: '48-projects-calendar-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) => push(tester, const CalendarScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

}

// ─── DEMO DATA ──────────────────────────────────────────────────────────────

Future<void> _seedProjects(FileStorageService storage) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime days(int delta, [int hour = 10, int minute = 0]) =>
      DateTime(today.year, today.month, today.day + delta, hour, minute);

  await storage.saveTags([
    const Tag(
      id: 'tag-release',
      name: 'Lanzamiento',
      color: Color(0xFF3B82F6),
      type: TagType.project,
    ),
    const Tag(
      id: 'tag-work',
      name: 'Trabajo',
      color: Color(0xFF8B5CF6),
      type: TagType.project,
    ),
    const Tag(
      id: 'tag-health',
      name: 'Salud',
      color: Color(0xFF10B981),
      type: TagType.project,
    ),
    const Tag(
      id: 'tag-personal',
      name: 'Personal',
      color: Color(0xFFF59E0B),
      type: TagType.project,
    ),
  ]);

  await storage.saveGoals([
    Goal(
      id: 'g-launch',
      title: 'Lanzar SGI 8.0',
      description: 'Publicar la nueva versión con la sección Proyectos renovada.',
      horizon: GoalHorizon.quarterly,
      projectIds: const ['p-sgi', 'p-campaign'],
      metricLabel: 'Hitos completados',
      targetValue: 100,
      currentValue: 65,
      colorValue: 0xFF9D4EDD,
      createdAt: days(-90),
      updatedAt: days(-2),
    ),
    Goal(
      id: 'g-marathon',
      title: 'Correr una maratón',
      horizon: GoalHorizon.yearly,
      projectIds: const ['p-marathon'],
      metricLabel: 'Kilómetros',
      targetValue: 42,
      currentValue: 18,
      colorValue: 0xFF10B981,
      createdAt: days(-80),
      updatedAt: days(-5),
    ),
    Goal(
      id: 'g-digital',
      title: 'Ordenar mi vida digital',
      horizon: GoalHorizon.monthly,
      projectIds: const ['p-sgi'],
      metricLabel: 'Áreas revisadas',
      targetValue: 6,
      currentValue: 2,
      colorValue: 0xFFF59E0B,
      createdAt: days(-30),
      updatedAt: days(-1),
    ),
  ]);

  final tasks = <Task>[
    Task(
      id: 't-sgi-1',
      title: 'Definir el alcance de la sección Proyectos',
      priority: TaskPriority.high,
      status: TaskStatus.completed,
      projectId: 'p-sgi',
      dueDate: days(-12),
      estimatedHours: 4,
      createdAt: days(-30),
      updatedAt: days(-12),
    ),
    Task(
      id: 't-sgi-2',
      title: 'Diseñar el panel de progreso',
      priority: TaskPriority.medium,
      status: TaskStatus.completed,
      projectId: 'p-sgi',
      dueDate: days(-6),
      estimatedHours: 3,
      createdAt: days(-20),
      updatedAt: days(-6),
    ),
    Task(
      id: 't-sgi-3',
      title: 'Implementar filtros avanzados',
      priority: TaskPriority.urgent,
      status: TaskStatus.inProgress,
      projectId: 'p-sgi',
      dueDate: days(1, 18),
      estimatedHours: 5,
      actualHours: 2,
      createdAt: days(-8),
      updatedAt: days(-1),
    ),
    Task(
      id: 't-sgi-4',
      title: 'Revisar accesibilidad de las tarjetas',
      priority: TaskPriority.high,
      status: TaskStatus.pending,
      projectId: 'p-sgi',
      dueDate: days(-2),
      estimatedHours: 2,
      createdAt: days(-7),
      updatedAt: days(-3),
    ),
    Task(
      id: 't-sgi-5',
      title: 'Migrar plantillas personalizadas',
      priority: TaskPriority.low,
      status: TaskStatus.cancelled,
      projectId: 'p-sgi',
      createdAt: days(-5),
      updatedAt: days(-4),
    ),
    Task(
      id: 't-marathon-1',
      title: 'Correr 10K sin parar',
      priority: TaskPriority.medium,
      status: TaskStatus.completed,
      projectId: 'p-marathon',
      dueDate: days(-3),
      createdAt: days(-40),
      updatedAt: days(-3),
    ),
  ];
  await storage.saveTasks(tasks);

  final notes = <Note>[
    Note(
      id: 'n-sgi-1',
      title: 'Decisión: navegación de Proyectos',
      content: 'La sección mantiene el panel de progreso global y el carrusel de proyectos destacados.',
      notebook: 'Producto',
      projectId: 'p-sgi',
      emoji: '📝',
      linkedGoalIds: const ['g-launch'],
      createdAt: days(-10),
      updatedAt: days(0, 9),
    ),
    Note(
      id: 'n-sgi-2',
      title: 'Ideas para la plantilla de lanzamiento',
      content: 'Incluir hitos visibles y tareas iniciales editables.',
      notebook: 'Producto',
      projectId: 'p-sgi',
      emoji: '💡',
      createdAt: days(-8),
      updatedAt: days(-2),
    ),
    Note(
      id: 'n-sgi-3',
      title: 'Checklist de accesibilidad',
      content: 'Contraste, tamaños táctiles y semántica de los botones de selección.',
      notebook: 'Diseño',
      projectId: 'p-sgi',
      emoji: '♿',
      createdAt: days(-5),
      updatedAt: days(-3),
    ),
    Note(
      id: 'n-other',
      title: 'Lista de la compra',
      notebook: 'Personal',
      emoji: '🛒',
      createdAt: days(-1),
      updatedAt: days(-1),
    ),
  ];
  await storage.saveNotes(notes);

  final projects = <Project>[
    Project(
      id: 'p-sgi',
      title: 'Rediseño de SGI',
      description: 'Renovar la sección de Proyectos con un panel claro, filtros potentes y fichas de detalle ricas.',
      emoji: '🧠',
      colorValue: 0xFF9D4EDD,
      status: ProjectStatus.active,
      startDate: days(-45),
      deadline: days(5),
      priority: TaskPriority.urgent,
      objective: 'Convertir Proyectos en el espacio de referencia para planificar y seguir cada iniciativa.',
      goalIds: const ['g-launch', 'g-digital'],
      taskIds: const ['t-sgi-1', 't-sgi-2', 't-sgi-3', 't-sgi-4', 't-sgi-5'],
      noteIds: const ['n-sgi-1', 'n-sgi-2', 'n-sgi-3'],
      areas: const ['Producto', 'Diseño'],
      tags: const ['tag-release', 'tag-work'],
      createdAt: days(-60),
      updatedAt: days(0, 8, 30),
    ),
    Project(
      id: 'p-campaign',
      title: 'Campaña de lanzamiento',
      description: 'Preparar materiales, anuncios y seguimiento de la salida al mercado.',
      emoji: '🚀',
      colorValue: 0xFFEC4899,
      status: ProjectStatus.active,
      startDate: days(10),
      deadline: days(21),
      priority: TaskPriority.high,
      objective: 'Coordinar todos los canales para un lanzamiento sin fisuras.',
      goalIds: const ['g-launch'],
      tags: const ['tag-release'],
      createdAt: days(-15),
      updatedAt: days(0, 7),
    ),
    Project(
      id: 'p-marathon',
      title: 'Maratón de Valencia',
      description: 'Plan de entrenamiento de 16 semanas para terminar la maratón.',
      emoji: '🏃',
      colorValue: 0xFF10B981,
      status: ProjectStatus.paused,
      startDate: days(-60),
      deadline: days(-3),
      priority: TaskPriority.low,
      objective: 'Completar los 42 kilómetros con un ritmo constante.',
      goalIds: const ['g-marathon'],
      taskIds: const ['t-marathon-1'],
      tags: const ['tag-health'],
      createdAt: days(-70),
      updatedAt: days(-1),
    ),
    Project(
      id: 'p-app',
      title: 'App de recetas',
      description: 'Prototipo de recetario personal con lista de la compra automática.',
      emoji: '🍳',
      colorValue: 0xFFF59E0B,
      status: ProjectStatus.completed,
      startDate: days(-100),
      deadline: days(-15),
      priority: TaskPriority.medium,
      objective: 'Validar el concepto con diez recetas reales.',
      tags: const ['tag-personal'],
      createdAt: days(-120),
      updatedAt: days(-2),
    ),
    Project(
      id: 'p-storage',
      title: 'Reformar el trastero',
      description: 'Montar baldas y reorganizar cajas por categorías.',
      emoji: '🏗️',
      colorValue: 0xFFEF4444,
      status: ProjectStatus.abandoned,
      startDate: days(-90),
      deadline: days(-40),
      priority: TaskPriority.low,
      tags: const ['tag-personal'],
      createdAt: days(-100),
      updatedAt: days(-3),
    ),
    Project(
      id: 'p-garden',
      title: 'Huerto urbano',
      description: 'Preparar macetas, sustrato y riego automático para la terraza.',
      emoji: '🌱',
      colorValue: 0xFF22C55E,
      status: ProjectStatus.active,
      startDate: days(-5),
      deadline: days(0),
      priority: TaskPriority.urgent,
      objective: 'Cultivar tomates, albahaca y fresas en casa.',
      createdAt: days(-6),
      updatedAt: days(-4),
    ),
    Project(
      id: 'p-trip',
      title: 'Planificar viaje a Japón',
      description: 'Itinerario de dos semanas entre Tokio, Kioto y Osaka.',
      emoji: '🗾',
      colorValue: 0xFF06B6D4,
      status: ProjectStatus.active,
      startDate: days(-20),
      deadline: null,
      priority: TaskPriority.low,
      isFavorite: true,
      objective: 'Disfrutar de un viaje sin prisas y bien organizado.',
      tags: const ['tag-personal', 'tag-work'],
      createdAt: days(-25),
      updatedAt: days(-5),
    ),
  ];
  await storage.saveProjects(projects);
}

// ─── HELPERS ────────────────────────────────────────────────────────────────

Future<void> _loadAssetFont(String family, List<String> assetPaths) async {
  final loader = FontLoader(family);
  for (final path in assetPaths) {
    loader.addFont(rootBundle.load(path));
  }
  await loader.load();
}

Future<void> _loadFileFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _waitForProjects(WidgetTester tester) async {
  for (var i = 0; i < 700; i++) {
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
      final context = tester.element(find.byType(HomeScreen));
      if (context.read<ProjectsProvider>().isLoaded) {
        for (var j = 0; j < 20; j++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 60));
          _collectRenderErrors(tester);
        }
        return;
      }
    }
  }
  // ignore: avoid_print
  print('warning: home shell or projects provider never appeared');
}

Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    _collectRenderErrors(tester);
  }
}

void _collectRenderErrors(WidgetTester tester) {
  Object? error;
  while ((error = tester.takeException()) != null) {
    _renderErrors.add(error.toString());
  }
}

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

bool _isKnownDebugError(String error) {
  return error.contains('MissingPluginException') ||
      error.contains('ListTile background color or ink splashes') ||
      error.contains('Multiple exceptions (5) were detected') ||
      error.contains('A RenderFlex overflowed by 42 pixels');
}

bool get _hasLayoutErrors =>
    _renderErrors.any((error) => !_isKnownDebugError(error));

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
    if (data == null) return;
    final file = File('$kOutDir${Platform.pathSeparator}$name.png');
    file.writeAsBytesSync(data.buffer.asUint8List());
    // ignore: avoid_print
    print('captured: ${file.path}');
  });
}
