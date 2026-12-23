// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/utils/quick_capture_parser.dart';

void main() {
  // Thursday 15 October 2026, 10:00. Fixed so weekday maths is readable.
  final now = DateTime(2026, 10, 15, 10, 0);

  QuickCaptureDraft parse(String input, {String dateFormat = 'dayFirst'}) =>
      QuickCaptureParser.parse(input, now: now, dateFormat: dateFormat);

  group('plain titles', () {
    test('keeps text untouched when there is no metadata', () {
      final draft = parse('Comprar leche');
      expect(draft.title, 'Comprar leche');
      expect(draft.isPlainTitle, isTrue);
      expect(draft.dueDate, isNull);
    });

    test('rejects an empty title', () {
      expect(() => parse('   '), throwsA(isA<EmptyQuickCaptureException>()));
    });

    test('rejects a line that only contains metadata', () {
      expect(
        () => parse('mañana #casa !alta'),
        throwsA(isA<EmptyQuickCaptureException>()),
      );
    });

    test('does not invent a date from numbers', () {
      final draft = parse('Comprar 2 kilos de patatas');
      expect(draft.title, 'Comprar 2 kilos de patatas');
      expect(draft.dueDate, isNull);
    });

    test('does not treat a duration as a time', () {
      final draft = parse('Estudiar 2 horas');
      expect(draft.dueDate, isNull);
      expect(draft.title, 'Estudiar 2 horas');
    });
  });

  group('dates', () {
    test('hoy', () {
      final draft = parse('Llamar al gestor hoy');
      expect(draft.title, 'Llamar al gestor');
      expect(draft.dueDate, DateTime(2026, 10, 15, 9));
      expect(draft.hasExplicitTime, isFalse);
    });

    test('mañana', () {
      final draft = parse('Enviar informe mañana');
      expect(draft.title, 'Enviar informe');
      expect(draft.dueDate, DateTime(2026, 10, 16, 9));
    });

    test('pasado mañana wins over mañana', () {
      final draft = parse('Pagar la luz pasado mañana');
      expect(draft.title, 'Pagar la luz');
      expect(draft.dueDate, DateTime(2026, 10, 17, 9));
    });

    test('tomorrow in English', () {
      final draft = parse('Buy milk tomorrow');
      expect(draft.title, 'Buy milk');
      expect(draft.dueDate, DateTime(2026, 10, 16, 9));
    });

    test('weekday names resolve to the next occurrence', () {
      final draft = parse('Revisar el viernes');
      expect(draft.title, 'Revisar');
      expect(draft.dueDate, DateTime(2026, 10, 16, 9));
    });

    test('naming today means next week', () {
      // 15 October 2026 is a Thursday; "jueves" must be the 22nd.
      final draft = parse('Llamar el jueves');
      expect(draft.dueDate, DateTime(2026, 10, 22, 9));
    });

    test('next friday in English with an explicit prefix', () {
      final draft = parse('Call next friday');
      expect(draft.title, 'Call');
      expect(draft.dueDate, DateTime(2026, 10, 16, 9));
    });

    test('en N días', () {
      final draft = parse('Revisar el informe en 3 días');
      expect(draft.title, 'Revisar el informe');
      expect(draft.dueDate, DateTime(2026, 10, 18, 9));
    });

    test('in N days', () {
      final draft = parse('Review report in 2 days');
      expect(draft.title, 'Review report');
      expect(draft.dueDate, DateTime(2026, 10, 17, 9));
    });

    test('numeric date keeps the current year when still ahead', () {
      final draft = parse('Cumpleaños 20/12');
      expect(draft.title, 'Cumpleaños');
      expect(draft.dueDate, DateTime(2026, 12, 20, 9));
    });

    test('numeric date already passed rolls to next year', () {
      final draft = parse('Cumpleaños 02/01');
      expect(draft.dueDate, DateTime(2027, 1, 2, 9));
    });

    test('numeric date follows the month-first preference', () {
      final draft = parse('Cumpleaños 12/20', dateFormat: 'monthFirst');
      expect(draft.title, 'Cumpleaños');
      expect(draft.dueDate, DateTime(2026, 12, 20, 9));
    });

    test('impossible numeric dates stay in the title', () {
      final draft = parse('Cumpleaños 31/02');
      expect(draft.title, 'Cumpleaños 31/02');
      expect(draft.dueDate, isNull);
    });

    test('ISO date', () {
      final draft = parse('Entrega 2026-11-03');
      expect(draft.title, 'Entrega');
      expect(draft.dueDate, DateTime(2026, 11, 3, 9));
    });

    test('day and month in words', () {
      final draft = parse('Entrega 3 de noviembre');
      expect(draft.title, 'Entrega');
      expect(draft.dueDate, DateTime(2026, 11, 3, 9));
    });
  });

  group('times', () {
    test('a las with minutes', () {
      final draft = parse('Llamar a las 18:30');
      expect(draft.title, 'Llamar');
      expect(draft.dueDate, DateTime(2026, 10, 15, 18, 30));
      expect(draft.hasExplicitTime, isTrue);
    });

    test('a las with pm', () {
      final draft = parse('Cena a las 8 pm');
      expect(draft.dueDate, DateTime(2026, 10, 15, 20));
    });

    test('bare hour with h suffix', () {
      final draft = parse('Gimnasio 7h');
      expect(draft.title, 'Gimnasio');
      // It is already 10:00, so "7h" can only mean tomorrow morning.
      expect(draft.dueDate, DateTime(2026, 10, 16, 7));
    });

    test('compact hour and minutes with h suffix', () {
      final draft = parse('Llamar 18h30');
      expect(draft.title, 'Llamar');
      expect(draft.dueDate, DateTime(2026, 10, 15, 18, 30));
      expect(draft.hasExplicitTime, isTrue);
    });

    test('a time already past today moves to tomorrow', () {
      final draft = parse('Despertar a las 6:30');
      expect(draft.dueDate, DateTime(2026, 10, 16, 6, 30));
    });

    test('date and time combine', () {
      final draft = parse('Reunión mañana a las 16:45');
      expect(draft.title, 'Reunión');
      expect(draft.dueDate, DateTime(2026, 10, 16, 16, 45));
      expect(draft.hasExplicitTime, isTrue);
    });
  });

  group('priority', () {
    test('named priority', () {
      final draft = parse('Pagar factura !alta');
      expect(draft.title, 'Pagar factura');
      expect(draft.priority, TaskPriority.high);
    });

    test('english priority', () {
      final draft = parse('Fix the leak !urgent');
      expect(draft.priority, TaskPriority.urgent);
    });

    test('shorthand double bang is urgent', () {
      final draft = parse('Apagar el fuego !!');
      expect(draft.title, 'Apagar el fuego');
      expect(draft.priority, TaskPriority.urgent);
    });

    test('unknown priority word stays in the title', () {
      final draft = parse('Revisar !urgentisimo');
      expect(draft.priority, isNull);
      expect(draft.title, 'Revisar !urgentisimo');
    });
  });

  group('tags and projects', () {
    test('extracts tags without the hash', () {
      final draft = parse('Comprar leche #casa #compra');
      expect(draft.title, 'Comprar leche');
      expect(draft.tags, ['casa', 'compra']);
    });

    test('deduplicates tags case-insensitively', () {
      final draft = parse('Comprar leche #Casa #casa');
      expect(draft.tags, ['Casa']);
    });

    test('keeps a hash inside a word', () {
      final draft = parse('Estudiar C# un rato');
      expect(draft.tags, isEmpty);
      expect(draft.title, 'Estudiar C# un rato');
    });

    test('extracts the project name', () {
      final draft = parse('Preparar la demo @lanzamiento');
      expect(draft.title, 'Preparar la demo');
      expect(draft.projectName, 'lanzamiento');
    });

    test('strips trailing punctuation from the project name', () {
      final draft = parse('Preparar la demo @lanzamiento.');
      expect(draft.title, 'Preparar la demo');
      expect(draft.projectName, 'lanzamiento');
    });

    test('keeps an at sign inside an email address', () {
      final draft = parse('Escribir a sergio@example.com');
      expect(draft.projectName, isNull);
      expect(draft.title, 'Escribir a sergio@example.com');
    });
  });

  group('everything together', () {
    test('a full natural sentence', () {
      final draft = parse(
        'Llamar al gestor mañana a las 18:30 #finanzas !alta @trabajo',
      );
      expect(draft.title, 'Llamar al gestor');
      expect(draft.dueDate, DateTime(2026, 10, 16, 18, 30));
      expect(draft.priority, TaskPriority.high);
      expect(draft.tags, ['finanzas']);
      expect(draft.projectName, 'trabajo');
      expect(draft.isPlainTitle, isFalse);
    });

    test('order does not matter', () {
      final draft = parse('#casa !baja Comprar bombillas mañana');
      expect(draft.title, 'Comprar bombillas');
      expect(draft.dueDate, DateTime(2026, 10, 16, 9));
      expect(draft.priority, TaskPriority.low);
      expect(draft.tags, ['casa']);
    });

    test('no metadata is ever lost from the title', () {
      final draft = parse('Preparar la presentación del trimestre');
      expect(draft.title, 'Preparar la presentación del trimestre');
      expect(draft.isPlainTitle, isTrue);
    });
  });
}
