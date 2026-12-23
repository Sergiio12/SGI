// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/dashboard_data.dart';
import 'package:second_brain/screen/dashboard/dashboard_stats_widget.dart';
import 'package:second_brain/utils/responsive_helper.dart';

// Card grids used to be `GridView.count(crossAxisCount: 2)` with a fixed
// `childAspectRatio`, which stretched the cards on tablets and clipped their
// text as soon as the font scale went up. These tests pin the replacement:
// the columns follow the available width, the row height follows the font
// scale, and nothing overflows at the sizes the app runs on.

const List<Size> _phoneSizes = [
  Size(320, 640), // small phone
  Size(360, 740), // most common Android phone
  Size(411, 866), // Pixel
];

Widget _app({
  required Widget child,
  required double textScale,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    theme: BrainTheme.darkTheme,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, appChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: appChild!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required Size size,
  double textScale = 1.0,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_app(
    child: child,
    textScale: textScale,
    locale: locale,
  ));
  await tester.pumpAndSettle();
}

// Bounding boxes of the four stat cards, in layout order.
List<Rect> _cardRects(WidgetTester tester) => tester
    .widgetList(find.byType(Card))
    .map((card) => tester.getRect(find.byWidget(card)))
    .toList();

void main() {
  group('ResponsiveHelper.cardGridDelegate', () {
    testWidgets('keeps the requested max cell width', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox();
        }),
      ));

      final delegate = ResponsiveHelper.cardGridDelegate(
        context,
        baseCellHeight: 188,
        maxCellWidth: 260,
        mainAxisSpacing: 10,
        crossAxisSpacing: 8,
      );

      expect(delegate.maxCrossAxisExtent, 260);
      expect(delegate.mainAxisSpacing, 10);
      expect(delegate.crossAxisSpacing, 8);
      expect(delegate.mainAxisExtent, 188);
    });

    testWidgets('grows the row height with the font scale', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox();
        }),
      ));

      expect(ResponsiveHelper.textScaleFactor(context), closeTo(1.5, 0.001));
      expect(ResponsiveHelper.cardCellHeight(context, 200), closeTo(300, 0.001));
    });

    testWidgets('falls back to 1.0 when the platform reports no scaling',
        (tester) async {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox();
        }),
      ));

      expect(ResponsiveHelper.textScaleFactor(context), 1.0);
      expect(ResponsiveHelper.cardCellHeight(context, 162), 162);
    });
  });

  group('DashboardStatsGrid', () {
    testWidgets('uses two columns and all the content fits on small phones',
        (tester) async {
      for (final size in _phoneSizes) {
        await _pump(
          tester,
          DashboardStatsGrid(data: DashboardData.empty()),
          size: size,
        );

        expect(tester.takeException(), isNull, reason: 'size $size');

        final rects = _cardRects(tester);
        expect(rects, hasLength(4), reason: 'size $size');
        // Two per row: the first two cards share a row.
        expect(rects[0].top, rects[1].top, reason: 'size $size');
        expect(rects[2].top, greaterThan(rects[0].top), reason: 'size $size');
      }
    });

    testWidgets('adds columns instead of stretching the cards on tablets',
        (tester) async {
      await _pump(
        tester,
        DashboardStatsGrid(data: DashboardData.empty()),
        size: const Size(800, 1280),
      );

      expect(tester.takeException(), isNull);
      final rects = _cardRects(tester);
      // 800 dp wide: the four cards fit in a single row, none of them wider
      // than the 250 dp cap allows.
      expect(rects.map((r) => r.top).toSet(), hasLength(1));
      expect(rects.first.width, lessThanOrEqualTo(250));
    });

    testWidgets('survives the largest font scales without overflowing',
        (tester) async {
      for (final scale in [1.3, 1.5, 2.0]) {
        await _pump(
          tester,
          DashboardStatsGrid(data: DashboardData.empty()),
          size: const Size(360, 740),
          textScale: scale,
        );

        expect(tester.takeException(), isNull, reason: 'text scale $scale');

        // The row grows with the text instead of clipping it: the delegate
        // height scales and the rendered card keeps up with it (Card adds an
        // 8 dp default margin on top of that).
        final context = tester.element(find.byType(DashboardStatsGrid));
        final cellHeight = ResponsiveHelper.cardCellHeight(context, 188);
        expect(cellHeight, closeTo(188 * scale, 0.001),
            reason: 'text scale $scale');
        expect(_cardRects(tester).first.height, greaterThan(cellHeight - 12),
            reason: 'text scale $scale');
      }
    });

    testWidgets('renders the localized card titles in Spanish', (tester) async {
      await _pump(
        tester,
        DashboardStatsGrid(data: DashboardData.empty()),
        size: const Size(360, 740),
        locale: const Locale('es'),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Tareas'), findsOneWidget);
      expect(find.text('Proyectos'), findsOneWidget);
    });
  });
}
