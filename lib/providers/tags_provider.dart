// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../models/tag.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../services/storage/settings_storage.dart';
import '../utils/localization.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';
import '../utils/save_guard.dart';

class TagsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final SettingsStorage? _seedSettings;
  List<Tag> _tags = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;

  static const String _tagsSeededKey = 'tags_seeded';
  static const String _projectTemplateTagsSeededKey =
      'tags_project_templates_seeded';

  /// Cleans tag ids from records after the undo toast has expired.
  Future<void> Function(String tagId)? onPermanentlyDeleted;
  final Map<String, Timer> _pendingDeletes = {};

  /// Serialises whole-list tag writes. Without it, a slower save that captured
  /// the list before a deletion can finish last and recreate the deleted tag.
  Future<void> _writeTail = Future<void>.value();

  TagsProvider({
    required IStorageService storage,
    SettingsStorage? seedSettings,
  }) : _storage = storage,
       _seedSettings = seedSettings;

  List<Tag> get tags => _tags;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Tag> getTags(TagType type) =>
      _tags.where((tag) => tag.type == type).toList();

  Future<void> loadTags({bool force = false}) async {
    if (_isLoaded && !force) return;
    if (force) {
      for (final timer in _pendingDeletes.values) {
        timer.cancel();
      }
      _pendingDeletes.clear();
    }
    final generation = beginLoad();
    try {
      final tags = await _storage.loadTags();
      if (!isCurrentLoad(generation)) return;
      _tags = tags;
      final seeded =
          _seedSettings?.getBool(_tagsSeededKey, defaultValue: false) ?? false;
      final l10n = currentLocalizations();
      if (_tags.isEmpty && !seeded) {
        _tags = [
          ...Tag.localizedDefaultTagsForType(TagType.note, l10n),
          ...Tag.localizedDefaultTagsForType(TagType.task, l10n),
          ...Tag.localizedDefaultTagsForType(TagType.project, l10n),
          ...Tag.localizedDefaultTagsForType(TagType.goal, l10n),
        ];
        // Persist the seed: otherwise deleting every tag and restarting would
        // look like a fresh install and bring the defaults back.
        await _storage.saveTags(_tags);
        await _markSeeded();
      } else {
        // Built-in tags saved by an older build carry Spanish names. Rename
        // only names that still match a built-in default; user edits stay.
        final en = lookupAppLocalizations(const Locale('en'));
        final es = lookupAppLocalizations(const Locale('es'));
        var migrated = false;
        _tags = _tags.map((tag) {
          final target = Tag.localizedDefaultTagName(tag.id, l10n);
          final english = Tag.localizedDefaultTagName(tag.id, en);
          final spanish = Tag.localizedDefaultTagName(tag.id, es);
          if (target != null &&
              tag.name != target &&
              (tag.name == english || tag.name == spanish)) {
            migrated = true;
            return tag.copyWith(name: target);
          }
          return tag;
        }).toList();
        if (migrated) await _storage.saveTags(_tags);
        if (_tags.isNotEmpty && !seeded) await _markSeeded();
      }
      // Older seeded installations do not have the built-in template tags.
      // Add them once (tracked by a marker) so a user-deleted tag is never
      // resurrected on a later load.
      if (_seedSettings != null &&
          !_seedSettings.getBool(
            _projectTemplateTagsSeededKey,
            defaultValue: false,
          )) {
        var added = false;
        for (final tag in Tag.localizedDefaultTagsForType(
          TagType.project,
          l10n,
        )) {
          if (!Tag.projectTemplateTagIds.contains(tag.id)) continue;
          if (_tags.any((existing) => existing.id == tag.id)) continue;
          _tags.add(tag);
          added = true;
        }
        if (added) await _storage.saveTags(_tags);
        await _seedSettings.setBool(_projectTemplateTagsSeededKey, true);
      }
      if (!isCurrentLoad(generation)) return;
      _isLoaded = true;
      _loadFailed = false;
      AppLogger().info(
        'TagsProvider: loaded ${_tags.length} tags',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // Keep `isLoaded` false: seeding the defaults after a failed read would
      // overwrite the stored tags on the next save.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'TagsProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  Future<void> _markSeeded() async {
    try {
      await _seedSettings?.setBool(_tagsSeededKey, true);
    } catch (error, stack) {
      AppLogger().warning(
        'TagsProvider: could not persist the seeded-tags marker',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
    }
  }

  /// Writes the tag list, unless it was never read (see [maySave]).
  ///
  /// Writes run one after another and read the list when their turn starts.
  /// A delayed earlier save therefore cannot resurrect a tag deleted by a
  /// later save.
  Future<void> _saveTags() {
    final operation = _writeTail.then((_) async {
      if (!await maySave(who: 'TagsProvider', isLoaded: _isLoaded)) return;
      await _storage.saveTags(_tags);
    });
    _writeTail = operation.then((_) {}, onError: (_) {});
    return operation;
  }

  static final RegExp _leadingTagSymbols = RegExp(
    r'^[^\p{L}\p{N}]+',
    unicode: true,
  );

  /// Finds a task tag by id or by its visible name ("urgente", "Urgente" and
  /// "🔥 Urgente" all resolve to the same tag). Names are what the quick-capture
  /// parser produces; ids are what tasks store.
  Tag? findTaskTag(String value) {
    final needle = value.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final tag in _tags) {
      if (tag.type != TagType.task) continue;
      if (tag.id.toLowerCase() == needle || tag.name.toLowerCase() == needle) {
        return tag;
      }
      final visibleName = tag.name
          .replaceFirst(_leadingTagSymbols, '')
          .trim()
          .toLowerCase();
      if (visibleName == needle) return tag;
    }
    return null;
  }

  /// Resolves a tag typed in quick capture, creating a task tag when it does
  /// not exist. Returns null when the list was never read or could not be
  /// persisted, so the caller never links a tag that would not survive.
  Future<Tag?> ensureTaskTag(String value) async {
    final name = value.trim();
    if (name.isEmpty) return null;
    final existing = findTaskTag(name);
    if (existing != null) return existing;
    if (!_isLoaded) return null;

    final tag = Tag(id: _uuid.v4(), name: name, type: TagType.task);
    _tags.add(tag);
    notifyListeners();
    try {
      await _saveTags();
    } catch (error, stack) {
      _tags.removeWhere((item) => item.id == tag.id);
      notifyListeners();
      AppLogger().warning(
        'TagsProvider: could not create the quick-capture tag',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      return null;
    }
    return tag;
  }

  /// Ensures a built-in/stable tag id exists without creating duplicates.
  Future<Tag> ensureTag({
    required String id,
    required String name,
    required int colorValue,
    TagType type = TagType.project,
  }) async {
    if (!ensureLoaded(who: 'TagsProvider', isLoaded: _isLoaded)) {
      throw StateError('Tags must be loaded before creating a tag.');
    }
    final existing = getById(id);
    if (existing != null) return existing;
    final tag = Tag(
      id: id,
      name: name,
      color: Color(colorValue),
      type: type,
    );
    _tags.add(tag);
    try {
      await _saveTags();
    } catch (error, stack) {
      _tags.removeWhere((item) => item.id == id);
      notifyListeners();
      AppLogger().error(
        'TagsProvider: could not persist the built-in tag',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      rethrow;
    }
    notifyListeners();
    return tag;
  }

  Future<Tag> addTag({
    required String name,
    required int colorValue,
    TagType type = TagType.note,
  }) async {
    if (!ensureLoaded(who: 'TagsProvider', isLoaded: _isLoaded)) {
      throw StateError('Tags must be loaded before creating a tag.');
    }
    final tag = Tag(
      id: _uuid.v4(),
      name: name,
      color: Color(colorValue),
      type: type,
    );
    _tags.add(tag);
    try {
      await _saveTags();
    } catch (error, stack) {
      _tags.removeWhere((item) => item.id == tag.id);
      notifyListeners();
      AppLogger().error(
        'TagsProvider: tag creation could not be persisted',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      rethrow;
    }
    notifyListeners();
    return tag;
  }

  Future<void> updateTag(Tag tag) async {
    if (!ensureLoaded(who: 'TagsProvider', isLoaded: _isLoaded)) return;
    final idx = _tags.indexWhere((t) => t.id == tag.id);
    if (idx == -1) return;
    final previous = _tags[idx];
    _tags[idx] = tag;
    try {
      await _saveTags();
    } catch (error, stack) {
      _tags[idx] = previous;
      notifyListeners();
      AppLogger().error(
        'TagsProvider: tag update could not be persisted',
        category: LogCategory.provider,
        error: error,
        stack: stack,
      );
      rethrow;
    }
    notifyListeners();
  }

  Future<bool> deleteTag(String id) async {
    if (!_isLoaded) return false;
    final index = _tags.indexWhere((tag) => tag.id == id);
    if (index == -1) return false;
    final removed = _tags.removeAt(index);
    notifyListeners();
    try {
      await _saveTags();
      _pendingDeletes.remove(id)?.cancel();
      _pendingDeletes[id] = Timer(const Duration(seconds: 12), () {
        _pendingDeletes.remove(id);
        unawaited(_cleanReferences(id));
      });
      return true;
    } catch (error, stack) {
      _tags.insert(index, removed);
      notifyListeners();
      AppLogger().error(
        'TagsProvider: delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
      try {
        await _saveTags();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TagsProvider: delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
        );
      }
      showErrorDialog(currentLocalizations().notificationErrorTagDelete);
      return false;
    }
  }

  Future<void> _cleanReferences(String id) async {
    try {
      await onPermanentlyDeleted?.call(id);
    } catch (error, stack) {
      AppLogger().error(
        'TagsProvider: deleted-tag reference cleanup failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
    }
  }

  /// Ends the undo window immediately when the app leaves the foreground.
  /// Timers do not survive process death, so a pending cleanup would otherwise
  /// leave deleted tag ids in notes, tasks, projects and goals.
  Future<void> flushPendingCleanup() async {
    await _writeTail;
    final ids = _pendingDeletes.keys.toList();
    for (final timer in _pendingDeletes.values) {
      timer.cancel();
    }
    _pendingDeletes.clear();
    for (final id in ids) {
      await _cleanReferences(id);
    }
  }

  Future<bool> restoreTag(Tag tag) async {
    if (!_isLoaded) return false;
    _pendingDeletes.remove(tag.id)?.cancel();
    if (_tags.any((existing) => existing.id == tag.id)) return true;
    _tags.add(tag);
    notifyListeners();
    try {
      await _saveTags();
      return true;
    } catch (error, stack) {
      _tags.removeWhere((existing) => existing.id == tag.id);
      notifyListeners();
      AppLogger().error(
        'TagsProvider: restore failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
      );
      try {
        await _saveTags();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TagsProvider: restore rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
        );
      }
      showErrorDialog(currentLocalizations().notificationErrorTagRestore);
      return false;
    }
  }

  Tag? getById(String id) {
    try {
      return _tags.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    final pending = _pendingDeletes.keys.toList();
    for (final timer in _pendingDeletes.values) {
      timer.cancel();
    }
    _pendingDeletes.clear();
    if (pending.isNotEmpty) {
      // Best effort: the widget tree is going away, but the storage service
      // may still be alive long enough to scrub the references.
      unawaited(() async {
        for (final id in pending) {
          await _cleanReferences(id);
        }
      }());
    }
    super.dispose();
  }
}
