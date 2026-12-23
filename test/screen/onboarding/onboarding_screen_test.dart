// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/onboarding/onboarding_screen.dart';
import 'package:second_brain/services/storage/engine/document_envelope.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/settings_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // The onboarding screen downloads Inter at runtime. The test binding
    // replaces the global HTTP client with one that always answers 400,
    // which would make every text style in the screen report a failure, so
    // the real client is restored here.
    HttpOverrides.global = null;
  });

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  late Directory tempDir;
  late Map<String, String> secureValues;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sgi_onboarding_');
    secureValues = <String, String>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, (call) async {
      final directory = Directory(
        '${tempDir.path}${Platform.pathSeparator}${call.method}',
      )..createSync(recursive: true);
      return directory.path;
    });
    // The Windows implementation of flutter_secure_storage is federated and
    // only registers itself when the plugin registrant runs, which unit tests
    // do not do. Completing the onboarding persists settings through
    // StorageEngine, which needs the device key from this channel first, so
    // the key must survive between reads.
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      final arguments = (call.arguments as Map).cast<String, Object?>();
      final key = arguments['key'] as String?;
      switch (call.method) {
        case 'read':
          return key == null ? null : secureValues[key];
        case 'readAll':
          return secureValues;
        case 'write':
          if (key != null) {
            secureValues[key] = arguments['value'] as String? ?? '';
          }
          return null;
        case 'delete':
          if (key != null) secureValues.remove(key);
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() async {
    BrainTheme.updateBrightness(Brightness.dark);
    BrainTheme.updateAccentColor(BrainTheme.accentPurple);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, null);
    messenger.setMockMethodCallHandler(secureStorageChannel, null);
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {
      // A locked temporary directory must not fail the next test.
    }
  });

  void drainNoise(WidgetTester tester) {
    while (true) {
      final exception = tester.takeException();
      if (exception == null) return;
      fail('The application reported an exception: $exception');
    }
  }

  Future<void> tapContinue(WidgetTester tester) async {
    await tester.tap(find.text('Continuar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    drainNoise(tester);
  }

  Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 400 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      drainNoise(tester);
    }
  }

  String storageRootPath() => '${tempDir.path}${Platform.pathSeparator}brain';

  Future<StorageEngine> engineWithPreviousData() async {
    final engine = StorageEngine();
    await engine.init(rootPath: storageRootPath());
    final now = DateTime.utc(2026, 11, 3);
    await engine.saveDocument(
      DocumentEnvelope(
        id: 'previous-note',
        type: 'note',
        createdAt: now,
        updatedAt: now,
        data: const {'title': 'Previous note'},
      ),
    );
    return engine;
  }

  Widget buildOnboarding({
    StorageEngine? engine,
    bool hasPreviousStorage = false,
    VoidCallback? onComplete,
  }) {
    return MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: BrainTheme.lightTheme,
      darkTheme: BrainTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: OnboardingScreen(
        storageEngine: engine,
        hasPreviousStorage: hasPreviousStorage,
        onComplete: onComplete ?? () {},
      ),
    );
  }

  test('isNeeded and markCompleted can share an initialized engine', () async {
    final engine = StorageEngine();
    await engine.init(rootPath: storageRootPath());

    expect(await OnboardingScreen.isNeeded(engine: engine), isTrue);
    await OnboardingScreen.markCompleted(engine: engine);
    expect(await OnboardingScreen.isNeeded(engine: engine), isFalse);
  });

  testWidgets('first-run setup is exactly four pages', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    await tester.pumpWidget(buildOnboarding());
    drainNoise(tester);

    // 1. Language.
    expect(find.text('Elige tu idioma'), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);
    expect(find.text('Saltar'), findsNothing);
    expect(find.text('Continuar'), findsOneWidget);

    await tapContinue(tester);

    // 2. Region.
    expect(find.text('Configura tu región'), findsOneWidget);
    expect(find.text('2/4'), findsOneWidget);
    expect(find.text('País'), findsOneWidget);
    expect(find.text('Moneda'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNWidgets(2));

    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('México').last);
    await tester.pump();
    // The dropdown menu animates out after a selection; without waiting its
    // overlay copy of "México" is still present alongside the closed button.
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('México'), findsOneWidget);
    expect(find.text('Peso MXN'), findsOneWidget);
    // Holiday visibility lives in settings, not in the first-run setup.
    expect(find.byType(Switch), findsNothing);
    expect(find.text('Mostrar festivos'), findsNothing);

    await tapContinue(tester);

    // 3. Permissions.
    expect(find.text('Permisos de SGI'), findsOneWidget);
    expect(find.text('3/4'), findsOneWidget);
    expect(find.text('Activar permisos'), findsOneWidget);

    await tapContinue(tester);

    // 4. Personalization: appearance only, no personal data.
    expect(find.text('Personaliza tu Experiencia'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text('Comenzar'), findsOneWidget);
    expect(find.text('Color de acento'), findsOneWidget);
    expect(find.text('Claro'), findsOneWidget);
    expect(find.text('Oscuro'), findsOneWidget);
    expect(find.text('Sistema'), findsOneWidget);
    expect(find.text('Vista previa'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.textContaining('nombre'), findsNothing);
  });

  testWidgets('appearance choices apply immediately', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    await tester.pumpWidget(buildOnboarding());
    drainNoise(tester);
    await tapContinue(tester);
    await tapContinue(tester);
    await tapContinue(tester);

    final darkText = BrainTheme.textPrimary;
    await tester.ensureVisible(find.text('Claro'));
    await tester.tap(find.text('Claro'));
    await tester.pump();
    expect(BrainTheme.textPrimary, isNot(darkText));
  });

  testWidgets('completing the setup persists the chosen settings', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    late StorageEngine engine;
    await tester.runAsync(() async {
      engine = StorageEngine();
      await engine.init(rootPath: storageRootPath());
    });
    var completed = false;

    await tester.pumpWidget(
      buildOnboarding(engine: engine, onComplete: () => completed = true),
    );
    drainNoise(tester);

    // Switch the language to English and check the setup follows it.
    await tester.tap(find.text('English'));
    await tester.pump();
    expect(find.text('Choose your language'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    await tester.tap(find.text('Start'));
    await waitUntil(tester, () => completed);
    if (!completed) {
      final snackbar = find.byType(SnackBar);
      final detail = snackbar.evaluate().isNotEmpty
          ? tester.widget<SnackBar>(snackbar).content
          : 'no snackbar was shown';
      fail('the onboarding did not complete: $detail');
    }

    final settings = SettingsStorage(engine);
    await tester.runAsync(settings.load);
    expect(settings.getString('language_code'), 'en');
    expect(settings.getString('show_holidays'), isNull);
    expect(
      await tester.runAsync(() => OnboardingScreen.isNeeded(engine: engine)),
      isFalse,
    );
  });

  testWidgets('keeps previous storage without clearing it', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    late StorageEngine engine;
    await tester.runAsync(() async {
      engine = await engineWithPreviousData();
    });
    var completed = false;

    await tester.pumpWidget(
      buildOnboarding(
        engine: engine,
        hasPreviousStorage: true,
        onComplete: () => completed = true,
      ),
    );
    await tester.pump();

    expect(find.text('Datos anteriores encontrados'), findsOneWidget);

    await tester.tap(find.text('Conservar mis datos'));
    await waitUntil(tester, () => completed);

    expect(completed, isTrue);
    expect(await tester.runAsync(() => engine.hasStoredData()), isTrue);
    expect(
      await tester.runAsync(() => OnboardingScreen.isNeeded(engine: engine)),
      isFalse,
    );
  });

  testWidgets('deleting previous storage requires confirmation', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    late StorageEngine engine;
    await tester.runAsync(() async {
      engine = await engineWithPreviousData();
    });

    await tester.pumpWidget(
      buildOnboarding(engine: engine, hasPreviousStorage: true),
    );
    await tester.pump();

    await tester.tap(find.text('Eliminar datos anteriores'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Esto elimina permanentemente'), findsOneWidget);
    final confirm = find.widgetWithText(
      FilledButton,
      'Eliminar permanentemente',
    );
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);

    await tester.tap(confirm);
    await tester.pump();
    await waitUntil(
      tester,
      () => find
          .textContaining('Esto elimina permanentemente')
          .evaluate()
          .isEmpty,
    );

    expect(find.text('Elige tu idioma'), findsOneWidget);
    // Clearing runs in the widget-test zone, so its file operations only make
    // progress while the tester pumps between real asynchronous turns.
    var stillStored = true;
    for (var i = 0; i < 200 && stillStored; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      stillStored =
          (await tester.runAsync(() => engine.hasStoredData())) ?? true;
    }
    expect(stillStored, isFalse);
  });
}
