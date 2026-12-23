// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/global_exception_manager.dart';
import 'package:second_brain/utils/file_log_sink.dart';
import 'package:second_brain/utils/logging.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  Future<String> readFile() =>
      File('${tempDir.path}/${FileLogSink.fileName}').readAsString();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_file_log_test');
    FileLogSink.instance.overrideDirectoryForTesting(tempDir);
    await FileLogSink.instance.clear();
    await FileLogSink.instance.initialize(enabled: true);
    await FileLogSink.instance.flush();
    FileLogSink.maxFileSizeBytes = 2 * 1024 * 1024;
  });

  tearDown(() async {
    await FileLogSink.instance.flush();
    await FileLogSink.instance.clear();
    await FileLogSink.instance.initialize(enabled: false);
    FileLogSink.instance.resetDirectoryOverride();
    FileLogSink.maxFileSizeBytes = 2 * 1024 * 1024;
    await AppLogger().clearLogs();
    GlobalExceptionManager.instance.clearHistory();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {
      // A locked temporary directory must not fail the next test.
    }
  });

  test('every accepted log line lands in the readable file', () async {
    final logger = AppLogger();
    logger.info(
      'Task created',
      category: LogCategory.provider,
      zone: LogZone.tasks,
    );
    logger.error(
      'Export failed while writing backup.zip',
      category: LogCategory.backup,
      error: StateError('disk full'),
      stack: StackTrace.current,
    );
    await logger.flushPersistedErrors();

    final content = await readFile();
    expect(content, contains('=== SGI log session started'));
    expect(content, contains('[INFO] [PROVIDER] [TASKS] Task created'));
    expect(content, contains('Export failed while writing backup.zip'));
    expect(content, contains('Error: Bad state: disk full'));
    expect(content, contains('Stack:'));
    // The trail that led to the failure is part of the readable record.
    expect(content, contains('Breadcrumbs:'));
    expect(content, contains('Task created'));
  });

  test('a disabled sink keeps the file untouched', () async {
    await FileLogSink.instance.initialize(enabled: false);
    await FileLogSink.instance.clear();

    AppLogger().info('must not be written');
    AppLogger().error('must not be written either');
    await AppLogger().flushPersistedErrors();

    expect(await FileLogSink.instance.path(), isNull);
    expect(await FileLogSink.instance.readContent(), isEmpty);
  });

  test('local paths never reach the file', () async {
    AppLogger().error(
      'Failed to read C:\\Users\\example\\Documents\\secret-note.txt',
      error: FileSystemException(
        'missing',
        'C:\\Users\\example\\Documents\\secret-note.txt',
      ),
      stack: StackTrace.current,
    );
    await AppLogger().flushPersistedErrors();

    final content = await readFile();
    expect(content, isNot(contains('sergio')));
    expect(content, contains('<local-path>'));
  });

  test('the file rotates and old rotations are trimmed', () async {
    FileLogSink.maxFileSizeBytes = 4096;
    for (var i = 0; i < 400; i++) {
      FileLogSink.instance.append('line $i ${'x' * 100}');
    }
    await FileLogSink.instance.flush();

    final files = await FileLogSink.instance.listFiles();
    final rotated =
        files.where((name) => name.startsWith('app_')).toList();
    expect(files, contains(FileLogSink.fileName));
    expect(rotated, isNotEmpty);
    expect(rotated.length, lessThanOrEqualTo(FileLogSink.maxRotatedFiles));

    final activeSize =
        await File('${tempDir.path}/${FileLogSink.fileName}').length();
    expect(activeSize, lessThanOrEqualTo(FileLogSink.maxFileSizeBytes + 256));
  });

  test('the global safety net writes its detail to the readable file',
      () async {
    final report = GlobalExceptionManager.instance.record(
      StateError('broken provider'),
      StackTrace.current,
      source: GlobalErrorSource.zone,
    );
    await AppLogger().flushPersistedErrors();

    final content = await readFile();
    expect(content, contains(report.id));
    expect(content, contains('[UNHANDLED]'));
    expect(content, contains('Error: Bad state: broken provider'));
    expect(content, contains('Stack:'));
  });
}
