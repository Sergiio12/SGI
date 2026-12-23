// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/game_item.dart';
import '../utils/haptic_helper.dart';
import '../utils/localization.dart';
import '../utils/notification_service_v2.dart';
import 'library_provider.dart';

class GameProvider extends LibraryProvider<GameItem> {
  GameProvider({required super.storage});

  final _uuid = const Uuid();

  List<GameItem>? _playingItems;
  List<GameItem>? _completedItems;
  List<GameItem>? _plannedItems;

  @override
  String get providerName => 'GameProvider';

  @override
  String get trashType => 'game_item';

  @override
  String get codePrefix => 'GAME';

  @override
  String get errorUpdate => currentLocalizations().notificationErrorGameUpdate;

  @override
  String get errorDelete => currentLocalizations().notificationErrorGameDelete;

  @override
  Future<List<GameItem>> fetchItems() => storage.loadGameItems();

  @override
  Future<void> persistItems(List<GameItem> items) =>
      storage.saveGameItems(items);

  @override
  Future<List<GameItem>> fetchTrash() => storage.loadTrashGameItems();

  @override
  Future<void> persistTrash(List<GameItem> trash) =>
      storage.saveTrashGameItems(trash);

  @override
  GameItem copyForTrash(GameItem item) => item.copyWith();

  @override
  GameItem copyWithFavorite(GameItem item) =>
      item.copyWith(isFavorite: !item.isFavorite);

  @override
  void invalidateCaches() {
    _playingItems = null;
    _completedItems = null;
    _plannedItems = null;
  }

  List<GameItem> get playingItems => _playingItems ??= items
      .where((g) => g.status == GameStatus.playing && !g.isDeleted)
      .toList();

  List<GameItem> get completedItems => _completedItems ??= items
      .where((g) => g.status == GameStatus.completed && !g.isDeleted)
      .toList();

  List<GameItem> get plannedItems => _plannedItems ??= items
      .where((g) => g.status == GameStatus.planToPlay && !g.isDeleted)
      .toList();

  List<GameItem> get onHoldItems => items
      .where((g) => g.status == GameStatus.onHold && !g.isDeleted)
      .toList();

  List<GameItem> get droppedItems => items
      .where((g) => g.status == GameStatus.dropped && !g.isDeleted)
      .toList();

  Future<Result<GameItem>> addItem({
    required String title,
    required int externalId,
    required List<String> platforms,
    String? coverUrl,
    String? overview,
    DateTime? releaseDate,
    List<String> genres = const [],
    double? externalRating,
    int? personalRating,
    GameStatus status = GameStatus.planToPlay,
    String notes = '',
    DateTime? startedAt,
    DateTime? finishedAt,
  }) async {
    if (!ensureItemsLoaded()) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'GAMES_NOT_LOADED',
        ),
      );
    }
    GameItem? item;
    try {
      item = GameItem(
        id: _uuid.v4(),
        title: title,
        platforms: platforms,
        externalId: externalId,
        coverUrl: coverUrl,
        overview: overview,
        releaseDate: releaseDate,
        genres: genres,
        externalRating: externalRating,
        personalRating: personalRating,
        status: status,
        notes: notes,
        startedAt: startedAt,
        finishedAt: finishedAt,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      items.add(item);
      notifyAndScheduleSave();
      await flush();
      HapticHelper.light();
      return Result.success(item);
    } catch (e, s) {
      if (item != null) {
        items.removeWhere((existing) => existing.id == item!.id);
        notifyAndScheduleSave();
        try {
          await flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorGameCreate,
        code: 'ADD_GAME',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }
}
