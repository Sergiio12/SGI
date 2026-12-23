// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/error_boundary.dart';
import 'package:second_brain/core/global_exception_manager.dart';
import 'package:second_brain/core/navigation.dart';
import 'package:second_brain/l10n/app_localizations.dart';

class _SensitiveProbeException implements Exception {
  const _SensitiveProbeException(this.payload);

  final String payload;

  @override
  String toString() => payload;
}

void main() {
  testWidgets('global error modal hides details until they are requested', (
    tester,
  ) async {
    final manager = GlobalExceptionManager.instance;
    manager.clearHistory();
    manager.record(
      const _SensitiveProbeException('PRIVATE_SENTINEL_from_exception'),
      StackTrace.current,
      source: GlobalErrorSource.zone,
    );

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigatorKey,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ErrorBoundary(
          child: Scaffold(body: Center(child: Text('Existing screen'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Existing screen'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('unexpected-error-dialog')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Ha ocurrido un error. Inténtelo más tarde y, si persiste, contacte con el desarrollador.',
      ),
      findsOneWidget,
    );
    expect(find.text('PRIVATE_SENTINEL_from_exception'), findsNothing);
    expect(find.text('Detalles técnicos'), findsOneWidget);
    expect(find.text('Informar del problema'), findsOneWidget);

    await tester.tap(find.text('Detalles técnicos'));
    // Loading the record awaits the local error store, so give the real
    // event loop a turn before settling the dialogs.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('_SensitiveProbeException'), findsWidgets);
    expect(
      find.textContaining('PRIVATE_SENTINEL_from_exception'),
      findsWidgets,
    );

    // A second modal hosts the details; closing it must not close the report.
    await tester.tap(find.text('Cerrar').last);
    await tester.pumpAndSettle();
    expect(find.text('PRIVATE_SENTINEL_from_exception'), findsNothing);
    expect(
      find.byKey(const ValueKey('unexpected-error-dialog')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    manager.clearHistory();
  });

  testWidgets('closing the modal keeps the repeats of the same error quiet', (
    tester,
  ) async {
    final manager = GlobalExceptionManager.instance;
    manager.clearHistory();
    final stack = StackTrace.fromString('trace\n#0 stableFrame');
    manager.record(
      const _SensitiveProbeException('PRIVATE_SENTINEL_from_exception'),
      stack,
      source: GlobalErrorSource.zone,
    );

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigatorKey,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ErrorBoundary(
          child: Scaffold(body: Center(child: Text('Existing screen'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('unexpected-error-dialog')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    manager.record(
      const _SensitiveProbeException('PRIVATE_SENTINEL_from_exception'),
      stack,
      source: GlobalErrorSource.zone,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('unexpected-error-dialog')), findsNothing);
    expect(find.text('Existing screen'), findsOneWidget);

    manager.clearHistory();
  });

  testWidgets('the same failure never reopens the modal after being closed', (
    tester,
  ) async {
    // A failing subtree keeps re-reporting on every rebuild. The old modal
    // suppression forgot the closed failure after a few seconds, so the very
    // same error popped the modal again: the user closed one modal and got a
    // second one for the identical problem.
    final manager = GlobalExceptionManager.instance;
    manager.clearHistory();
    final stack = StackTrace.fromString('trace\n#0 stableRebuildFrame');
    manager.record(
      const _SensitiveProbeException('PRIVATE_SENTINEL_from_exception'),
      stack,
      source: GlobalErrorSource.zone,
    );

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigatorKey,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ErrorBoundary(
          child: Scaffold(body: Center(child: Text('Existing screen'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('unexpected-error-dialog')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('unexpected-error-dialog')), findsNothing);

    // Let the short dedupe window and its fingerprint cleanup expire, then
    // reproduce the same failure: still no modal, the report stays logged.
    await tester.pump(const Duration(seconds: 10));
    manager.record(
      const _SensitiveProbeException('PRIVATE_SENTINEL_from_exception'),
      stack,
      source: GlobalErrorSource.zone,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('unexpected-error-dialog')), findsNothing);
    expect(find.text('Existing screen'), findsOneWidget);

    // A different failure is never swallowed: it gets its own modal.
    manager.record(
      ArgumentError('a genuinely different failure'),
      StackTrace.fromString('trace\n#0 differentFrame'),
      source: GlobalErrorSource.zone,
    );
    // Explicit frames drive the post-frame notification chain once the tree
    // is idle and no frame is pending.
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('unexpected-error-dialog')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    manager.clearHistory();
  });
}
