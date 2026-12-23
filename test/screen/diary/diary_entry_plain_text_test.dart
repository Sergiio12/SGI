// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/diary_provider.dart';
import 'package:second_brain/screen/diary/diary_entry_screen.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';

import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('a plain-text diary entry keeps its body when saved', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MockStorageService();
    final diary = DiaryProvider(storage: storage);
    await diary.loadEntries();
    addTearDown(diary.dispose);

    final entry = (await diary.addEntry(
      title: 'Legacy entry',
      content: 'Una entrada antigua',
      date: DateTime.now(),
    )).unwrap();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IStorageService>.value(value: storage),
          ChangeNotifierProvider<DiaryProvider>.value(value: diary),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: [
            ...AppLocalizations.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: DiaryEntryScreen(entryId: entry.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Legacy edited');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(FloatingActionButton));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    final saved = diary.getEntryById(entry.id)!;
    expect(saved.title, 'Legacy edited');
    expect(saved.content, contains('Una entrada antigua'));
  });
}
