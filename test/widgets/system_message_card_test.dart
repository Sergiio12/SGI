// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/notification_service_v2.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  Size size = const Size(320, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 2;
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
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(child: Center(child: card)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows every fixed kind and its close button', (tester) async {
    for (final type in [
      NotificationType.info,
      NotificationType.warning,
      NotificationType.success,
    ]) {
      await _pump(
        tester,
        SystemMessageCard(
          type: type,
          title: 'Title',
          message: 'Message',
          onClose: () {},
        ),
      );

      expect(find.textContaining('Title'), findsOneWidget);
      expect(find.textContaining('Message'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('runs the action and the close callback separately', (
    tester,
  ) async {
    var actions = 0;
    var closes = 0;
    await _pump(
      tester,
      SystemMessageCard(
        type: NotificationType.info,
        title: 'Update ready',
        message: 'Restart to apply the update.',
        actionLabel: 'Restart',
        onAction: () => actions++,
        onClose: () => closes++,
      ),
    );

    await tester.tap(find.text('Restart'));
    expect(actions, 1);
    expect(closes, 0);

    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(closes, 1);
  });

  testWidgets('a success card is mounted with the shared app style', (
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

    controller.showSuccess('Message');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final message = find.textContaining('Message');
    expect(message, findsOneWidget);
    final style = DefaultTextStyle.of(tester.element(message)).style;
    expect(style.decoration, isNot(TextDecoration.underline));
    expect(style.fontFamily, isNot('monospace'));

    controller.dismissAll();
    await tester.pump();
  });

  testWidgets('holds a long message at 320 dp and 2x text', (tester) async {
    await _pump(
      tester,
      SystemMessageCard(
        type: NotificationType.warning,
        title: 'A title that needs a second line on a narrow screen',
        message:
            'A much longer message that explains what happened, what was kept '
            'and what the user can do next without hiding the controls.',
        actionLabel: 'Try again',
        onAction: () {},
        onClose: () {},
      ),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
  });

  testWidgets('keeps the complete title and description without ellipsis', (
    tester,
  ) async {
    const title = 'A title that would previously lose its final word';
    const body =
        'This is the complete description. It must remain readable on a phone '
        'and must never end in an abrupt ellipsis or a chopped word.';
    await _pump(
      tester,
      const SystemMessageCard(
        type: NotificationType.warning,
        title: title,
        message: body,
        actionLabel: 'Review',
        onAction: null,
        onClose: null,
      ),
      size: const Size(360, 800),
    );

    final titleWidget = tester.widget<Text>(find.text(title));
    final bodyWidget = tester.widget<Text>(find.text(body));
    expect(titleWidget.maxLines, isNull);
    expect(titleWidget.overflow, isNull);
    expect(bodyWidget.maxLines, isNull);
    expect(bodyWidget.overflow, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stays compact on a normal phone width', (tester) async {
    await _pump(
      tester,
      SystemMessageCard(
        type: NotificationType.info,
        title: 'Guardado automático',
        message: 'Se guarda automáticamente. Puedes cambiarlo en Ajustes.',
        actionLabel: 'Ajustes',
        onAction: () {},
        onClose: () {},
      ),
    );

    expect(
      tester.getSize(find.byType(SystemMessageCard)).height,
      lessThan(230),
    );
    expect(find.text('Guardado automático'), findsOneWidget);
    expect(
      find.text('Se guarda automáticamente. Puedes cambiarlo en Ajustes.'),
      findsOneWidget,
    );
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moves a long action under the copy on a phone width', (
    tester,
  ) async {
    const body =
        'Datos de series: TVmaze (CC BY-SA) · Libros: Open Library · Mapas: '
        '© OpenStreetMap · Festivos: Nager.Date · Imágenes: Wikimedia Commons.';
    await _pump(
      tester,
      SystemMessageCard(
        type: NotificationType.info,
        title: 'Información',
        message: body,
        actionLabel: 'TVmaze (CC BY-SA)',
        onAction: () {},
        onClose: () {},
      ),
      size: const Size(412, 800),
    );

    final message = find.text(body);
    final actionLabel = find.text('TVmaze (CC BY-SA)');
    expect(
      tester.getTopLeft(actionLabel).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(message).dy),
    );
    expect(tester.getSize(actionLabel).height, lessThan(20));
    expect(tester.getSize(message).width, greaterThan(280));
    expect(tester.takeException(), isNull);
  });

  testWidgets('limits long informational bodies without splitting words', (
    tester,
  ) async {
    const body =
        'Datos de series: TVmaze (CC BY-SA). Libros: Open Library. Lugares y '
        'mapas: © OpenStreetMap contributors. Festivos: Nager.Date. Imágenes de '
        'destinos: Wikipedia/Wikimedia Commons.';
    await _pump(
      tester,
      const SystemMessageCard(
        type: NotificationType.info,
        title: 'Información',
        message: body,
        onClose: null,
      ),
    );

    final message = tester
        .widgetList<Text>(find.byType(Text))
        .firstWhere((widget) => widget.data!.startsWith('Datos de series'));
    expect(message.data!.length, lessThanOrEqualTo(160));
    expect(message.data!.endsWith('…'), isTrue);
    expect(
      tester.getSize(find.byType(SystemMessageCard)).height,
      lessThan(230),
    );
  });
}
