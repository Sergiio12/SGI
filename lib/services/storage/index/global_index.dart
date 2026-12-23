// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import '../../../utils/logging.dart';
import 'index_entry.dart';
import '../storage_config.dart';
import '../storage_recovery_exception.dart';
import '../engine/storage_engine.dart';

class GlobalIndex {
  final StorageEngine _engine;
  Map<String, IndexEntry> _entries = {};
  bool _dirty = false;
  int _generation = 0;
  Future<void> _writeQueue = Future.value();
  Timer? _scheduledSave;

  GlobalIndex(this._engine);

  String get _path => '${StorageConfig.metadataDir}/${StorageConfig.indexFile}';

  Future<void> load({
    void Function(String id, Object error)? onUnreadable,
  }) async {
    _scheduledSave?.cancel();
    _scheduledSave = null;
    try {
      final data = await _engine.readString(_path);
      if (data != null) {
        final json = jsonDecode(data) as Map<String, dynamic>;
        final entries = json['entries'] as Map<String, dynamic>? ?? {};
        _entries = entries.map(
          (k, v) => MapEntry(k, IndexEntry.fromJson(v as Map<String, dynamic>)),
        );
      } else {
        _entries = {};
      }
    } catch (_) {
      _entries = {};
      AppLogger().warning(
        'GlobalIndex: index file unreadable, rebuilding from documents',
        category: LogCategory.storage,
      );
    }

    // Self-heal: the documents directory is the source of truth.
    final diskIds = await _engine.listDocumentIds();
    final staleIds = _entries.keys
        .where((id) => !diskIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _entries.remove(id);
    }

    final missingIds = diskIds.difference(_entries.keys.toSet());
    for (final id in missingIds) {
      try {
        final doc = await _engine.loadDocument(id);
        if (doc == null) continue;
        _entries[id] = IndexEntry(
          id: doc.id,
          type: doc.type,
          title: (doc.data['title'] as String?) ?? doc.id,
          createdAt: doc.createdAt,
          updatedAt: doc.updatedAt,
        );
      } on StorageRecoveryRequiredException catch (error, stack) {
        // A single damaged document must not block startup. It stays on disk;
        // report it so the storage service can warn instead of silently hiding
        // the record from every type load that consults this index.
        onUnreadable?.call(id, error);
        AppLogger().warning(
          'GlobalIndex: skipped unreadable document $id',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }

    if (staleIds.isNotEmpty || missingIds.isNotEmpty) {
      _dirty = true;
      AppLogger().info(
        'GlobalIndex: healed (removed ${staleIds.length} stale, added ${missingIds.length} missing entries)',
        category: LogCategory.storage,
      );
      // Persist the healed index now. It is only a cache, but without this a
      // lost index is decrypted from all documents again on every launch.
      try {
        await save();
      } catch (error, stack) {
        AppLogger().warning(
          'GlobalIndex: could not persist the healed index',
          category: LogCategory.storage,
          error: error,
          stack: stack,
        );
      }
    }

    AppLogger().info(
      'GlobalIndex: loaded ${_entries.length} entries',
      category: LogCategory.storage,
    );
  }

  /// Coalesces the index rewrite after a bulk document save. The documents
  /// are already durable; `load()` rebuilds any index entry that is missing,
  /// so a short delay only risks a slower next startup, never lost data.
  void scheduleSave() {
    if (!_dirty) return;
    _scheduledSave?.cancel();
    _scheduledSave = Timer(const Duration(milliseconds: 250), () {
      _scheduledSave = null;
      unawaited(
        save().catchError((Object error, StackTrace stack) {
          AppLogger().warning(
            'GlobalIndex: scheduled save failed',
            category: LogCategory.storage,
            error: error,
            stack: stack,
          );
        }),
      );
    });
  }

  Future<void> save() async {
    _scheduledSave?.cancel();
    _scheduledSave = null;
    if (!_dirty) return;
    final next = _writeQueue.then((_) async {
      // A mutation during the write keeps `_dirty` set; another pass makes
      // `await save()` mean the latest state reached disk.
      while (_dirty) {
        final genAtWrite = _generation;
        final json = jsonEncode({
          'entries': _entries.map((k, v) => MapEntry(k, v.toJson())),
        });
        await _engine.writeString(_path, json);
        if (_generation == genAtWrite) {
          _dirty = false;
        }
        AppLogger().info(
          'GlobalIndex: saved ${_entries.length} entries',
          category: LogCategory.storage,
        );
      }
    });
    _writeQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  void upsert(IndexEntry entry) {
    _entries[entry.id] = entry;
    _dirty = true;
    _generation++;
  }

  void remove(String id) {
    _entries.remove(id);
    _dirty = true;
    _generation++;
  }

  IndexEntry? get(String id) => _entries[id];

  List<String> getIdsByType(String type) =>
      _entries.values.where((e) => e.type == type).map((e) => e.id).toList();

  int get count => _entries.length;

  Future<void> clear() async {
    AppLogger().info(
      'GlobalIndex: clearing index',
      category: LogCategory.storage,
    );
    _entries.clear();
    _dirty = true;
    _generation++;
    await save();
    AppLogger().info('GlobalIndex: cleared', category: LogCategory.storage);
  }
}
