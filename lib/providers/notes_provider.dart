// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/notebook_info.dart';
import '../models/note.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/storage/attachment_references.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class NotesProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final Set<String>? Function()? _referencedAttachmentPaths;
  List<Note> _notes = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  Future<void>? _loadInFlight;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  /// Cleans reverse links after a note leaves the trash for good.
  Future<void> Function(String noteId)? onPermanentlyDeleted;

  NotesProvider({
    required IStorageService storage,
    Set<String>? Function()? referencedAttachmentPaths,
  }) : _storage = storage,
       _referencedAttachmentPaths = referencedAttachmentPaths;

  List<Note>? __pinnedNotes;
  List<Note>? __unpinnedNotes;
  List<Note>? __recentNotes;
  List<String>? __notebooks;
  final List<NotebookInfo> _notebookInfos = [];

  List<Note> get notes => _notes;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Note> get pinnedNotes =>
      __pinnedNotes ??= _notes.where((n) => n.isPinned).toList();
  List<Note> get unpinnedNotes =>
      __unpinnedNotes ??= _notes.where((n) => !n.isPinned).toList();
  final Set<String> _dismissedRecentIds = {};

  void dismissFromRecent(String noteId) {
    _dismissedRecentIds.add(noteId);
    __recentNotes = null;
    notifyListeners();
  }

  List<Note> get recentNotes {
    if (__recentNotes != null) return __recentNotes!;
    final sorted = [..._notes]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    __recentNotes = sorted
        .where((n) => !_dismissedRecentIds.contains(n.id))
        .take(10)
        .toList();
    return __recentNotes!;
  }

  List<String> get notebooks {
    if (__notebooks != null) return __notebooks!;
    final derived = _notes.map((n) => n.notebook).toSet();
    final merged = {
      ...derived,
      ..._notebookInfos.map((info) => info.name).toSet(),
    }.toList()..sort();
    __notebooks = merged.isEmpty ? ['General'] : merged;
    return __notebooks!;
  }

  NotebookInfo getNotebookInfo(String notebook) {
    return _notebookInfos.firstWhere(
      (info) => info.name == notebook,
      orElse: () => NotebookInfo(
        name: notebook,
        colorHex: NotebookInfo.defaultColorHex(notebook),
      ),
    );
  }

  Color getNotebookColor(String notebook) => getNotebookInfo(notebook).color;

  Future<void> loadNotes({bool force = false}) {
    if (_isLoaded && !force) return Future<void>.value();
    if (!force) {
      final inFlight = _loadInFlight;
      if (inFlight != null) return inFlight;
    }
    final generation = beginLoad();
    late final Future<void> result;
    result = _loadNotesInternal(generation).whenComplete(() {
      if (identical(_loadInFlight, result)) _loadInFlight = null;
    });
    _loadInFlight = result;
    return result;
  }

  Future<void> _loadNotesInternal(int generation) async {
    try {
      final notes = await _storage.loadNotes();
      final savedNotebooks = await _storage.loadNotebooks();
      if (!isCurrentLoad(generation)) return;
      _notes = notes;
      _notebookInfos
        ..clear()
        ..addAll(savedNotebooks);
      _markDirty();
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'NotesProvider: loaded ${_notes.length} notes, ${_notebookInfos.length} notebooks',
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // A failed reload must not leave the previous list usable: the next
      // whole-list save would write it over the store that failed to load.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'NotesProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  void _markDirty() {
    __pinnedNotes = null;
    __unpinnedNotes = null;
    __recentNotes = null;
    __notebooks = null;
  }

  void _notifyAndScheduleSave() {
    _markDirty();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'NotesProvider', isLoaded: _isLoaded)) return;
      await _storage.saveNotes(_notes);
      await _storage.saveNotebooks(_notebookInfos);
    });
  }

  List<Note> getNotesByProject(String projectId) =>
      _notes.where((n) => n.projectId == projectId).toList();

  Note? getNoteById(String id) {
    try {
      return _notes.firstWhere((n) => n.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Result<Note>> addNote({
    required String title,
    String content = '',
    String notebook = 'General',
    String? projectId,
    String emoji = '\u{1F4DD}',
    List<NoteAttachment> attachments = const [],
    bool isPinned = false,
    bool isFavorite = false,
    int colorValue = 0xFF1E1E2E,
    List<String> tags = const [],
  }) async {
    if (!ensureLoaded(who: 'NotesProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'NOTES_NOT_LOADED',
        ),
      );
    }
    Note? note;
    try {
      final now = DateTime.now();
      note = Note(
        id: _uuid.v4(),
        title: title,
        content: content,
        attachments: attachments,
        notebook: notebook,
        projectId: projectId,
        emoji: emoji,
        isPinned: isPinned,
        isFavorite: isFavorite,
        colorValue: colorValue,
        tags: tags,
        createdAt: now,
        updatedAt: now,
      );
      _notes.add(note);
      _notifyAndScheduleSave();
      // Do not confirm a note that only exists in memory. The task path already
      // uses this contract; a crash in the debounce window must not lose it.
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(note);
    } catch (e, s) {
      if (note != null) {
        _notes.removeWhere((item) => item.id == note!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'NotesProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.notes,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorNoteCreate,
        code: 'ADD_NOTE',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<Result<Note>> duplicateNote(String noteId) async {
    final original = getNoteById(noteId);
    if (original == null) {
      // Without this the toast said "duplicada" and nothing else happened: the
      // caller only shows its success message when the Result is a success.
      final error = AppException(
        message: currentLocalizations().noteNotFound,
        code: 'DUPLICATE_NOTE',
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
    return addNote(
      title: currentLocalizations().noteCopyTitle(original.title),
      content: original.content,
      notebook: original.notebook,
      projectId: original.projectId,
      emoji: original.emoji,
      attachments: original.attachments
          .map(
            (a) => NoteAttachment(
              id: _uuid.v4(),
              fileName: a.fileName,
              path: a.path,
              size: a.size,
            ),
          )
          .toList(),
      isPinned: false,
      isFavorite: original.isFavorite,
      colorValue: original.colorValue,
      tags: original.tags,
    );
  }

  /// Applies several note edits and saves the collection once.
  Future<bool> updateNotes(Iterable<Note> updated) async {
    if (!_isLoaded) return false;
    final previous = List<Note>.from(_notes);
    var changed = false;
    for (final note in updated) {
      final index = _notes.indexWhere((item) => item.id == note.id);
      if (index == -1) continue;
      _notes[index] = note;
      changed = true;
    }
    if (!changed) return true;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _notes = previous;
      _notifyAndScheduleSave();
      AppLogger().error(
        'NotesProvider: batch update persistence failed',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  Future<bool> updateNote(Note note) async {
    if (!_isLoaded) return false;
    final index = _notes.indexWhere((n) => n.id == note.id);
    if (index == -1) return false;
    final previousNote = _notes[index];
    final previousPaths = previousNote.attachments
        .map((attachment) => attachment.path)
        .toSet();
    try {
      _notes[index] = note;
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      final removedPaths = previousPaths.difference(
        note.attachments.map((attachment) => attachment.path).toSet(),
      );
      if (removedPaths.isNotEmpty) {
        final externalLive = _referencedAttachmentPaths?.call();
        if (_referencedAttachmentPaths == null || externalLive != null) {
          try {
            final referenced = await collectReferencedAttachmentPaths(
              _storage,
              livePaths: <String>{
                ..._notes.expand(
                  (item) =>
                      item.attachments.map((attachment) => attachment.path),
                ),
                ...?externalLive,
              },
            );
            for (final path in removedPaths) {
              if (referenced.contains(path)) continue;
              await _storage.deleteAttachment(path);
            }
          } catch (error, stack) {
            // Keep the bytes when the reference check is incomplete.
            AppLogger().warning(
              'NotesProvider: could not clean removed attachments',
              category: LogCategory.provider,
              zone: LogZone.notes,
              error: error,
              stack: stack,
            );
          }
        }
      }
      AppLogger().info(
        'NotesProvider: note updated: ${note.id}',
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
      return true;
    } catch (e, s) {
      if (index < _notes.length && _notes[index].id == note.id) {
        _notes[index] = previousNote;
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'NotesProvider: update rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.notes,
          );
        }
      }
      AppException(
        message: currentLocalizations().notificationErrorNoteUpdate,
        code: 'UPDATE_NOTE',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorNoteUpdate);
      return false;
    }
  }

  Future<void> togglePin(String noteId) async {
    try {
      final index = _notes.indexWhere((n) => n.id == noteId);
      if (index != -1) {
        final note = _notes[index];
        final newPinned = !note.isPinned;
        _notes[index] = note.copyWith(isPinned: newPinned);
        _notifyAndScheduleSave();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorNotePin,
        code: 'TOGGLE_PIN',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorNotePin);
    }
  }

  Future<void> toggleFavorite(String noteId) async {
    try {
      final index = _notes.indexWhere((n) => n.id == noteId);
      if (index != -1) {
        final note = _notes[index];
        _notes[index] = note.copyWith(isFavorite: !note.isFavorite);
        _notifyAndScheduleSave();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorNoteFavorite,
        code: 'TOGGLE_FAVORITE_NOTE',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorNoteFavorite);
    }
  }

  /// Removes a project reference after the project was permanently deleted.
  /// Best effort: the project is already gone, so a failure only leaves the
  /// same stale id the caller started with.
  Future<void> clearProjectLinks(String projectId) async {
    if (!_isLoaded) return;
    var changed = false;
    _notes = _notes.map((note) {
      if (note.projectId != projectId) return note;
      changed = true;
      return note.copyWith(clearProjectId: true);
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'NotesProvider: could not clear a deleted project reference',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
    }
  }

  Future<bool> deleteNote(String noteId) => batchDelete([noteId]);

  Future<bool> batchDelete(Iterable<String> noteIds) async {
    try {
      final ids = noteIds.toSet();
      final selected = _notes.where((note) => ids.contains(note.id)).toList();
      if (selected.isEmpty) return false;
      final trash = await _storage.loadTrashNotes();
      for (final note in selected) {
        if (!trash.any((item) => item.id == note.id)) {
          trash.add(note.copyWith());
        }
      }
      // Pending edits must reach disk before the move: the full-list save
      // deletes documents missing from its list, so if it ran during the trash
      // write it would destroy the active document before the recoverable
      // copy exists.
      await _saveDebouncer.flush();

      final previousNotes = List<Note>.from(_notes);
      // Remove the live entries before the trash write so a queued full-list
      // save cannot recreate them while they are being moved.
      _notes.removeWhere((note) => ids.contains(note.id));
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashNotes(trash);
      } catch (_) {
        _notes = previousNotes;
        _markDirty();
        notifyListeners();
        try {
          await _storage.saveNotes(_notes);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'NotesProvider: delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.notes,
          );
        }
        rethrow;
      }
      HapticHelper.medium();
      AppLogger().info(
        'NotesProvider: moved ${selected.length} note(s) to trash',
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorNoteDelete,
        code: 'DELETE_NOTE',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'NotesProvider: note deletion failed',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorNoteDelete);
      return false;
    }
  }

  Future<bool> restoreNote(String noteId) async {
    try {
      final trash = await _storage.loadTrashNotes();
      final index = trash.indexWhere((note) => note.id == noteId);
      if (index == -1) return false;

      final note = trash[index];
      await _storage.restoreDocumentFromTrash(noteId, expectedType: 'note');
      if (!_notes.any((item) => item.id == noteId)) _notes.add(note);
      _dismissedRecentIds.remove(noteId);
      _markDirty();
      notifyListeners();
      HapticHelper.light();
      AppLogger().info(
        'NotesProvider: note restored: $noteId',
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorNoteRestore,
        code: 'RESTORE_NOTE',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'NotesProvider: note restore failed',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorNoteRestore);
      return false;
    }
  }

  Future<bool> permanentDeleteNote(String noteId) async {
    try {
      final trash = await _storage.loadTrashNotes();
      final index = trash.indexWhere((note) => note.id == noteId);
      if (index == -1) return true;

      final removedNote = trash.removeAt(index);
      // Commit the irreversible document removal before deleting attachments.
      // A cleanup failure can leave an orphan file, but never a restorable note
      // whose attachments have already been partially erased.
      await _storage.deleteTrashDocument(noteId);
      // A deleted note must not stay in another note's linkedNoteIds.
      await clearNoteLink(noteId);
      try {
        await onPermanentlyDeleted?.call(noteId);
      } catch (error, stack) {
        AppLogger().warning(
          'NotesProvider: permanent-delete link cleanup failed',
          category: LogCategory.provider,
          zone: LogZone.notes,
          error: error,
          stack: stack,
        );
      }

      final externalLive = _referencedAttachmentPaths?.call();
      if (_referencedAttachmentPaths == null || externalLive != null) {
        try {
          final referencedPaths = await collectReferencedAttachmentPaths(
            _storage,
            livePaths: <String>{
              ..._notes.expand(
                (note) => note.attachments.map((attachment) => attachment.path),
              ),
              ...?externalLive,
            },
          );
          for (final attachment in removedNote.attachments) {
            if (referencedPaths.contains(attachment.path)) continue;
            try {
              await _storage.deleteAttachment(attachment.path);
            } catch (_, stack) {
              AppLogger().warning(
                'NotesProvider: permanent-delete attachment cleanup failed',
                category: LogCategory.provider,
                zone: LogZone.notes,
                stack: stack,
              );
            }
          }
        } catch (error, stack) {
          AppLogger().warning(
            'NotesProvider: could not clean permanent-delete attachments',
            category: LogCategory.provider,
            zone: LogZone.notes,
            error: error,
            stack: stack,
          );
        }
      }
      return true;
    } catch (_, stack) {
      AppException(
        message: currentLocalizations().notificationErrorNotePermanentDelete,
        code: 'PERM_DELETE_NOTE',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorNoteDelete);
      return false;
    }
  }

  Future<void> clearGoalLink(String goalId) => _clearListLink(
    id: goalId,
    links: (note) => note.linkedGoalIds,
    replace: (note, ids) => note.copyWith(linkedGoalIds: ids),
  );

  Future<void> clearTaskLink(String taskId) => _clearListLink(
    id: taskId,
    links: (note) => note.linkedTaskIds,
    replace: (note, ids) => note.copyWith(linkedTaskIds: ids),
  );

  Future<void> clearNoteLink(String noteId) => _clearListLink(
    id: noteId,
    links: (note) => note.linkedNoteIds,
    replace: (note, ids) => note.copyWith(linkedNoteIds: ids),
  );

  Future<void> clearTag(String tagId) => _clearListLink(
    id: tagId,
    links: (note) => note.tags,
    replace: (note, ids) => note.copyWith(tags: ids),
  );

  Future<void> _clearListLink({
    required String id,
    required List<String> Function(Note) links,
    required Note Function(Note, List<String>) replace,
  }) async {
    if (!_isLoaded) return;
    var changed = false;
    _notes = _notes.map((note) {
      final current = links(note);
      if (!current.contains(id)) return note;
      changed = true;
      return replace(note, List<String>.from(current)..remove(id));
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'NotesProvider: could not persist a deleted-record link cleanup',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> renameNotebook(String oldName, String newName) async {
    final trimmedNew = newName.trim();
    if (oldName == trimmedNew || trimmedNew.isEmpty) return;
    try {
      for (var i = 0; i < _notes.length; i++) {
        if (_notes[i].notebook == oldName) {
          _notes[i] = _notes[i].copyWith(notebook: trimmedNew);
        }
      }
      final infoIndex = _notebookInfos.indexWhere(
        (info) => info.name == oldName,
      );
      if (infoIndex != -1) {
        _notebookInfos[infoIndex] = NotebookInfo(
          name: trimmedNew,
          colorHex: _notebookInfos[infoIndex].colorHex,
        );
      }
      _notifyAndScheduleSave();
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorNotebookRename,
        code: 'RENAME_NOTEBOOK',
        stackTrace: s,
      ).log();
    }
  }

  Future<bool> deleteNotebook(String name) async {
    if (!_isLoaded || name == 'General' || !notebooks.contains(name)) {
      return false;
    }
    final previousNotes = List<Note>.from(_notes);
    final previousNotebookInfos = List<NotebookInfo>.from(_notebookInfos);
    try {
      for (var i = 0; i < _notes.length; i++) {
        if (_notes[i].notebook == name) {
          _notes[i] = _notes[i].copyWith(notebook: 'General');
        }
      }
      _notebookInfos.removeWhere((info) => info.name == name);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _notes = previousNotes;
      _notebookInfos
        ..clear()
        ..addAll(previousNotebookInfos);
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'NotesProvider: notebook delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.notes,
        );
      }
      AppLogger().error(
        'NotesProvider: notebook delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.notes,
      );
      AppException(
        message: currentLocalizations().notificationErrorNotebookDelete,
        code: 'DELETE_NOTEBOOK',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorNotebookDelete);
      return false;
    }
  }

  Future<void> createNotebook(String name, {Color? color}) async {
    if (!ensureLoaded(who: 'NotesProvider', isLoaded: _isLoaded)) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || notebooks.contains(trimmed)) return;
    final previous = List<NotebookInfo>.from(_notebookInfos);
    _notebookInfos.add(
      NotebookInfo(
        name: trimmed,
        colorHex: color != null
            ? color.toARGB32().toRadixString(16).substring(2).toUpperCase()
            : NotebookInfo.defaultColorHex(trimmed),
      ),
    );
    _markDirty();
    notifyListeners();
    try {
      await _storage.saveNotebooks(_notebookInfos);
    } catch (error, stack) {
      _notebookInfos
        ..clear()
        ..addAll(previous);
      _markDirty();
      notifyListeners();
      AppLogger().error(
        'NotesProvider: notebook create persistence failed',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  Future<void> setNotebookColor(String name, Color color) async {
    if (!ensureLoaded(who: 'NotesProvider', isLoaded: _isLoaded)) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final previous = List<NotebookInfo>.from(_notebookInfos);
    final index = _notebookInfos.indexWhere((info) => info.name == trimmed);
    final colorHex = color
        .toARGB32()
        .toRadixString(16)
        .substring(2)
        .toUpperCase();
    if (index != -1) {
      _notebookInfos[index] = NotebookInfo(name: trimmed, colorHex: colorHex);
    } else {
      _notebookInfos.add(NotebookInfo(name: trimmed, colorHex: colorHex));
    }
    _markDirty();
    notifyListeners();
    try {
      await _storage.saveNotebooks(_notebookInfos);
    } catch (error, stack) {
      _notebookInfos
        ..clear()
        ..addAll(previous);
      _markDirty();
      notifyListeners();
      AppLogger().error(
        'NotesProvider: notebook color persistence failed',
        category: LogCategory.provider,
        zone: LogZone.notes,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  bool _matchesQuery(Note note, String query) {
    final lower = query.toLowerCase();
    return note.title.toLowerCase().contains(lower) ||
        note.content.toLowerCase().contains(lower) ||
        note.notebook.toLowerCase().contains(lower);
  }

  List<Note> filteredNotes({
    String? notebook,
    String? searchQuery,
    String? projectId,
    SortOption sortBy = SortOption.updatedAt,
  }) {
    // A copy: sorting the provider list in place would reorder the notes of
    // the whole app for every screen that filters them.
    var result = List<Note>.from(_notes);

    if (projectId != null) {
      result = result.where((n) => n.projectId == projectId).toList();
    }
    if (notebook != null) {
      result = result.where((n) => n.notebook == notebook).toList();
    }
    if (searchQuery != null && searchQuery.isNotEmpty) {
      result = result.where((n) => _matchesQuery(n, searchQuery)).toList();
    }

    switch (sortBy) {
      case SortOption.updatedAt:
        result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        break;
      case SortOption.createdAt:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case SortOption.title:
        result.sort((a, b) => a.title.compareTo(b.title));
        break;
    }

    return result;
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
