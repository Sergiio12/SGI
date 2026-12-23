// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/core/floating_ui_state.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/fixed_messages.dart';
import 'package:second_brain/widgets/selection_header.dart';

Widget _app(Widget home, {List<NavigatorObserver> observers = const []}) {
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    navigatorObservers: observers,
    home: home,
  );
}

void main() {
  setUp(FloatingUiState.resetForTest);
  tearDown(FloatingUiState.resetForTest);

  testWidgets('a source registered during build does not rebuild mid-frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: FloatingUiState.active,
              builder: (_, hidden, _) => Text(hidden ? 'hidden' : 'visible'),
            ),
            Builder(
              builder: (_) {
                FloatingUiState.setSource('build-source', true);
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('hidden'), findsOneWidget);
  });

  testWidgets('fixed messages hide while a floating layer is active', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: FixedMessageStack(
            messages: [
              FixedMessage(
                type: NotificationType.warning,
                title: 'Permission warning',
                message: 'This message must step aside.',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Permission warning'), findsOneWidget);

    FloatingUiState.setSource('test-overlay', true);
    await tester.pump();
    expect(find.text('Permission warning'), findsNothing);

    FloatingUiState.setSource('test-overlay', false);
    await tester.pump();
    expect(find.text('Permission warning'), findsOneWidget);
  });

  testWidgets('the bulk selection bar owns the floating state', (tester) async {
    Future<void> pump(int count) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SelectionScaffold(
              count: count,
              onClear: () {},
              actions: const [],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump(1);
    expect(FloatingUiState.active.value, isTrue);

    await pump(0);
    expect(FloatingUiState.active.value, isFalse);
  });

  testWidgets('a dialog route hides and then restores fixed messages', (
    tester,
  ) async {
    final observer = FloatingUiRouteObserver();
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) =>
                      const AlertDialog(content: Text('Dialog content')),
                ),
                child: const Text('Open dialog'),
              ),
            ),
          ),
        ),
        observers: [observer],
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(FloatingUiState.active.value, isTrue);

    Navigator.of(tester.element(find.text('Dialog content'))).pop();
    await tester.pumpAndSettle();
    expect(FloatingUiState.active.value, isFalse);
  });
}
