// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/load_error_screen.dart';

/// The screen that replaced the endless spinner shown when a provider could
/// not read its data. It explains the failure and offers retry and, when
/// available, a route to restore an encrypted backup.
void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    required VoidCallback onRetry,
    VoidCallback? onRestoreBackup,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size size = const Size(360, 740),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: LoadErrorScreen(
        onRetry: onRetry,
        onRestoreBackup: onRestoreBackup,
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('LoadErrorScreen', () {
    testWidgets('explains the failure and offers a retry', (tester) async {
      var retries = 0;
      await pumpScreen(tester, onRetry: () => retries++);

      expect(find.text('Your data could not be loaded'), findsOneWidget);
      expect(find.textContaining('still on this device'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Restore an encrypted backup'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retries, 1);
    });

    testWidgets('offers encrypted-backup recovery when a handler is provided',
        (tester) async {
      var restores = 0;
      await pumpScreen(
        tester,
        onRetry: () {},
        onRestoreBackup: () => restores++,
      );

      expect(find.text('Restore an encrypted backup'), findsOneWidget);
      await tester.tap(find.text('Restore an encrypted backup'));
      expect(restores, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is translated', (tester) async {
      await pumpScreen(
        tester,
        onRetry: () {},
        onRestoreBackup: () {},
        locale: const Locale('es'),
      );

      expect(find.text('No se pudieron cargar tus datos'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Restaurar una copia cifrada'), findsOneWidget);
    });

    testWidgets('fits small phones and large font scales without overflowing',
        (tester) async {
      for (final size in const [Size(320, 568), Size(360, 740)]) {
        for (final scale in const [1.0, 1.3, 2.0]) {
          await pumpScreen(
            tester,
            onRetry: () {},
            onRestoreBackup: () {},
            size: size,
            textScale: scale,
          );

          expect(tester.takeException(), isNull,
              reason: 'size $size at text scale $scale');
          expect(find.text('Retry'), findsOneWidget,
              reason: 'size $size at text scale $scale');
          expect(find.text('Restore an encrypted backup'), findsOneWidget,
              reason: 'size $size at text scale $scale');
        }
      }
    });

    testWidgets('the compact variant fits inside an already built screen',
        (tester) async {
      // Used by the finance list and the calendar day panel, where a full
      // screen Scaffold cannot be returned.
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var retries = 0;
      await tester.pumpWidget(MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          // The inline variant is deliberately not scrollable; it is embedded
          // in screens (lists, day panels) whose body already scrolls.
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 200),
                LoadErrorView(compact: true, onRetry: () => retries++),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget,
          reason: 'the compact view must not nest another Scaffold');
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });

    testWidgets('retry button is a 48 dp tall target', (tester) async {
      await pumpScreen(tester, onRetry: () {});

      final button = tester.getSize(find.byType(FilledButton));
      expect(button.height, greaterThanOrEqualTo(48));
    });
  });
}
