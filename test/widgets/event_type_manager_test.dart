// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event_type_config.dart';
import 'package:second_brain/providers/event_type_configs_provider.dart';
import 'package:second_brain/widgets/event_type_manager.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  Future<void> _openEditType(WidgetTester tester, String name) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final configs = EventTypeConfigsProvider(storage: storage);
    await configs.loadConfigs();
    addTearDown(() async {
      await configs.flush();
      configs.dispose();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<EventTypeConfigsProvider>.value(
        value: configs,
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => EventTypeManager.show(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('empty or duplicate type name shows inline validation', (
    tester,
  ) async {
    await _openEditType(tester, 'Cumpleaños');

    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Editar tipo'), findsOneWidget);
    expect(find.text('El título es obligatorio'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Cita');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Editar tipo'), findsOneWidget);
    expect(find.text('Ya existe un tipo con ese nombre'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('double save does not empty the navigator history', (
    tester,
  ) async {
    await _openEditType(tester, 'Cumpleaños');

    await tester.enterText(find.byType(TextField).first, 'Cumpleaños especial');
    await tester.tap(find.text('Guardar'));
    await tester.tap(find.text('Guardar'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Editar tipo'), findsNothing);
    expect(find.text('Gestionar tipos de evento'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'manage types shows monochrome icons and edit hides emoji toggle',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final storage = MockStorageService();
      final configs = EventTypeConfigsProvider(storage: storage);
      await configs.loadConfigs();
      addTearDown(() async {
        await configs.flush();
        configs.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<EventTypeConfigsProvider>.value(
          value: configs,
          child: MaterialApp(
            theme: BrainTheme.darkTheme,
            locale: const Locale('es'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => EventTypeManager.show(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Gestionar tipos de evento'), findsOneWidget);
      expect(find.text('🎂'), findsNothing);
      expect(find.byIcon(Icons.cake_rounded), findsWidgets);

      await tester.tap(find.text('Cumpleaños'));
      await tester.pumpAndSettle();

      expect(find.text('Editar tipo'), findsOneWidget);
      expect(find.text('Icono monocromático'), findsNothing);
      expect(find.text('Color'), findsOneWidget);
      expect(find.text('NOTIFICACIONES'), findsOneWidget);
      expect(find.byIcon(EventTypeConfig.iconChoices.first), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('picking an icon or option closes only the modal sheet', (
    tester,
  ) async {
    await _openEditType(tester, 'Cumpleaños');

    await tester.tap(find.byIcon(EventTypeConfig.iconChoices.first).first);
    await tester.pumpAndSettle();
    expect(find.text('Editar tipo'), findsOneWidget);

    await tester.tap(find.byIcon(EventTypeConfig.iconChoices[1]));
    await tester.pumpAndSettle();
    expect(find.text('Editar tipo'), findsOneWidget);
    expect(find.byIcon(EventTypeConfig.iconChoices[1]), findsWidgets);

    await tester.tap(find.text('1 día'));
    await tester.pumpAndSettle();
    expect(find.text('Editar tipo'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, '1 h'));
    await tester.pumpAndSettle();

    expect(find.text('Editar tipo'), findsOneWidget);
    expect(find.text('1 h'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
