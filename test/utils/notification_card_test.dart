// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/notification_service_v2.dart';

Widget _host(Widget child) => MaterialApp(
  theme: BrainTheme.darkTheme,
  locale: const Locale('es'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('each message type keeps its own icon', (tester) async {
    await tester.pumpWidget(
      _host(
        const Column(
          children: [
            SystemMessageCard(
              type: NotificationType.success,
              title: 'Success',
              message: 'Saved',
            ),
            SystemMessageCard(
              type: NotificationType.info,
              title: 'Information',
              message: 'Data',
            ),
            SystemMessageCard(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Careful',
            ),
          ],
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.byIcon(Icons.info_rounded), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.byIcon(Icons.cancel_rounded), findsNothing);
  });

  testWidgets('runs the action and the close callback separately', (
    tester,
  ) async {
    var actions = 0;
    var closes = 0;
    await tester.pumpWidget(
      _host(
        SystemMessageCard(
          type: NotificationType.warning,
          title: 'Update ready',
          message: 'Restart to apply the update.',
          actionLabel: 'Restart',
          onAction: () => actions++,
          onClose: () => closes++,
        ),
      ),
    );

    await tester.tap(find.text('Restart'));
    expect(actions, 1);
    expect(closes, 0);

    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(closes, 1);
  });

  testWidgets('successes mounted in the app builder use their own style', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationController>.value(
        value: controller,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              NotificationWrapper(child: child ?? const SizedBox.shrink()),
          home: const Scaffold(),
        ),
      ),
    );

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final message = find.textContaining('Saved');
    expect(message, findsOneWidget);
    final style = DefaultTextStyle.of(tester.element(message)).style;
    expect(style.decoration, isNot(TextDecoration.underline));
    expect(style.fontFamily, isNot('monospace'));

    // Drop the card while the test is still inside the fake-async zone,
    // otherwise its 4-second auto-dismiss timer is reported as pending.
    controller.dismissAll();
    await tester.pump();
  });

  testWidgets('a success card ignores body taps and closes from its X', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationController>.value(
        value: controller,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              NotificationWrapper(child: child ?? const SizedBox.shrink()),
          home: const Scaffold(),
        ),
      ),
    );

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Saved'), findsOneWidget);

    await tester.tap(find.textContaining('Saved'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Saved'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saved'), findsNothing);

    controller.dismissAll();
  });

  testWidgets('holds a long message at 320 dp and 2x text', (tester) async {
    tester.view.physicalSize = const Size(320, 800) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const Scaffold(
          body: Center(
            child: SystemMessageCard(
              type: NotificationType.warning,
              title: 'A title that needs a second line on a narrow screen',
              message:
                  'A much longer message that explains what happened, what '
                  'was kept and what the user can do next without hiding the '
                  'controls.',
              actionLabel: 'Try again',
              onClose: null,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fills the card width so the action label does not wrap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        Center(
          child: SystemMessageCard(
            type: NotificationType.success,
            title: 'Success',
            message: 'Task moved to trash',
            actionLabel: 'Undo',
            onAction: () {},
            onClose: () {},
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(SystemMessageCard)).width, 320);
    expect(tester.getSize(find.text('Undo')).height, lessThan(30));
    expect(tester.takeException(), isNull);
  });

  test('limitInfoMessage never splits a surrogate pair at the limit', () {
    final text = '${'a' * 138}😀😀😀';
    final limited = SystemMessageCard.limitInfoMessage(text);
    expect(limited, '${'a' * 138}😀…');
    expect(
      limited.runes.length,
      lessThanOrEqualTo(SystemMessageCard.maxInfoMessageLength),
    );
    final short = '  mensaje corto  ';
    expect(SystemMessageCard.limitInfoMessage(short), 'mensaje corto');
  });
}
