// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/screen/tasks/widgets/task_tag_manager_sheet.dart';
import 'package:second_brain/widgets/note_editor/modals/tag_manager_picker_modal.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  testWidgets('tag pickers survive closing their sheets and dialogs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();
    await tags.addTag(name: 'Uno', colorValue: 0xFF3B82F6);
    addTearDown(tags.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<TagsProvider>.value(
        value: tags,
        child: MaterialApp(
          theme: BrainTheme.darkTheme,
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () =>
                        showTagManagerPickerModal(context, const <String>{}),
                    child: const Text('open picker'),
                  ),
                  ElevatedButton(
                    onPressed: () => showTagManagerSheet(
                      context,
                      selectedTags: const <String>[],
                      onTagsChanged: (_) {},
                    ),
                    child: const Text('open sheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open picker'));
    await tester.pumpAndSettle();
    expect(find.text('Etiquetas'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Editar').first);
    await tester.pumpAndSettle();
    expect(find.text('Editar etiqueta'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Etiquetas'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Etiquetas'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Etiquetas'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
