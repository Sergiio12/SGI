// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/core/floating_ui_state.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/fixed_messages.dart';

Widget _app(Widget home, {NotificationController? controller}) {
  final notifications = controller ?? NotificationController();
  return ChangeNotifierProvider<NotificationController>.value(
    value: notifications,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) =>
          NotificationWrapper(child: child ?? const SizedBox.shrink()),
      home: home,
    ),
  );
}

void _noop() {}

void main() {
  testWidgets('fixed messages always order warnings before information', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.info,
                    title: 'Info',
                    message: 'Info body',
                  ),
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning',
                    message: 'Warning body',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final warningTop = tester.getTopLeft(find.text('Warning')).dy;
    final infoTop = tester.getTopLeft(find.textContaining('Info body')).dy;
    expect(warningTop, lessThan(infoTop));
  });

  testWidgets('fixed messages never overlap each other', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning',
                    message:
                        'A warning that wraps over a couple of lines so the '
                        'stack has a measurable height.',
                    actionLabel: 'Review',
                  ),
                  FixedMessage(
                    type: NotificationType.info,
                    title: 'Info',
                    message: 'Another message below the warning.',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final cards = find.byType(SystemMessageCard);
    expect(cards, findsNWidgets(2));
    final first = tester.getRect(cards.first);
    final second = tester.getRect(cards.last);
    expect(second.top, greaterThan(first.bottom));
    expect(first.width, closeTo(second.width, 1));
  });

  testWidgets('multiple warnings form a deck and can be switched', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning one',
                    message: 'First warning.',
                  ),
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning two',
                    message: 'Second warning.',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(FixedMessageDeck), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    // The deck is the only accumulation mode: no expanded list and no
    // "view all" escape that would look different.
    expect(find.text('View all'), findsNothing);
    expect(find.textContaining('First warning.'), findsOneWidget);
    expect(find.textContaining('Second warning.'), findsNothing);

    await tester.drag(find.byType(FixedMessageDeck), const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.textContaining('Second warning.'), findsOneWidget);
    expect(find.textContaining('First warning.'), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    expect(find.textContaining('First warning.'), findsOneWidget);
  });

  testWidgets('a single fixed message is a plain card without pager', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Only warning',
                    message: 'No deck is needed here.',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('/1'), findsNothing);
    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
  });

  testWidgets('warnings and information get independent decks', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.info,
                    title: 'Info one',
                    message: 'First info.',
                  ),
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning one',
                    message: 'First warning.',
                  ),
                  FixedMessage(
                    type: NotificationType.info,
                    title: 'Info two',
                    message: 'Second info.',
                  ),
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Warning two',
                    message: 'Second warning.',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final decks = find.byType(FixedMessageDeck);
    expect(decks, findsNWidgets(2));
    expect(
      tester.getTopLeft(decks.first).dy,
      lessThan(tester.getTopLeft(decks.last).dy),
    );
    expect(find.text('1/2'), findsNWidgets(2));
  });

  testWidgets('the compact card keeps the action and close beside the copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: SystemMessageCard(
              type: NotificationType.info,
              title: 'Guardado automatico de notas',
              message:
                  'El guardado automatico esta activado. Puedes cambiarlo '
                  'en Ajustes > Comportamiento.',
              actionLabel: 'Ajustes',
              onAction: _noop,
              onClose: _noop,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final card = tester.getRect(find.byType(SystemMessageCard));
    final action = tester.getRect(find.text('Ajustes'));
    final close = tester.getRect(find.byIcon(Icons.close_rounded));
    expect(card.height, lessThan(120));
    expect(action.left, greaterThan(card.center.dx));
    expect((action.center.dy - close.center.dy).abs(), lessThan(2));
    expect(close.left, greaterThan(action.left));
  });

  testWidgets('closing one card leaves the rest of the deck', (tester) async {
    var messages = <FixedMessage>[
      const FixedMessage(
        type: NotificationType.warning,
        title: 'First warning',
        message: 'Closable.',
      ),
      const FixedMessage(
        type: NotificationType.warning,
        title: 'Second warning',
        message: 'Also closable.',
      ),
    ];
    late StateSetter setState;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, set) {
              setState = set;
              return Column(
                children: [
                  FixedMessageStack(messages: messages),
                  const Expanded(child: SizedBox()),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // Add the callback after the first build so the test can remove the card.
    setState(() {
      messages = [
        FixedMessage(
          type: NotificationType.warning,
          title: 'First warning',
          message: 'Closable.',
          onClose: () => setState(() => messages = messages.sublist(1)),
        ),
        messages[1],
      ];
    });
    await tester.pump();

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pump();

    expect(find.byType(SystemMessageCard), findsOneWidget);
    expect(find.text('1/2'), findsNothing);
    expect(find.textContaining('Second warning'), findsOneWidget);
  });

  testWidgets('a success confirmation hides fixed messages until it closes', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    addTearDown(MessageLayout.resetForTest);
    addTearDown(FloatingUiState.resetForTest);

    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              FixedMessageStack(
                messages: [
                  FixedMessage(
                    type: NotificationType.warning,
                    title: 'Persistent warning',
                    message: 'It must step aside for a confirmation.',
                  ),
                ],
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
        controller: controller,
      ),
    );
    await tester.pump();
    expect(find.text('Persistent warning'), findsOneWidget);

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Persistent warning'), findsNothing);

    controller.dismissAll();
    await tester.pump();
    await tester.pump();
    expect(find.text('Persistent warning'), findsOneWidget);
  });

  testWidgets('a success confirmation reserves and releases its top inset', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    addTearDown(MessageLayout.resetForTest);

    await tester.pumpWidget(
      _app(const Scaffold(body: SizedBox.expand()), controller: controller),
    );
    await tester.pump();

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Saved'), findsOneWidget);
    expect(MessageLayout.successInset.value, greaterThan(0));

    controller.dismissAll();
    await tester.pump();
    await tester.pump();
    expect(MessageLayout.successInset.value, 0);
  });

  testWidgets('a success confirmation shows the time it has left', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    addTearDown(MessageLayout.resetForTest);

    await tester.pumpWidget(
      _app(const Scaffold(body: SizedBox.expand()), controller: controller),
    );
    await tester.pump();

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final bar = find.byKey(const ValueKey('notification-lifetime'));
    expect(bar, findsOneWidget);
    final start = tester.widget<LinearProgressIndicator>(bar).value!;
    expect(start, greaterThan(0));

    await tester.pump(const Duration(seconds: 2));
    final later = tester.widget<LinearProgressIndicator>(bar).value!;
    expect(later, lessThan(start));

    controller.dismissAll();
    await tester.pump();
  });

  testWidgets('a success card stays at the top while the page scrolls', (
    tester,
  ) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    addTearDown(MessageLayout.resetForTest);

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ListView.builder(
            itemCount: 30,
            itemBuilder: (_, index) =>
                SizedBox(height: 60, child: Text('Row $index')),
          ),
        ),
        controller: controller,
      ),
    );
    await tester.pump();

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final success = find.textContaining('Saved');
    final initialSuccessTop = tester.getTopLeft(success).dy;

    await tester.drag(find.byType(ListView), const Offset(0, -120));
    // The success card now has a running lifetime animation; pumpAndSettle
    // would wait for it to expire and remove the card.
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.getTopLeft(success).dy, initialSuccessTop);

    controller.dismissAll();
    await tester.pump();
  });

  testWidgets('a late banner does not move the success card', (tester) async {
    final controller = NotificationController();
    addTearDown(controller.dispose);
    addTearDown(MessageLayout.resetForTest);

    var showBanner = false;
    late StateSetter setState;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, set) {
              setState = set;
              return Column(
                children: [
                  FixedMessageStack(
                    messages: [
                      if (showBanner)
                        const FixedMessage(
                          type: NotificationType.warning,
                          title: 'Late banner',
                          message: 'Appeared after the confirmation.',
                        ),
                    ],
                  ),
                  const Expanded(child: SizedBox()),
                ],
              );
            },
          ),
        ),
        controller: controller,
      ),
    );
    await tester.pump();

    controller.showSuccess('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final initialSuccessTop = tester
        .getTopLeft(find.textContaining('Saved'))
        .dy;

    setState(() => showBanner = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester.getTopLeft(find.textContaining('Saved')).dy,
      initialSuccessTop,
    );

    controller.dismissAll();
    await tester.pump();
  });
}
