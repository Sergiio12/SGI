// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

import '../core/result.dart';
import '../models/brain_item.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/notification_service_v2.dart';
import '../utils/save_guard.dart';

/// The whole-list save, trash and restore flow shared by books, media and
/// games. Each subclass only says which storage calls and model it uses.
abstract class LibraryProvider<T extends BrainItem> extends ChangeNotifier
    with LoadGuard {
  @protected
  final IStorageService storage;

  /// The live list. It is saved as a whole, so it must not be written before
  /// a successful load.
  final List<T> items = [];

  bool _isLoaded = false;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  LibraryProvider({required this.storage});

  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  @protected
  String get providerName;
  @protected
  String get trashType;
  @protected
  String get codePrefix;
  @protected
  String get errorUpdate;
  @protected
  String get errorDelete;

  @protected
  Future<List<T>> fetchItems();
  @protected
  Future<void> persistItems(List<T> items);
  @protected
  Future<List<T>> fetchTrash();
  @protected
  Future<void> persistTrash(List<T> trash);

  /// A copy that can be stored in trash without sharing identity.
  @protected
  T copyForTrash(T item);

  /// Returns a copy with the favourite flag flipped.
  @protected
  T copyWithFavorite(T item);

  /// Called whenever [items] changes, to drop derived lists.
  @protected
  void invalidateCaches();

  Future<void> loadItems({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final loaded = await fetchItems();
        if (!isCurrentLoad(generation)) return;
        items
          ..clear()
          ..addAll(loaded);
        invalidateCaches();
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          '$providerName: loaded ${items.length} items',
          category: LogCategory.provider,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        // A failed reload must not leave the previous list usable: the next
        // whole-list save would write it over the store that failed to load.
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          '$providerName: load failed',
          error: e,
          stack: st,
          category: LogCategory.provider,
        );
      }
      if (isCurrentLoad(generation)) notifyListeners();
    },
  );

  @protected
  bool ensureItemsLoaded() =>
      ensureLoaded(who: providerName, isLoaded: _isLoaded);

  @protected
  void notifyAndScheduleSave() {
    invalidateCaches();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: providerName, isLoaded: _isLoaded)) return;
      await persistItems(items);
    });
  }

  T? getItemById(String id) {
    try {
      return items.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> toggleFavorite(String id) async {
    if (!_isLoaded) return;
    final index = items.indexWhere((item) => item.id == id);
    if (index == -1) return;
    final previous = items[index];
    items[index] = copyWithFavorite(previous);
    notifyAndScheduleSave();
    try {
      await flush();
      HapticHelper.selection();
    } catch (e, s) {
      items[index] = previous;
      notifyAndScheduleSave();
      try {
        await flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppException(
        message: errorUpdate,
        code: 'TOGGLE_FAVORITE_$codePrefix',
        stackTrace: s,
      ).log();
      showErrorDialog(errorUpdate);
    }
  }

  Future<bool> updateItem(T item) async {
    if (!_isLoaded) return false;
    final index = items.indexWhere((candidate) => candidate.id == item.id);
    if (index == -1) return false;
    final previous = items[index];
    items[index] = item;
    notifyAndScheduleSave();
    try {
      await flush();
      return true;
    } catch (e, s) {
      items[index] = previous;
      notifyAndScheduleSave();
      try {
        await flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      AppException(
        message: errorUpdate,
        code: 'UPDATE_$codePrefix',
        stackTrace: s,
      ).log();
      showErrorDialog(errorUpdate);
      return false;
    }
  }

  Future<bool> deleteItem(String id) => batchDelete([id]);

  Future<bool> batchDelete(Iterable<String> ids) async {
    if (!await maySave(who: providerName, isLoaded: _isLoaded)) return false;
    final selectedIds = ids.toSet();
    final selected = items
        .where((item) => selectedIds.contains(item.id))
        .toList();
    if (selected.isEmpty) return false;
    final previousItems = List<T>.from(items);
    try {
      // Pending edits must reach disk before the move: the trash write deletes
      // the active documents, and a queued full-list save would race it.
      await flush();
      final trash = List<T>.from(await fetchTrash());
      for (final item in selected) {
        if (!trash.any((candidate) => candidate.id == item.id)) {
          trash.add(copyForTrash(item));
        }
      }
      items.removeWhere((candidate) => selectedIds.contains(candidate.id));
      invalidateCaches();
      notifyListeners();
      // Trash first: this writes the recoverable copies and removes the active
      // documents in one call, so an interruption cannot lose the items.
      await persistTrash(trash);
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      items
        ..clear()
        ..addAll(previousItems);
      invalidateCaches();
      notifyListeners();
      try {
        await persistItems(items);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          '$providerName: delete rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.library,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        '$providerName: item deletion failed',
        category: LogCategory.provider,
        zone: LogZone.library,
        error: error,
        stack: stack,
      );
      showErrorDialog(errorDelete);
      return false;
    }
  }

  Future<bool> restoreItem(T item) async {
    if (items.any((candidate) => candidate.id == item.id)) return true;
    if (!await maySave(who: providerName, isLoaded: _isLoaded)) return false;

    try {
      await storage.restoreDocumentFromTrash(item.id, expectedType: trashType);
      items.add(item);
      notifyAndScheduleSave();
      await flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      items.removeWhere((candidate) => candidate.id == item.id);
      invalidateCaches();
      notifyListeners();
      AppLogger().error(
        '$providerName: item restore failed',
        category: LogCategory.provider,
        zone: LogZone.library,
        error: error,
        stack: stack,
      );
      showErrorDialog(errorUpdate);
      return false;
    }
  }

  Future<bool> permanentDeleteItem(String id) async {
    try {
      await storage.deleteTrashDocument(id);
      return true;
    } catch (error, stack) {
      AppLogger().error(
        '$providerName: permanent item deletion failed',
        category: LogCategory.provider,
        zone: LogZone.library,
        error: error,
        stack: stack,
      );
      showErrorDialog(errorDelete);
      return false;
    }
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
