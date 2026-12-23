// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/data/data_screen.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';

Future<void> _pump(WidgetTester tester, Widget card) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: card),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('explains when there is no automatic backup yet', (tester) async {
    await _pump(
      tester,
      const BackupStatusCard(backups: [], loaded: true, failed: false),
    );

    expect(
      find.text(
        'No automatic backups yet. SGI creates one a day when you open the app.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows date, size and retention of the newest backup', (
    tester,
  ) async {
    await _pump(
      tester,
      BackupStatusCard(
        backups: [
          InternalBackup(
            path: '/backups/backup_2026-10-26.zip',
            modifiedAt: DateTime(2026, 10, 26, 8, 30),
            sizeBytes: 2048,
          ),
        ],
        loaded: true,
        failed: false,
        now: DateTime(2026, 10, 26, 10),
      ),
    );

    expect(find.text('Last backup: 26/10/2026 08:30 · 2.0 KB'), findsOneWidget);
    expect(find.text('1 of 7 backups kept'), findsOneWidget);
    expect(
      find.text(
        'The last backup is over 2 days old. It will be renewed the next time you open the app.',
      ),
      findsNothing,
    );
  });

  testWidgets('warns when the newest backup is stale', (tester) async {
    await _pump(
      tester,
      BackupStatusCard(
        backups: [
          InternalBackup(
            path: '/backups/backup_2026-10-20.zip',
            modifiedAt: DateTime(2026, 10, 20, 8),
            sizeBytes: 2048,
          ),
        ],
        loaded: true,
        failed: false,
        now: DateTime(2026, 10, 26, 10),
      ),
    );

    expect(
      find.text(
        'The last backup is over 2 days old. It will be renewed the next time you open the app.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows why an automatic backup did not finish', (tester) async {
    await _pump(
      tester,
      const BackupStatusCard(
        backups: [],
        loaded: true,
        failed: false,
        automaticFailed: true,
      ),
    );

    expect(
      find.textContaining('The last automatic backup did not finish'),
      findsOneWidget,
    );
  });

  testWidgets('does not claim a backup status it could not read', (
    tester,
  ) async {
    await _pump(
      tester,
      const BackupStatusCard(backups: [], loaded: true, failed: true),
    );

    expect(find.text('Could not read the backup status.'), findsOneWidget);
  });

  testWidgets('reminds when no portable backup has been exported yet', (
    tester,
  ) async {
    await _pump(
      tester,
      const BackupStatusCard(backups: [], loaded: true, failed: false),
    );

    expect(
      find.textContaining('you have not exported one yet'),
      findsOneWidget,
    );
  });

  testWidgets('shows the date of a recent portable backup', (tester) async {
    await _pump(
      tester,
      BackupStatusCard(
        backups: const [],
        loaded: true,
        failed: false,
        lastPortableBackupAt: DateTime(2026, 10, 26, 8),
        now: DateTime(2026, 10, 26, 10),
      ),
    );

    expect(
      find.text('Last portable backup: 26/10/2026 08:00'),
      findsOneWidget,
    );
  });

  testWidgets('warns when the portable backup is over 30 days old', (
    tester,
  ) async {
    await _pump(
      tester,
      BackupStatusCard(
        backups: const [],
        loaded: true,
        failed: false,
        lastPortableBackupAt: DateTime(2026, 9, 1, 8),
        now: DateTime(2026, 10, 26, 10),
      ),
    );

    expect(find.textContaining('over 30 days ago'), findsOneWidget);
    expect(
      find.textContaining('01/09/2026 08:00'),
      findsOneWidget,
    );
  });
}
