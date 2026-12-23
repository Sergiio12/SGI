// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/settings/permissions_screen.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/widgets/permission_status_banner.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => AppPermissions.status.value = null);
  tearDown(() => AppPermissions.status.value = null);

  testWidgets('setup screen explains every permission and can continue', (
    tester,
  ) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open-permissions'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PermissionsScreen(firstRun: true),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-permissions')));
    await tester.pumpAndSettle();

    expect(find.text('All set'), findsOneWidget);
    expect(find.text('Get SGI fully ready'), findsNothing);
    expect(
      find.byKey(const Key('permission-card-notifications')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('permission-card-location')), findsOneWidget);
    expect(find.textContaining('Battery optimization'), findsNothing);
    expect(find.byKey(const Key('permissions-later')), findsOneWidget);

    await tester.tap(find.byKey(const Key('permissions-primary')));
    await tester.pumpAndSettle();

    expect(find.text('Get SGI fully ready'), findsNothing);
  });

  testWidgets('banner warns while a permission is missing and hides after', (
    tester,
  ) async {
    await _pump(tester, const Scaffold(body: PermissionStatusBanner()));

    AppPermissions.status.value = const AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    await tester.pump();

    expect(find.textContaining('Permissions needed'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);

    AppPermissions.status.value = AppPermissionStatus.ready;
    await tester.pump();
    expect(find.textContaining('Permissions needed'), findsNothing);
  });

  testWidgets('banner can be dismissed and warns again after a revocation', (
    tester,
  ) async {
    await _pump(tester, const Scaffold(body: PermissionStatusBanner()));

    const missing = AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    AppPermissions.status.value = missing;
    await tester.pump();

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.textContaining('Permissions needed'), findsNothing);

    AppPermissions.status.value = AppPermissionStatus.ready;
    await tester.pump();
    AppPermissions.status.value = missing;
    await tester.pump();
    expect(find.textContaining('Permissions needed'), findsOneWidget);
  });
}
