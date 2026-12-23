// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/widgets/contextual_relations_panel.dart';
import 'package:second_brain/widgets/expandable_detail_section.dart';

void main() {
  testWidgets('expandable detail section toggles its content', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        home: const Scaffold(
          body: ExpandableDetailSection(
            title: 'Details',
            icon: Icons.info_outline,
            children: [Text('Section body')],
          ),
        ),
      ),
    );
    expect(find.text('Section body'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Section body'), findsNothing);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Section body'), findsOneWidget);
  });

  testWidgets('relationship panel filters linked items and reports no results', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BrainTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: RelationshipPanel(
            title: 'Elementos vinculados',
            emptyLabel: 'Sin vínculos',
            sections: [
              RelationshipPanelSection(
                title: 'Tareas',
                icon: Icons.task_alt,
                color: Colors.blue,
                items: [
                  RelationshipPanelItem(
                    id: '1',
                    title: 'Revisar calendario',
                    icon: Icons.task_alt,
                    color: Colors.blue,
                  ),
                  RelationshipPanelItem(
                    id: '2',
                    title: 'Preparar informe',
                    icon: Icons.task_alt,
                    color: Colors.blue,
                  ),
                  RelationshipPanelItem(
                    id: '3',
                    title: 'Llamar al gestor',
                    icon: Icons.task_alt,
                    color: Colors.blue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Revisar calendario'), findsOneWidget);
    expect(find.text('Preparar informe'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'informe');
    await tester.pump();
    expect(find.text('Preparar informe'), findsOneWidget);
    expect(find.text('Revisar calendario'), findsNothing);

    await tester.enterText(find.byType(TextField), 'inexistente');
    await tester.pump();
    expect(find.text('Sin resultados'), findsOneWidget);
  });
}
