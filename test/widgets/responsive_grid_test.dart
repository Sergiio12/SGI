// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/responsive_helper.dart';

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

}
