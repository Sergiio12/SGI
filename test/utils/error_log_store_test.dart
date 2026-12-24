// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/error_log_store.dart';
import 'package:second_brain/utils/logging.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await ErrorLogStore.instance.clear();
    await AppLogger().clearLogs();
  });

  tearDown(() async {
    await ErrorLogStore.instance.clear();
    await AppLogger().clearLogs();
  });

  test('a zone that mirrors its category is not printed twice', () async {
    final logger = AppLogger();
    logger.info(
      'Backup created',
      category: LogCategory.backup,
      zone: LogZone.backup,
    );

    final line = logger.query(zone: LogZone.backup).single.toConsoleString();
    expect(line, contains('[INFO] [BACKUP] Backup created'));
    expect(line.split('[BACKUP]').length - 1, 1);
  });

  test('a zone that differs from its category is still printed', () async {
    final logger = AppLogger();
    logger.info(
      'Task saved',
      category: LogCategory.provider,
      zone: LogZone.tasks,
    );

    final line = logger.query(zone: LogZone.tasks).single.toConsoleString();
    expect(line, contains('[PROVIDER] [TASKS] Task saved'));
  });

  test('debug, info and warning entries are never stored', () async {
    final logger = AppLogger();
    logger.debug('diagnostic detail');
    logger.info('routine progress');
    logger.warning('recoverable problem');
    await logger.flushPersistedErrors();

    expect(await logger.persistedErrors(), isEmpty);
    expect(await logger.logFileSize(), 0);
  });

  test('an error is kept in memory with the full failure context', () async {
    final logger = AppLogger();
    logger.info('Preparing the export', category: LogCategory.backup);
    logger.error(
      'Export failed while writing backup.zip',
      category: LogCategory.backup,
      zone: LogZone.backup,
      error: StateError('disk full'),
      stack: StackTrace.current,
    );
    await logger.flushPersistedErrors();

    final records = await logger.persistedErrors();
    expect(records, hasLength(1));

    final record = records.single;
    expect(record['level'], 'error');
    expect(record['category'], 'BACKUP');
    expect(record['zone'], 'backup');
    expect(record['message'], 'Export failed while writing backup.zip');
    expect(record['errorType'], 'StateError');
    expect(record['errorMessage'], contains('disk full'));
    expect(record['stack'], isNotEmpty);

    final origin = record['origin'] as Map<String, dynamic>;
    expect(origin['line'], isA<int>());
    expect(origin['file'], isNotEmpty);

    final context = record['context'] as Map<String, dynamic>;
    expect(context['app'], isA<Map<String, dynamic>>());
    expect(context['app']['buildMode'], isNotEmpty);
    expect(context['device'], isA<Map<String, dynamic>>());
    expect(context['device']['os'], isNotEmpty);
    expect(context['memory'], isA<Map<String, dynamic>>());

    final breadcrumbs = (context['breadcrumbs'] as List).cast<Map>();
    expect(breadcrumbs, hasLength(1));
    expect(breadcrumbs.single['message'], 'Preparing the export');

    expect(await logger.logFileSize(), greaterThan(0));
  });

  test('local absolute paths are removed before the record is kept', () async {
    final logger = AppLogger();
    logger.error(
      'Failed to read C:\\Users\\example\\Documents\\secret-note.txt',
      error: FileSystemException(
        'missing',
        'C:\\Users\\example\\Documents\\secret-note.txt',
      ),
      stack: StackTrace.current,
    );
    await logger.flushPersistedErrors();

    final record = (await logger.persistedErrors()).single;
    final stored = '${record['message']} ${record['errorMessage']}';
    expect(stored, isNot(contains('sergio')));
    expect(stored, contains('<local-path>'));
  });

  test(
    'API keys and bearer tokens are redacted before the record is kept',
    () async {
      final logger = AppLogger();
      logger.error(
        'ClientException: connection failed, '
        'uri=https://api.themoviedb.org/3/search/tv?api_key=SECRET&query=test'
        '&key=SECRET2&cx=SECRET3&token=SECRET4 '
        'Authorization: Bearer SECRET5',
        error: StateError('network down'),
        stack: StackTrace.current,
      );
      await logger.flushPersistedErrors();

      final record = (await logger.persistedErrors()).single;
      final stored = '${record['message']} ${record['errorMessage']}';
      for (final secret in [
        'SECRET',
        'SECRET2',
        'SECRET3',
        'SECRET4',
        'SECRET5',
      ]) {
        expect(stored, isNot(contains(secret)));
      }
      expect(stored, contains('api_key=<redacted>'));
      expect(stored, contains('query=<redacted>'));
      expect(stored, contains('Bearer <redacted>'));
    },
  );

  test(
    'an unexpected error keeps its reference and safety-net source',
    () async {
      final store = ErrorLogStore.instance;
      store.enqueue(
        ErrorLogRecord(
          timestamp: DateTime.now(),
          level: LogLevel.error.name,
          category: LogCategory.unhandled.name,
          zone: LogZone.general.name,
          message: 'Unexpected error E-0001 (zone, StateError)',
          errorType: 'StateError',
          errorMessage: 'bad state',
          stackTrace:
              '#0      BackupManager.restoreFromZip (package:second_brain/services/storage/backup/backup_manager.dart:320:22)\n'
              '#1      main.<anonymous closure> (file:///C:/Users/example/app/main.dart:12:3)\n',
          reference: 'E-0001',
          source: 'zone',
        ),
      );
      await store.flush();

      final record = (await store.readRecent()).single;
      expect(record['reference'], 'E-0001');
      expect(record['source'], 'zone');
      expect(record['errorType'], 'StateError');
      expect(record['id'], isNotEmpty);
      expect(record['epochMs'], isA<int>());

      // The reported origin is the app frame, and local paths never survive.
      final origin = record['origin'] as Map<String, dynamic>;
      expect(origin['member'], 'BackupManager.restoreFromZip');
      expect(
        origin['file'],
        'package:second_brain/services/storage/backup/backup_manager.dart',
      );
      expect(origin['line'], 320);
      expect(record['stack'], contains('<local-path>'));
      expect(record['stack'], isNot(contains('example')));
    },
  );

  test('redacts the whole home path when the user name has spaces', () {
    final windows = sanitizeLocalPaths(
      r'Crash at C:\Users\John Doe\AppData\Local\Temp\file.txt:12',
    );
    expect(windows, contains('<local-path>'));
    expect(windows, isNot(contains('Doe')));

    final mac = sanitizeLocalPaths('/Users/John Doe/Documents/file.txt:12');
    expect(mac, contains('<local-path>'));
    expect(mac, isNot(contains('Doe')));
  });
}
