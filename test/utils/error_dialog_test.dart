// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/utils/global_settings.dart';
import 'package:second_brain/utils/notification_service_v2.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

Future<void> _pumpHost(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const NotificationHost(
        child: Scaffold(body: SizedBox.expand()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an execution error is a floating standard message, not a modal', (
    tester,
  ) async {
    await _pumpHost(tester);

    showErrorDialog('No se pudo guardar el elemento.');
    showErrorDialog('No se pudo guardar el elemento.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('app-message-dialog')), findsNothing);
    expect(find.text('No se pudo guardar el elemento.'), findsOneWidget);
    expect(find.text('Ocurrió un error'), findsOneWidget);
    expect(find.text('Aceptar'), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('No se pudo guardar el elemento.'), findsNothing);
  });

  testWidgets('warnings and information use the same floating card', (
    tester,
  ) async {
    await _pumpHost(tester);

    showWarningDialog('No se pudo obtener la ubicación.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No se pudo obtener la ubicación.'), findsOneWidget);
    expect(find.text('Advertencia'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-message-dialog')), findsNothing);

    showInfoDialog('No hay movimientos que exportar.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No hay movimientos que exportar.'), findsOneWidget);
    expect(find.text('Información'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-message-dialog')), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('No hay movimientos que exportar.'), findsNothing);
  });

  test('the display duration preference applies to warnings too', () async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setToastDurationSeconds(7);
    setGlobalSettings(settings);

    final controller = NotificationController();
    setGlobalNotificationController(controller);
    showWarningDialog('Aviso de prueba');

    expect(controller.activeNotifications, hasLength(1));
    final notification = controller.activeNotifications.single.notification;
    expect(notification.type, NotificationType.warning);
    expect(notification.duration, const Duration(seconds: 7));

    controller.dispose();
    clearGlobalSettings();
    settings.dispose();
  });
}
