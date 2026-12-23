// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/selection_header.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required int count,
    VoidCallback? onAction,
    VoidCallback? onSelectAll,
    bool allSelected = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SelectionScaffold(
            count: count,
            onClear: () {},
            onSelectAll: onSelectAll,
            allSelected: allSelected,
            actions: [
              SelectionAction(
                icon: Icons.delete_outline,
                label: 'Eliminar',
                onPressed: onAction ?? () {},
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows with a single selected item', (tester) async {
    await pump(tester, count: 1);
    expect(find.text('1 seleccionado'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
  });

  testWidgets('shows the count and runs a batch action', (tester) async {
    var deleted = false;
    await pump(tester, count: 2, onAction: () => deleted = true);

    expect(find.text('2 seleccionados'), findsOneWidget);
    await tester.tap(find.text('Eliminar'));
    expect(deleted, isTrue);
  });

  testWidgets('select all lives inside the floating panel', (tester) async {
    var selectedAll = false;
    await pump(tester, count: 1, onSelectAll: () => selectedAll = true);

    final header = find.byType(SelectionHeader);
    expect(header, findsOneWidget);
    final selectAll = find.descendant(
      of: header,
      matching: find.text('Seleccionar todo'),
    );
    expect(selectAll, findsOneWidget);

    await tester.tap(selectAll);
    expect(selectedAll, isTrue);

    await pump(tester, count: 2, allSelected: true, onSelectAll: () {});
    expect(find.text('Deseleccionar'), findsOneWidget);
  });

  testWidgets('keeps every batch action visible at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var deleted = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SelectionScaffold(
            count: 2,
            onClear: () {},
            onSelectAll: () {},
            actions: [
              SelectionAction(
                icon: Icons.picture_as_pdf_outlined,
                label: 'Compartir PDF',
                onPressed: () {},
              ),
              SelectionAction(
                icon: Icons.table_view_outlined,
                label: 'Exportar a Excel',
                onPressed: () {},
              ),
              SelectionAction(
                icon: Icons.delete_outline,
                label: 'Eliminar',
                onPressed: () => deleted = true,
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seleccionar todo'), findsOneWidget);
    for (final label in ['Compartir PDF', 'Exportar a Excel', 'Eliminar']) {
      final rect = tester.getRect(find.text(label));
      expect(rect.left, greaterThanOrEqualTo(0), reason: label);
      expect(rect.right, lessThanOrEqualTo(430), reason: label);
    }
    await tester.tap(find.text('Eliminar'));
    expect(deleted, isTrue);
  });

  testWidgets(
    'renders regular and destructive actions cleanly across phone widths',
    (tester) async {
      addTearDown(tester.view.reset);
      var deleted = false;
      for (final width in [320.0, 360.0, 390.0]) {
        tester.view.physicalSize = Size(width * 2, 700 * 2);
        tester.view.devicePixelRatio = 2;
        final colors = BrainColors.dark();
        await tester.pumpWidget(
          MaterialApp(
            theme: BrainTheme.darkTheme,
            locale: const Locale('es'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SelectionScaffold(
                count: 1,
                allSelected: true,
                onClear: () {},
                onSelectAll: () {},
                actions: [
                  SelectionAction(
                    icon: Icons.check_circle_outline,
                    label: 'Completar',
                    color: colors.green,
                    onPressed: () {},
                  ),
                  SelectionAction(
                    icon: Icons.picture_as_pdf_outlined,
                    label: 'Compartir PDF',
                    onPressed: () {},
                  ),
                  SelectionAction(
                    icon: Icons.table_view_outlined,
                    label: 'Exportar Excel',
                    color: colors.green,
                    onPressed: () {},
                  ),
                  SelectionAction(
                    icon: Icons.delete_outline,
                    label: 'Eliminar',
                    color: colors.red,
                    onPressed: () => deleted = true,
                  ),
                ],
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'width $width');
        for (final label in [
          '1 seleccionado',
          'Deseleccionar',
          'Completar',
          'Compartir PDF',
          'Exportar Excel',
          'Eliminar',
        ]) {
          final rect = tester.getRect(find.text(label));
          expect(
            rect.left,
            greaterThanOrEqualTo(0),
            reason: '$label at $width',
          );
          expect(
            rect.right,
            lessThanOrEqualTo(width),
            reason: '$label at $width',
          );
        }
        final primary = tester.widget<Text>(find.text('Completar'));
        expect(primary.style?.color, colors.readableText(colors.green));
        final destructive = tester.widget<Text>(find.text('Eliminar'));
        expect(destructive.style?.color, colors.readableText(colors.red));
      }
      await tester.tap(find.text('Eliminar'));
      expect(deleted, isTrue);
    },
  );

  testWidgets('semantic action labels use a readable text colour', (
    tester,
  ) async {
    final colors = BrainColors.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.lightTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SelectionScaffold(
            count: 1,
            onClear: () {},
            actions: [
              SelectionAction(
                icon: Icons.delete_outline,
                label: 'Eliminar',
                color: colors.red,
                onPressed: () {},
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final label = tester.widget<Text>(find.text('Eliminar'));
    expect(label.style?.color, colors.readableText(colors.red));
    expect(label.style?.color, isNot(colors.red));
  });

  testWidgets('reserves only a small gap below the measured header', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SelectionScaffold(
            count: 1,
            onClear: () {},
            actions: [
              SelectionAction(
                icon: Icons.delete_outline,
                label: 'Eliminar',
                onPressed: () {},
              ),
            ],
            child: const SizedBox.expand(key: ValueKey('content')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final headerBottom = tester.getBottomLeft(find.byType(SelectionHeader)).dy;
    final contentTop = tester
        .getTopLeft(find.byKey(const ValueKey('content')))
        .dy;
    expect(contentTop - headerBottom, closeTo(10, 1.5));
  });
}
