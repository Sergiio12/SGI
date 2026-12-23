// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  test('a deleted note is removed from task links', () async {
    final storage = MockStorageService();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    await tasks.addTask(title: 'Task', linkedNoteIds: const ['note-1']);

    await tasks.clearNoteLink('note-1');

    expect(tasks.tasks.single.linkedNoteIds, isEmpty);
    expect(storage.savedTasks.single.linkedNoteIds, isEmpty);
  });

  test('a deleted note is removed from other note links', () async {
    final storage = MockStorageService();
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    final first = (await notes.addNote(title: 'First')).valueOrNull!;
    final second = (await notes.addNote(title: 'Second')).valueOrNull!;
    await notes.updateNote(first.copyWith(linkedNoteIds: [second.id]));

    await notes.clearNoteLink(second.id);

    expect(notes.notes.first.linkedNoteIds, isEmpty);
    expect((await storage.loadNotes()).first.linkedNoteIds, isEmpty);
  });

  test('a deleted task is removed from note links', () async {
    final storage = MockStorageService();
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    final created = await notes.addNote(title: 'Note');
    final note = created.valueOrNull!;
    await notes.updateNote(note.copyWith(linkedTaskIds: const ['task-1']));

    await notes.clearTaskLink('task-1');

    expect(notes.notes.single.linkedTaskIds, isEmpty);
  });
}
