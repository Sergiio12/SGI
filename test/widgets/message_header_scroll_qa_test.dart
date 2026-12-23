// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/collection_top_layout.dart';
import 'package:second_brain/widgets/fixed_messages.dart';

Widget _app(Widget body) {
  return ChangeNotifierProvider(
    create: (_) => NotificationController(),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: body),
    ),
  );
}

ScrollableState _listScrollable(WidgetTester tester) {
  return tester.state<ScrollableState>(
    find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    ),
  );
}

Widget _fixedHeaderApp() {
  return _app(
    Column(
      children: [
        const FixedMessageStack(
          messages: [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Slow drag warning body.',
            ),
          ],
        ),
        Expanded(
          child: ListView.builder(
            itemCount: 30,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Row $i')),
          ),
        ),
      ],
    ),
  );
}

Widget _collectionApp() {
  return _app(
    CollectionTopLayout(
      header: const SizedBox(height: 70, child: Center(child: Text('Header'))),
      messages: const [
        FixedMessage(
          type: NotificationType.warning,
          title: 'Warning',
          message: 'Slow drag warning body.',
        ),
        FixedMessage(
          type: NotificationType.info,
          title: 'Info',
          message: 'Slow drag info body.',
        ),
      ],
      builder: (context, topInset) => ListView.builder(
        padding: EdgeInsets.only(top: topInset),
        itemCount: 30,
        itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Row $i')),
      ),
    ),
  );
}

void main() {
  setUp(() => AppPermissions.status.value = AppPermissionStatus.ready);
  tearDown(() => AppPermissions.status.value = null);

  testWidgets(
    'fixed header keeps 1:1 slow vertical scroll after a long press',
    (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_fixedHeaderApp());
      await tester.pump();
      await tester.pump();

      final headerHeight = tester
          .getSize(find.byType(FixedMessageStack))
          .height;
      final initialRow = tester.getTopLeft(find.text('Row 0')).dy;
      final initialPixels = _listScrollable(tester).position.pixels;
      expect(initialPixels, 0);

      final gesture = await tester.startGesture(const Offset(210, 600));
      await tester.pump(const Duration(milliseconds: 650));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(FixedMessageStack)).height,
          closeTo(headerHeight, 0.5),
        );
        expect(
          tester.getTopLeft(find.text('Row 0')).dy,
          closeTo(initialRow - (i + 1) * 10, 1.0),
        );
      }
      expect(_listScrollable(tester).position.pixels, closeTo(50, 1));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();

      // Slow reverse drag returns the content without jumps.
      expect(_listScrollable(tester).position.pixels, closeTo(50, 1));
      final reverse = await tester.startGesture(const Offset(210, 500));
      await tester.pump(const Duration(milliseconds: 650));
      for (var i = 0; i < 5; i++) {
        await reverse.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
        expect(
          tester.getTopLeft(find.text('Row 0')).dy,
          closeTo(initialRow - (50 - (i + 1) * 10), 1.0),
        );
      }
      await tester.pump(const Duration(milliseconds: 600));
      await reverse.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'collection header collapses messages while content tracks the finger 1:1',
    (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_collectionApp());
      await tester.pump();
      await tester.pump();

      final initialRow = tester.getTopLeft(find.text('Row 0')).dy;
      final gesture = await tester.startGesture(const Offset(210, 600));
      await tester.pump(const Duration(milliseconds: 650));
      for (var i = 0; i < 9; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
        expect(
          tester.getTopLeft(find.text('Row 0')).dy,
          closeTo(initialRow - (i + 1) * 10, 1.0),
        );
      }
      expect(_listScrollable(tester).position.pixels, closeTo(90, 1));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Messages stay clipped above the pinned header, never over content.
      expect(
        tester.getBottomLeft(find.byType(SystemMessageCard).last).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Header')).dy + 1),
      );
    },
  );

  testWidgets('slow horizontal swipe still switches the message deck', (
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
    expect(find.text('1/2'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Warning one')),
    );
    await tester.pump(const Duration(milliseconds: 650));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.textContaining('Second warning.'), findsOneWidget);
  });
}
