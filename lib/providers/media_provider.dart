// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/media_item.dart';
import '../utils/haptic_helper.dart';
import '../utils/localization.dart';
import '../utils/notification_service_v2.dart';
import 'library_provider.dart';

class MediaProvider extends LibraryProvider<MediaItem> {
  MediaProvider({required super.storage});

  final _uuid = const Uuid();

  List<MediaItem>? _watchingItems;
  List<MediaItem>? _completedItems;
  List<MediaItem>? _plannedItems;

  @override
  String get providerName => 'MediaProvider';

  @override
  String get trashType => 'media_item';

  @override
  String get codePrefix => 'MEDIA';

  @override
  String get errorUpdate => currentLocalizations().notificationErrorMediaUpdate;

  @override
  String get errorDelete => currentLocalizations().notificationErrorMediaDelete;

  @override
  Future<List<MediaItem>> fetchItems() => storage.loadMediaItems();

  @override
  Future<void> persistItems(List<MediaItem> items) =>
      storage.saveMediaItems(items);

  @override
  Future<List<MediaItem>> fetchTrash() => storage.loadTrashMediaItems();

  @override
  Future<void> persistTrash(List<MediaItem> trash) =>
      storage.saveTrashMediaItems(trash);

  @override
  MediaItem copyForTrash(MediaItem item) => item.copyWith();

  @override
  MediaItem copyWithFavorite(MediaItem item) =>
      item.copyWith(isFavorite: !item.isFavorite);

  @override
  void invalidateCaches() {
    _watchingItems = null;
    _completedItems = null;
    _plannedItems = null;
  }

  List<MediaItem> get watchingItems => _watchingItems ??= items
      .where((m) => m.status == MediaStatus.watching && !m.isDeleted)
      .toList();

  List<MediaItem> get completedItems => _completedItems ??= items
      .where((m) => m.status == MediaStatus.completed && !m.isDeleted)
      .toList();

  List<MediaItem> get plannedItems => _plannedItems ??= items
      .where((m) => m.status == MediaStatus.planToWatch && !m.isDeleted)
      .toList();

  List<MediaItem> get onHoldItems => items
      .where((m) => m.status == MediaStatus.onHold && !m.isDeleted)
      .toList();

  List<MediaItem> get droppedItems => items
      .where((m) => m.status == MediaStatus.dropped && !m.isDeleted)
      .toList();

  Future<Result<MediaItem>> addItem({
    required String title,
    required MediaType mediaType,
    required int externalId,
    String? posterUrl,
    String? backdropUrl,
    String? overview,
    DateTime? releaseDate,
    List<String> genres = const [],
    double? externalRating,
    String? imdbId,
    int? personalRating,
    MediaStatus status = MediaStatus.planToWatch,
    String notes = '',
    int? seasonCount,
    int? episodeCount,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) async {
    if (!ensureItemsLoaded()) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'MEDIA_NOT_LOADED',
        ),
      );
    }
    MediaItem? item;
    try {
      item = MediaItem(
        id: _uuid.v4(),
        title: title,
        mediaType: mediaType,
        externalId: externalId,
        imdbId: imdbId,
        posterUrl: posterUrl,
        backdropUrl: backdropUrl,
        overview: overview,
        releaseDate: releaseDate,
        genres: genres,
        externalRating: externalRating,
        personalRating: personalRating,
        status: status,
        notes: notes,
        seasonCount: seasonCount,
        episodeCount: episodeCount,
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
        message: currentLocalizations().notificationErrorMediaCreate,
        code: 'ADD_MEDIA',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }
}
