// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/paginated_list_view.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _list({int count = 23, Future<void> Function()? onRefresh}) {
  return PaginatedListView<int>(
    items: List<int>.generate(count, (i) => i),
    onRefresh: onRefresh ?? () async {},
    itemBuilder: (context, item) =>
        SizedBox(height: 36, child: Text('item-$item')),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows one page and moves to the next one', (tester) async {
    await _pump(tester, _list());

    expect(find.text('item-0'), findsOneWidget);
    expect(find.text('item-10'), findsNothing);
    expect(find.text('1-10 of 23'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    expect(find.text('item-0'), findsNothing);
    expect(find.text('item-10'), findsOneWidget);
    expect(find.text('11-20 of 23'), findsOneWidget);
  });

  testWidgets('changing the page size starts again at the first page', (
    tester,
  ) async {
    await _pump(tester, _list());

    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    expect(find.text('Items per page'), findsOneWidget);

    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();

    expect(find.text('1-5 of 23'), findsOneWidget);
    expect(find.text('item-5'), findsNothing);
    expect(find.text('item-4'), findsOneWidget);
  });

  testWidgets('clamps the page after the list shrinks', (tester) async {
    var count = 23;
    late StateSetter rebuild;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return _list(count: count);
        },
      ),
    );

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.text('21-23 of 23'), findsOneWidget);

    count = 4;
    rebuild(() {});
    await tester.pumpAndSettle();

    expect(find.text('item-0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pagination fits a 320 dp screen', (tester) async {
    await _pump(tester, _list(), size: const Size(320, 700));

    expect(find.text('1-10 of 23'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pulling down calls onRefresh', (tester) async {
    var refreshes = 0;
    await _pump(
      tester,
      _list(onRefresh: () async => refreshes++),
    );

    await tester.fling(find.byType(ListView), const Offset(0, 320), 1000);
    await tester.pumpAndSettle();

    expect(refreshes, 1);
  });
}
