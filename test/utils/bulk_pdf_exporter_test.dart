// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/utils/bulk_pdf_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('builds a multi-page PDF for the selected tasks', (tester) async {
    await initializeDateFormatting();
    Intl.defaultLocale = 'es';
    final now = DateTime(2026, 10, 28, 12);
    final tasks = [
      Task(
        id: '1',
        title: 'Primera tarea',
        description: 'Descripción de la primera tarea.',
        priority: TaskPriority.high,
        status: TaskStatus.pending,
        dueDate: DateTime(2026, 10, 30),
        tags: const ['trabajo'],
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: '2',
        title: 'Segunda tarea',
        priority: TaskPriority.low,
        status: TaskStatus.completed,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final document = await BulkPdfExporter.buildTasksDocument(tasks);
    final bytes = await document.save();

    expect(bytes.length, greaterThan(1000));
  });
}
