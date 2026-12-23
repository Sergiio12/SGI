// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
//
// Writes one sample of every exported report to `screenshots/reports/` so the
// PDF layout can be reviewed without opening the app. This file lives outside
// `test/` because it produces artefacts and only needs to run when the report
// chrome changes.
//
// Run with:
//   flutter test tool/reports/render_reports_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/diary_entry.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/services/diary_export_service.dart';
import 'package:second_brain/utils/bulk_pdf_exporter.dart';
import 'package:second_brain/utils/single_item_pdf_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render every report', (tester) async {
    await initializeDateFormatting();
    final outDir = Directory('screenshots/reports')
      ..createSync(recursive: true);
    await tester.runAsync(() async {
      final createdAt = DateTime(2026, 9, 12, 9, 15);
      final updatedAt = DateTime(2026, 10, 27, 18, 40);

      for (final locale in const [Locale('es'), Locale('en')]) {
        Intl.defaultLocale = locale.languageCode;
        final l10n = lookupAppLocalizations(locale);
        final suffix = locale.languageCode;

        final task = Task(
          id: 'task-1',
          title: 'Cerrar la propuesta del nuevo panel de analítica',
          description:
              'Revisar el alcance con el equipo de producto, validar las cifras '
              'con finanzas y dejar una versión lista para enviar al cliente. '
              'Incluye una nota sobre el calendario de implantación y los riesgos '
              'detectados en la migración de datos.',
          priority: TaskPriority.high,
          status: TaskStatus.inProgress,
          dueDate: DateTime(2026, 10, 30, 17),
          estimatedHours: 6,
          actualHours: 3.5,
          projectId: 'project-1',
          subtasks: const [
            SubTask(
              id: 's1',
              title: 'Revisar el alcance con producto',
              isDone: true,
            ),
            SubTask(
              id: 's2',
              title: 'Validar cifras con finanzas',
              isDone: true,
            ),
            SubTask(id: 's3', title: 'Preparar la versión para el cliente'),
            SubTask(id: 's4', title: 'Enviar y registrar el seguimiento'),
          ],
          tags: const ['trabajo', 'cliente', 'prioridad'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final secondTask = Task(
          id: 'task-2',
          title: 'Preparar el informe mensual',
          description:
              'Reunir los datos de cierre, revisar las desviaciones y dejar el '
              'borrador listo para dirección.',
          priority: TaskPriority.medium,
          status: TaskStatus.pending,
          dueDate: DateTime(2026, 11, 3),
          estimatedHours: 2,
          tags: const ['informe', 'mensual'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final thirdTask = Task(
          id: 'task-3',
          title: 'Archivar las facturas del trimestre',
          priority: TaskPriority.low,
          status: TaskStatus.completed,
          estimatedHours: 1,
          actualHours: 0.5,
          tags: const ['administración'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final project = Project(
          id: 'project-1',
          title: 'Nuevo panel de analítica',
          description:
              'Un panel único para seguir el pulso del negocio sin exportar hojas '
              'de cálculo. La primera fase cubre ingresos, tareas y objetivos; la '
              'segunda añadirá cohortes y comparativas por periodo.',
          status: ProjectStatus.active,
          startDate: DateTime(2026, 9, 1),
          deadline: DateTime(2026, 12, 15),
          priority: TaskPriority.urgent,
          objective:
              'Reducir a la mitad el tiempo que el equipo dedica a preparar el '
              'informe mensual y dar visibilidad en tiempo real a dirección.',
          areas: const ['Producto', 'Datos', 'Operaciones'],
          tags: const ['producto', 'analítica'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final goal = Goal(
          id: 'goal-1',
          title: 'Publicar el panel de analítica en producción',
          description:
              'Llegar a la versión 1.0 con las métricas principales validadas y '
              'un plan de adopción para los equipos de dirección y ventas.',
          horizon: GoalHorizon.quarterly,
          metricLabel: 'Hitos completados',
          targetValue: 12,
          currentValue: 8,
          tags: const ['producto', 'trimestre'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final longNote = List.generate(
          6,
          (index) =>
              'Bloque ${index + 1}. La migración avanza según lo previsto, pero '
              'conviene documentar las decisiones tomadas durante la semana para '
              'que cualquier persona del equipo pueda retomarlas sin contexto '
              'adicional. Este párrafo también sirve para comprobar que el '
              'contenido largo fluye entre páginas sin recortarse.',
        ).join('\n\n');
        final note = Note(
          id: 'note-1',
          title: 'Decisiones de la migración',
          content: '$longNote\n\nPendiente: revisar los permisos del panel.',
          notebook: 'Producto',
          attachments: [
            NoteAttachment(
              id: 'a1',
              fileName: 'plan-migracion.pdf',
              path: '/tmp/plan-migracion.pdf',
              size: 248_000,
            ),
            NoteAttachment(
              id: 'a2',
              fileName: 'captura-panel.png',
              path: '/tmp/captura-panel.png',
              size: 1_340_000,
            ),
          ],
          isPinned: true,
          tags: const ['migración', 'producto'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final transaction = FinanceTransaction(
          id: 'tx-1',
          amount: 1480.75,
          type: TransactionType.expense,
          category: 'Equipamiento',
          description: 'Monitor y soporte para el puesto de trabajo',
          date: DateTime(2026, 10, 24, 12, 30),
          notes: 'Factura adjunta en el correo del proveedor.',
          tags: const ['oficina', 'equipamiento'],
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final diaryEntries = [
          for (var i = 0; i < 3; i++)
            DiaryEntry(
              id: 'diary-$i',
              title: switch (i) {
                0 => 'Un día de avances tranquilos',
                1 => 'Revisión con el equipo',
                _ => 'Cierre de semana',
              },
              content: jsonEncode([
                {
                  'insert':
                      'Hoy he avanzado con el panel y he reservado un rato para '
                      'revisar lo aprendido. La conversación con el equipo ha '
                      'dejado tres decisiones claras y una lista corta de '
                      'pendientes para la próxima semana.\n\n'
                      'También quiero recordar que el descanso forma parte del '
                      'trabajo: parar a tiempo hizo que la tarde rindiera más.\n',
                },
              ]),
              date: DateTime(2026, 10, 24 + i, 20, 15),
              mood: switch (i) {
                0 => 'Bien',
                1 => 'Motivado',
                _ => 'Tranquilo',
              },
              rating: 4 + (i == 2 ? 1 : 0),
              isPinned: i == 1,
              tags: const ['trabajo', 'reflexión'],
              createdAt: createdAt,
              updatedAt: updatedAt,
            ),
        ];

        final documents = <String, Future<void> Function()>{
          'task': () async => _write(
            outDir,
            'task-$suffix.pdf',
            await (await SingleItemPdfExporter.buildTaskDocument(
              task,
              l10n,
            )).save(),
          ),
          'project': () async => _write(
            outDir,
            'project-$suffix.pdf',
            await (await SingleItemPdfExporter.buildProjectDocument(
              project,
              l10n,
            )).save(),
          ),
          'goal': () async => _write(
            outDir,
            'goal-$suffix.pdf',
            await (await SingleItemPdfExporter.buildGoalDocument(
              goal,
              l10n,
            )).save(),
          ),
          'note': () async => _write(
            outDir,
            'note-$suffix.pdf',
            await (await SingleItemPdfExporter.buildNoteDocument(
              note,
              l10n,
            )).save(),
          ),
          'transaction': () async => _write(
            outDir,
            'transaction-$suffix.pdf',
            await (await SingleItemPdfExporter.buildTransactionDocument(
              transaction,
              l10n,
            )).save(),
          ),
          'diary': () async => _write(
            outDir,
            'diary-$suffix.pdf',
            await (await DiaryExportService().buildPdfDocument(
              diaryEntries,
              l10n,
            )).save(),
          ),
          'bulk': () async => _write(
            outDir,
            'bulk-tasks-$suffix.pdf',
            await (await BulkPdfExporter.buildTasksDocument([
              task,
              secondTask,
              thirdTask,
            ])).save(),
          ),
        };

        for (final render in documents.values) {
          await render();
        }
      }
    });

    final files = outDir.listSync().whereType<File>().toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(file.lengthSync(), greaterThan(1000), reason: file.path);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}

Future<void> _write(Directory dir, String name, List<int> bytes) async {
  await File('${dir.path}/$name').writeAsBytes(bytes);
}
