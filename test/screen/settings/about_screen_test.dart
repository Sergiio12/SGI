// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/settings/about_screen.dart';
import 'package:second_brain/screen/settings/license_screen.dart';
import 'package:second_brain/screen/settings/licenses_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? clipboardText;

  setUp(() {
    clipboardText = null;
    PackageInfo.setMockInitialValues(
      appName: 'SGI',
      packageName: 'es.sgi.system',
      version: '2.1.15-beta',
      buildNumber: '1790509175',
      buildSignature: '',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            clipboardText = data['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('shows only the common details until technical details expand', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('v2.1.15-beta'), findsWidgets);
    final platformName = switch (Platform.operatingSystem) {
      'windows' => 'Windows',
      'macos' => 'macOS',
      'linux' => 'Linux',
      'android' => 'Android',
      'ios' => 'iOS',
      _ => Platform.operatingSystem,
    };
    expect(find.text(platformName), findsWidgets);
    expect(find.text('es.sgi.system'), findsNothing);
    expect(find.text('Technical details'), findsOneWidget);

    await tester.tap(find.text('Technical details'));
    await tester.pumpAndSettle();

    expect(find.text('es.sgi.system'), findsOneWidget);
    expect(find.text('1790509175'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('ACKNOWLEDGEMENTS'), 300);
    await tester.pumpAndSettle();
    expect(find.text('ACKNOWLEDGEMENTS'), findsOneWidget);
    expect(find.text('Support'), findsNothing);
    expect(find.text('Report an issue'), findsNothing);
    expect(find.text('Rate the app'), findsNothing);
    expect(find.text('Share SGI'), findsNothing);
  });

  testWidgets('shows the legal documents, license summary and footer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800 * 2, 2600 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Legal notice'), findsOneWidget);
    expect(find.text('Terms of use'), findsOneWidget);
    expect(find.textContaining('draft'), findsNothing);
    expect(
      find.textContaining('The official PolyForm Noncommercial 1.0.0 text'),
      findsNothing,
    );
    expect(
      find.textContaining('Sergio Asensio Rodriguez · PolyForm-Noncommercial'),
      findsNothing,
    );
    expect(find.text('View full license'), findsOneWidget);
    expect(find.text('View source code'), findsOneWidget);
  });

  testWidgets('opens the legal documents routes', (tester) async {
    tester.view.physicalSize = const Size(800 * 2, 2600 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {
          AppRoutes.privacyPolicy: (_) => const Scaffold(body: Text('privacy-route')),
          AppRoutes.legalNotice: (_) => const Scaffold(body: Text('notice-route')),
          AppRoutes.termsOfUse: (_) => const Scaffold(body: Text('terms-route')),
        },
        home: const AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('privacy-route'), findsOneWidget);
    Navigator.of(tester.element(find.text('privacy-route'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Legal notice'));
    await tester.pumpAndSettle();
    expect(find.text('notice-route'), findsOneWidget);
    Navigator.of(tester.element(find.text('notice-route'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terms of use'));
    await tester.pumpAndSettle();
    expect(find.text('terms-route'), findsOneWidget);
  });

  testWidgets('opens the in-app license viewer', (tester) async {
    tester.view.physicalSize = const Size(800 * 2, 1400 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {AppRoutes.license: (_) => const LicenseScreen()},
        home: const AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.text('View full license');
    await tester.scrollUntilVisible(row, 300);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(LicenseScreen), findsOneWidget);
    expect(find.text('License'), findsWidgets);
  });

  testWidgets('opens the external licenses screen', (tester) async {
    tester.view.physicalSize = const Size(800 * 2, 1800 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {AppRoutes.licenses: (_) => const LicensesScreen()},
        home: const AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.text('Third-party licenses');
    await tester.scrollUntilVisible(row, 300);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(LicensesScreen), findsOneWidget);
  });

  testWidgets('copies diagnostics from the technical details card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800 * 2, 1400 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Technical details'));
    await tester.pumpAndSettle();

    expect(
      find.byTooltip('Copy version and diagnostic details'),
      findsOneWidget,
    );
    final copy = find.widgetWithText(OutlinedButton, 'Copy');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pump();

    expect(clipboardText, isNotNull);
    expect(clipboardText, contains('SGI v2.1.15-beta+1790509175'));
    expect(clipboardText, contains('Build: 1790509175'));
    expect(clipboardText, contains('Package: es.sgi.system'));
    expect(clipboardText, contains('Platform:'));
    expect(clipboardText, contains('PolyForm-Noncommercial-1.0.0'));
  });
}
