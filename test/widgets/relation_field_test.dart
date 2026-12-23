// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/relation_field.dart';

Widget _app(Widget child) {
  return MaterialApp(
    locale: const Locale('es'),
    theme: BrainTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('the relation field keeps a large touch target', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      _app(
        RelationField(
          icon: Icons.folder_outlined,
          label: 'Proyecto',
          value: 'Sin proyecto',
          onTap: () => tapped++,
        ),
      ),
    );

    expect(find.text('Proyecto'), findsOneWidget);
    expect(find.text('Sin proyecto'), findsOneWidget);
    expect(
      tester.getSize(find.byType(RelationField)).height,
      greaterThanOrEqualTo(62),
    );

    await tester.tap(find.byType(RelationField));
    expect(tapped, 1);
  });

  testWidgets('a selected tag can be removed from its chip', (tester) async {
    var removed = 0;
    await tester.pumpWidget(
      _app(
        RelationTagChip(
          label: 'Salud',
          color: Colors.green,
          onRemove: () => removed++,
        ),
      ),
    );

    await tester.tap(find.text('Salud'));
    expect(removed, 1);
  });
}
