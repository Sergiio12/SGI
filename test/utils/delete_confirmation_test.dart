// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/utils/status_helpers.dart';

/// The confirmation dialog is shared by tasks, projects, notes, goals, diary
/// entries and transactions. Its wording used to name a goal ("Move goal to
/// trash?") in every one of those cases, so deleting a task asked about a goal.
void main() {
  Future<bool?> pumpAndConfirm(
    WidgetTester tester, {
    String? itemName,
    Locale locale = const Locale('en'),
    bool confirm = true,
    VoidCallback? inspect,
  }) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDeleteConfirmation(context, itemName: itemName);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The dialog is dismissed by the confirm/cancel tap below, so callers that
    // assert on its copy must inspect it while the route is still mounted.
    inspect?.call();

    final spanish = locale.languageCode == 'es';
    final confirmLabel = spanish ? 'Eliminar' : 'Delete';
    final cancelLabel = spanish ? 'Cancelar' : 'Cancel';
    await tester.tap(find.text(confirm ? confirmLabel : cancelLabel));
    await tester.pumpAndSettle();
    return result;
  }

  group('showDeleteConfirmation', () {
    testWidgets('names the item and never a specific entity type',
        (tester) async {
      await pumpAndConfirm(tester, itemName: 'Comprar pan', inspect: () {
        expect(find.textContaining('Comprar pan'), findsOneWidget);
        expect(find.textContaining('goal'), findsNothing);
        expect(find.text('Move to trash'), findsOneWidget);
      });
    });

    testWidgets('Spanish copy is entity neutral too', (tester) async {
      await pumpAndConfirm(
        tester,
        itemName: 'Comprar pan',
        locale: const Locale('es'),
        inspect: () {
          expect(find.textContaining('Comprar pan'), findsOneWidget);
          expect(find.textContaining('objetivo'), findsNothing);
          expect(find.text('Mover a papelera'), findsOneWidget);
        },
      );
    });

    testWidgets('without an item name it still explains the action',
        (tester) async {
      await pumpAndConfirm(tester, inspect: () {
        expect(find.textContaining('restore it from the trash'), findsOneWidget);
      });
    });

    testWidgets('returns true on confirm and false on cancel', (tester) async {
      expect(await pumpAndConfirm(tester, itemName: 'X'), isTrue);
      expect(await pumpAndConfirm(tester, itemName: 'X', confirm: false), isFalse);
    });
  });
}
