// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/utils/logging.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('logs can be queried and cleared by application zone', () async {
    final logger = AppLogger();
    final wasEnabled = logger.diagnosticsEnabled;
    logger.setDiagnosticsEnabled(true);
    await logger.clearLogs();

    logger.info(
      'Task saved',
      category: LogCategory.provider,
      zone: LogZone.tasks,
    );
    logger.warning(
      'Note save retried',
      category: LogCategory.provider,
      zone: LogZone.notes,
    );

    expect(logger.query(zone: LogZone.tasks), hasLength(1));
    expect(
      logger.query(zone: LogZone.tasks).single.toConsoleString(),
      contains('[TASKS]'),
    );
    await logger.clearLogs(zone: LogZone.tasks);
    expect(logger.query(zone: LogZone.tasks), isEmpty);
    expect(logger.query(zone: LogZone.notes), hasLength(1));

    await logger.clearLogs();
    logger.setDiagnosticsEnabled(wasEnabled);
  });

  test('log timestamps do not depend on initialized locale data', () {
    final previous = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previous);
    Intl.defaultLocale = 'es';

    final entry = LogEntry(
      timestamp: DateTime(2026, 12, 14, 9, 8, 7, 6),
      level: LogLevel.info,
      category: LogCategory.system,
      zone: LogZone.general,
      message: 'startup',
    );

    expect(entry.formattedTimestamp, '2026-12-14 09:08:07.006');
  });
}
