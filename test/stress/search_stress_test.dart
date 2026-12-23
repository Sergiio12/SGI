// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/search_provider.dart';

void main() {
  test('search over a large corpus stays bounded and finds the needle', () async {
    final now = DateTime(2026, 12, 10);
    final notes = List<Note>.generate(
      2000,
      (i) => Note(
        id: 'search-note-$i',
        title: 'Nota $i',
        content: 'Contenido de la nota $i. ${i == 1234 ? 'needle1234' : 'texto normal'}',
        notebook: 'General',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final tasks = List<Task>.generate(
      1000,
      (i) => Task(
        id: 'search-task-$i',
        title: 'Tarea $i',
        description: 'Descripción $i',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final provider = SearchProvider();
    addTearDown(provider.dispose);

    final stopwatch = Stopwatch()..start();
    provider.search(
      query: 'needle1234',
      tasks: tasks,
      projects: const [],
      notes: notes,
      goals: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    stopwatch.stop();

    expect(provider.results, hasLength(1));
    expect(provider.results.single.id, 'search-note-1234');
    expect(provider.results.length, lessThanOrEqualTo(500));
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
  }, timeout: const Timeout(Duration(seconds: 30)));
}
