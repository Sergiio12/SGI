// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/repository_update_service.dart';
import 'package:second_brain/services/update_policy_service.dart';
import 'package:second_brain/widgets/update_policy_gate.dart';

SignedUpdateManifest _manifest({
  int latestBuild = 2000,
  int minSupportedBuild = 1000,
  UpdatePolicyLevel policy = UpdatePolicyLevel.optional,
}) => SignedUpdateManifest(
  channel: 'stable',
  latestVersion: '7.2.0',
  latestBuild: latestBuild,
  minSupportedVersion: '7.0.0',
  minSupportedBuild: minSupportedBuild,
  policy: policy,
  downloadUrl:
      'https://github.com/Sergiio12/SGI/releases/download/v7.2.0/SGI-7.2.0.apk',
  sizeBytes: 12,
  sha256: 'a' * 64,
  notes: 'Mejoras',
  reason: 'Correcciones',
  packageName: UpdatePolicyService.expectedPackageName,
  signerSha256: UpdatePolicyService.officialSignerSha256,
);

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('es'),
  theme: BrainTheme.darkTheme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void main() {
  testWidgets('mandatory policy blocks the app with no dismiss button', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.mandatory),
            serial: 3,
          ),
          child: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => opened++,
                child: const Text('ABRIR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Actualización obligatoria'), findsOneWidget);
    expect(find.text('Descargar actualización'), findsOneWidget);
    expect(find.text('Más tarde'), findsNothing);
    await tester.tap(find.text('ABRIR'), warnIfMissed: false);
    await tester.pump();
    expect(opened, 0);
  });

  testWidgets('installed build below minSupportedBuild is mandatory too', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 900,
          installedVersionOverride: '6.9.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.optional),
            serial: 3,
          ),
          child: const Scaffold(body: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización obligatoria'), findsOneWidget);
    expect(find.text('Más tarde'), findsNothing);
  });

  testWidgets('optional update can be dismissed for the session', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.optional),
            serial: 2,
          ),
          child: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => opened++,
                child: const Text('ABRIR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización opcional disponible'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
    await tester.tap(find.text('Más tarde'));
    await tester.pumpAndSettle();
    expect(find.text('Actualización opcional disponible'), findsNothing);
    await tester.tap(find.text('ABRIR'));
    expect(opened, 1);
  });

  testWidgets('recommended update shows its own title', (tester) async {
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.recommended),
            serial: 2,
          ),
          child: const Scaffold(body: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización recomendada'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
  });

  testWidgets('new #MAJOR/#MINOR commit forces mandatory update', (
    tester,
  ) async {
    const commit = RequiredCommit(
      sha: 'abcdef1234567890',
      shortSha: 'abcdef1',
      subject: 'feat: #MAJOR nuevo motor',
      tag: '#MAJOR',
      url: 'https://github.com/Sergiio12/SGI/commit/abcdef1234567890',
    );
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.optional),
            serial: 2,
          ),
          requiredCommitsOverride: () async => const [commit],
          child: const Scaffold(body: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización obligatoria'), findsOneWidget);
    expect(find.textContaining('#MAJOR'), findsWidgets);
    expect(find.text('Descargar actualización'), findsOneWidget);
    expect(find.text('Más tarde'), findsNothing);
  });

  testWidgets(
    'tagged commit without a published signed update does not block the app',
    (tester) async {
      const commit = RequiredCommit(
        sha: 'abcdef1234567890',
        shortSha: 'abcdef1',
        subject: 'feat: #MINOR ajuste',
        tag: '#MINOR',
        url: 'https://github.com/Sergiio12/SGI/commit/abcdef1234567890',
      );
      await tester.pumpWidget(
        _app(
          UpdatePolicyGate(
            platformOverride: TargetPlatform.android,
            installedBuildOverride: 2000,
            installedVersionOverride: '7.2.0',
            loadOverride: () async => UpdatePolicyState(
              manifest: _manifest(
                policy: UpdatePolicyLevel.optional,
                latestBuild: 2000,
              ),
              serial: 2,
            ),
            requiredCommitsOverride: () async => const [commit],
            child: const Scaffold(body: Text('CONTENIDO')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONTENIDO'), findsOneWidget);
      expect(find.text('Actualización obligatoria'), findsNothing);
      expect(find.text('Abrir releases del repositorio'), findsNothing);
    },
  );

  testWidgets('optional update locks the app once the grace window expires', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          gracePeriodOverride: const Duration(seconds: 5),
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.optional),
            serial: 2,
          ),
          child: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => opened++,
                child: const Text('ABRIR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización opcional disponible'), findsOneWidget);
    expect(find.textContaining('24 horas'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);

    await tester.tap(find.text('Más tarde'));
    await tester.pumpAndSettle();
    expect(find.text('Actualización opcional disponible'), findsNothing);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Actualización obligatoria'), findsOneWidget);
    expect(find.textContaining('plazo de 24 horas'), findsOneWidget);
    expect(find.text('Más tarde'), findsNothing);
    await tester.tap(find.text('ABRIR'), warnIfMissed: false);
    await tester.pump();
    expect(opened, 0);
  });

  testWidgets('non-Android platforms ignore the Android APK manifest', (
    tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.iOS,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async {
            loads++;
            return UpdatePolicyState(
              manifest: _manifest(policy: UpdatePolicyLevel.mandatory),
              serial: 3,
            );
          },
          child: const Scaffold(body: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 0);
    expect(find.text('CONTENIDO'), findsOneWidget);
    expect(find.text('Actualizar'), findsNothing);

    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.windows,
          installedBuildOverride: 1500,
          installedVersionOverride: '7.1.0',
          loadOverride: () async {
            loads++;
            return UpdatePolicyState(
              manifest: _manifest(policy: UpdatePolicyLevel.mandatory),
              serial: 3,
            );
          },
          child: const Scaffold(body: Text('ESCRITORIO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 0);
    expect(find.text('ESCRITORIO'), findsOneWidget);
  });

  testWidgets('resuming the app rechecks the update policy', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 2000,
          installedVersionOverride: '7.2.0',
          loadOverride: () async {
            loads++;
            return UpdatePolicyState(
              manifest: _manifest(latestBuild: 2000),
              serial: 3,
            );
          },
          child: const Scaffold(body: Text('LISTO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.text('LISTO'), findsOneWidget);
  });

  testWidgets('up-to-date installs are not blocked', (tester) async {
    await tester.pumpWidget(
      _app(
        UpdatePolicyGate(
          platformOverride: TargetPlatform.android,
          installedBuildOverride: 2000,
          installedVersionOverride: '7.2.0',
          loadOverride: () async => UpdatePolicyState(
            manifest: _manifest(policy: UpdatePolicyLevel.mandatory),
            serial: 4,
          ),
          child: const Scaffold(body: Text('CONTENIDO')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización obligatoria'), findsNothing);
    expect(find.text('CONTENIDO'), findsOneWidget);
  });
}
