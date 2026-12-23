// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart' show Colors;
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/providers/notes_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late NotesProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = NotesProvider(storage: storage);
    await provider.loadNotes();
  });

  group('NotesProvider - batch delete', () {
    test('moves every selected note with one trash write', () async {
      final first = (await provider.addNote(title: 'One')).unwrap();
      final second = (await provider.addNote(title: 'Two')).unwrap();
      final third = (await provider.addNote(title: 'Three')).unwrap();
      var trashChanged = 0;
      storage.onTrashChanged = () async {
        trashChanged++;
      };
      storage.trashNoteSaveCalls = 0;

      final deleted = await provider.batchDelete([
        first.id,
        second.id,
        third.id,
      ]);

      expect(deleted, isTrue);
      expect(provider.notes, isEmpty);
      expect(await storage.loadTrashNotes(), hasLength(3));
      expect(storage.trashNoteSaveCalls, 1);
      expect(trashChanged, 1);
    });
  });

  group('NotesProvider - CRUD', () {
    test('loadNotes loads empty list by default', () {
      expect(provider.notes, isEmpty);
      expect(provider.isLoaded, isTrue);
      expect(provider.notebooks, ['General']);
    });

    test('addNote creates a note', () async {
      final result = await provider.addNote(title: 'Test Note');
      expect(result.isSuccess, isTrue);
      final note = result.unwrap();
      expect(note.title, 'Test Note');
      expect(provider.notes.length, 1);
    });

    test(
      'addNote rolls back when the collection cannot be persisted',
      () async {
        storage.noteSaveError = StateError('disk full');

        final result = await provider.addNote(title: 'Lost note');

        expect(result.isFailure, isTrue);
        expect(provider.notes, isEmpty);
      },
    );

    test('addNote with all fields', () async {
      final result = await provider.addNote(
        title: 'Full Note',
        content: 'Some content',
        notebook: 'Work',
        emoji: '📕',
        isPinned: true,
      );
      expect(result.isSuccess, isTrue);
      final note = result.unwrap();
      expect(note.content, 'Some content');
      expect(note.notebook, 'Work');
      expect(note.isPinned, isTrue);
      expect(note.emoji, '📕');
    });

    test('updateNote modifies note and reports success', () async {
      final result = await provider.addNote(title: 'Original');
      final note = result.unwrap();
      final updated = note.copyWith(title: 'Updated');
      expect(await provider.updateNote(updated), isTrue);
      expect(provider.getNoteById(note.id)?.title, 'Updated');
    });

    test(
      'updateNote reports a missing note instead of pretending success',
      () async {
        final result = await provider.addNote(title: 'Original');
        final note = result.unwrap();
        await provider.deleteNote(note.id);

        expect(
          await provider.updateNote(note.copyWith(title: 'Gone')),
          isFalse,
        );
      },
    );

    test('duplicateNote keeps tags, favorite and colour', () async {
      final original = (await provider.addNote(
        title: 'Original',
        tags: const ['work'],
        isFavorite: true,
        colorValue: 0xFF112233,
      )).unwrap();

      final copy = (await provider.duplicateNote(original.id)).unwrap();

      expect(copy.tags, ['work']);
      expect(copy.isFavorite, isTrue);
      expect(copy.colorValue, 0xFF112233);
    });

    test(
      'updateNote rolls back the in-memory edit when the save fails',
      () async {
        final note = (await provider.addNote(title: 'Original')).unwrap();
        storage.noteSaveError = StateError('disk full');

        final saved = await provider.updateNote(note.copyWith(title: 'Lost'));

        expect(saved, isFalse);
        expect(provider.getNoteById(note.id)?.title, 'Original');
      },
    );

    test(
      'updateNote deletes an attachment that is no longer referenced',
      () async {
        final path = await storage.saveAttachment('document.pdf', [1, 2, 3]);
        final note = (await provider.addNote(
          title: 'With attachment',
          attachments: [
            NoteAttachment(
              id: 'attachment-1',
              fileName: 'document.pdf',
              path: path,
              size: 3,
            ),
          ],
        )).unwrap();

        expect(
          await provider.updateNote(note.copyWith(attachments: const [])),
          isTrue,
        );
        expect(await storage.loadAttachment(path), isNull);
      },
    );

    test(
      'updateNote keeps an attachment still referenced by another module',
      () async {
        final path = await storage.saveAttachment('shared.jpg', [1, 2, 3]);
        final note = (await provider.addNote(
          title: 'Shared attachment',
          attachments: [
            NoteAttachment(
              id: 'attachment-shared',
              fileName: 'shared.jpg',
              path: path,
              size: 3,
            ),
          ],
        )).unwrap();
        final crossModule = NotesProvider(
          storage: storage,
          referencedAttachmentPaths: () => {path},
        );
        addTearDown(crossModule.dispose);
        await crossModule.loadNotes();

        expect(
          await crossModule.updateNote(note.copyWith(attachments: const [])),
          isTrue,
        );
        expect(await storage.loadAttachment(path), [1, 2, 3]);
      },
    );

    test('getNoteById returns null for missing id', () {
      expect(provider.getNoteById('missing'), isNull);
    });

    test('filtering the notes does not reorder the stored list', () async {
      await provider.addNote(title: 'Zeta');
      await provider.addNote(title: 'Alfa');

      final filtered = provider.filteredNotes(sortBy: SortOption.title);
      expect(filtered.first.title, 'Alfa');

      // The provider keeps its own order: a filter must not rewrite it.
      expect(provider.notes.map((n) => n.title), ['Zeta', 'Alfa']);
    });

    test('togglePin flips pinned status', () async {
      final result = await provider.addNote(title: 'Pin me');
      final note = result.unwrap();
      expect(note.isPinned, isFalse);

      await provider.togglePin(note.id);
      expect(provider.getNoteById(note.id)?.isPinned, isTrue);

      await provider.togglePin(note.id);
      expect(provider.getNoteById(note.id)?.isPinned, isFalse);
    });
  });

  group('NotesProvider - Notebook management', () {
    test('notebooks are derived from notes', () async {
      await provider.addNote(title: 'A', notebook: 'Work');
      await provider.addNote(title: 'B', notebook: 'Personal');
      await provider.addNote(title: 'C', notebook: 'Work');
      expect(provider.notebooks, containsAll(['Work', 'Personal']));
    });

    test('renameNotebook renames all notes in notebook', () async {
      await provider.addNote(title: 'A', notebook: 'Old');
      await provider.addNote(title: 'B', notebook: 'Old');
      await provider.renameNotebook('Old', 'New');
      for (final note in provider.notes) {
        expect(note.notebook, 'New');
      }
    });

    test('deleteNotebook moves notes to General', () async {
      await provider.addNote(title: 'A', notebook: 'Custom');
      await provider.deleteNotebook('Custom');
      expect(provider.notes.first.notebook, 'General');
    });
  });

  group('NotesProvider - Computed lists', () {
    test('pinnedNotes and unpinnedNotes are correct', () async {
      await provider.addNote(title: 'A', isPinned: true);
      await provider.addNote(title: 'B');
      await provider.addNote(title: 'C', isPinned: true);
      expect(provider.pinnedNotes.length, 2);
      expect(provider.unpinnedNotes.length, 1);
    });

    test('recentNotes returns top 10 by updatedAt', () async {
      for (var i = 0; i < 15; i++) {
        await provider.addNote(title: 'Note $i');
      }
      expect(provider.recentNotes.length, 10);
    });
  });

  group('NotesProvider - Search and filter', () {
    test('search finds by title', () async {
      await provider.addNote(title: 'Meeting notes');
      await provider.addNote(title: 'Random thought');
      expect(provider.filteredNotes(searchQuery: 'meeting').length, 1);
    });

    test('search finds by content', () async {
      await provider.addNote(title: 'A', content: 'flutter tutorial');
      expect(provider.filteredNotes(searchQuery: 'tutorial').length, 1);
    });

    test('filteredNotes applies multiple filters', () async {
      await provider.addNote(title: 'Work note', notebook: 'Work');
      await provider.addNote(title: 'Personal', notebook: 'Personal');

      final result = provider.filteredNotes(notebook: 'Work');
      expect(result.length, 1);
    });

    test('getNotesByProject filters correctly', () async {
      await provider.addNote(title: 'A', projectId: 'p1');
      await provider.addNote(title: 'B', projectId: 'p1');
      await provider.addNote(title: 'C');
      expect(provider.getNotesByProject('p1').length, 2);
    });
  });

  group('NotesProvider - Trash Lifecycle', () {
    test('deleteNote moves to trash', () async {
      final result = await provider.addNote(title: 'Delete me');
      final note = result.unwrap();
      await provider.deleteNote(note.id);
      expect(provider.notes, isEmpty);
    });

    test('restoreNote retrieves from trash', () async {
      final result = await provider.addNote(title: 'Restore me');
      final note = result.unwrap();
      expect(await provider.deleteNote(note.id), isTrue);
      expect(await provider.restoreNote(note.id), isTrue);
      expect(await provider.restoreNote(note.id), isFalse);
      expect(provider.notes.length, 1);
    });

    test(
      'permanentDeleteNote removes from trash and then its unreferenced attachments',
      () async {
        final path = await storage.saveAttachment('attachment.pdf', [7, 8, 9]);
        final result = await provider.addNote(
          title: 'Forever',
          attachments: [
            NoteAttachment(
              id: 'attachment-id',
              fileName: 'attachment.pdf',
              path: path,
              size: 3,
            ),
          ],
        );
        final note = result.unwrap();
        await provider.flush();

        expect(await provider.deleteNote(note.id), isTrue);
        expect(await storage.loadAttachment(path), [7, 8, 9]);
        expect(await provider.permanentDeleteNote(note.id), isTrue);
        expect(await storage.loadAttachment(path), isNull);
      },
    );
  });

  group('NotesProvider - notebook persistence failures', () {
    test('createNotebook rolls back when saving fails', () async {
      storage.notebookSaveError = StateError('disk full');
      await provider.createNotebook('Nueva');
      expect(provider.notebooks, isNot(contains('Nueva')));
    });

    test('setNotebookColor rolls back when saving fails', () async {
      final original = provider.getNotebookColor('General');
      storage.notebookSaveError = StateError('disk full');
      await provider.setNotebookColor('General', Colors.red);
      expect(provider.getNotebookColor('General'), original);
    });
  });

  group('NotesProvider - duplicating a note that is gone', () {
    test('reports the failure instead of silently doing nothing', () async {
      // The screen used to show "Note duplicated" without looking at this
      // Result, so a missing note produced a success toast and no note.
      final result = await provider.duplicateNote('missing-id');

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull?.code, 'DUPLICATE_NOTE');
      expect(provider.notes, isEmpty);
    });

    test('duplicates a note that is there', () async {
      final original = (await provider.addNote(title: 'Original')).unwrap();
      final copy = await provider.duplicateNote(original.id);

      expect(copy.isSuccess, isTrue);
      expect(copy.unwrap().id, isNot(original.id));
      expect(provider.notes, hasLength(2));
    });
  });
}
