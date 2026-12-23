// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/book.dart';
import 'package:second_brain/screen/books/book_form_sheet.dart';

Book _book() => Book(
      id: 'book-1',
      title: 'Cien años de soledad',
      author: 'Gabriel García Márquez',
      pageCount: 480,
      currentPage: 120,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  Future<BookFormResult?> showSheet(
    WidgetTester tester, {
    Book? item,
  }) async {
    BookFormResult? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await BookFormSheet.show(context, item: item);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('registers a book by hand without a catalogue entry',
      (tester) async {
    await showSheet(tester);

    // The title is typed in the search field and registered without a match.
    await tester.enterText(find.byType(TextField).first, 'El nombre de la rosa');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('El nombre de la rosa').last);
    await tester.pumpAndSettle();

    expect(find.text('El nombre de la rosa'), findsWidgets);
  });

  testWidgets('keeps the page count and the current page of the book',
      (tester) async {
    await showSheet(tester, item: _book());
    await tester.pumpAndSettle();

    // The form opens with the values of the book.
    expect(find.text('480'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
  });
}
