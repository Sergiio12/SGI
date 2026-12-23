// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/widgets/file_viewer.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  testWidgets('secure text viewer decrypts only when the route is open', (
    tester,
  ) async {
    final storage = MockStorageService();
    final path = await storage.saveAttachment(
      'note.txt',
      utf8.encode('hello from the encrypted store'),
    );

    await tester.pumpWidget(
      Provider<IStorageService>.value(
        value: storage,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FileViewer.secure(storage, path, 30, fileName: 'note.txt'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('hello from the encrypted store'), findsOneWidget);
  });
}
