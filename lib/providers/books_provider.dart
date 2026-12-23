// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/book.dart';
import '../utils/haptic_helper.dart';
import '../utils/localization.dart';
import '../utils/notification_service_v2.dart';
import 'library_provider.dart';

class BooksProvider extends LibraryProvider<Book> {
  BooksProvider({required super.storage});

  final _uuid = const Uuid();

  List<Book>? _readingItems;
  List<Book>? _completedItems;
  List<Book>? _wantToReadItems;

  @override
  String get providerName => 'BooksProvider';

  @override
  String get trashType => 'book';

  @override
  String get codePrefix => 'BOOK';

  @override
  String get errorUpdate => currentLocalizations().notificationErrorBookUpdate;

  @override
  String get errorDelete => currentLocalizations().notificationErrorBookDelete;

  @override
  Future<List<Book>> fetchItems() => storage.loadBooks();

  @override
  Future<void> persistItems(List<Book> items) => storage.saveBooks(items);

  @override
  Future<List<Book>> fetchTrash() => storage.loadTrashBooks();

  @override
  Future<void> persistTrash(List<Book> trash) => storage.saveTrashBooks(trash);

  @override
  Book copyForTrash(Book item) => item.copyWith();

  @override
  Book copyWithFavorite(Book item) =>
      item.copyWith(isFavorite: !item.isFavorite);

  @override
  void invalidateCaches() {
    _readingItems = null;
    _completedItems = null;
    _wantToReadItems = null;
  }

  List<Book> get readingItems => _readingItems ??= items
      .where((b) => b.status == BookStatus.reading && !b.isDeleted)
      .toList();

  List<Book> get completedItems => _completedItems ??= items
      .where((b) => b.status == BookStatus.completed && !b.isDeleted)
      .toList();

  List<Book> get wantToReadItems => _wantToReadItems ??= items
      .where((b) => b.status == BookStatus.wantToRead && !b.isDeleted)
      .toList();

  List<Book> get onHoldItems => items
      .where((b) => b.status == BookStatus.onHold && !b.isDeleted)
      .toList();

  List<Book> get droppedItems => items
      .where((b) => b.status == BookStatus.dropped && !b.isDeleted)
      .toList();

  Future<Result<Book>> addItem({
    required String title,
    String? author,
    String? isbn,
    String? coverUrl,
    String? description,
    int? pageCount,
    List<String> categories = const [],
    int? personalRating,
    BookStatus status = BookStatus.wantToRead,
    String notes = '',
    int? currentPage,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) async {
    if (!ensureItemsLoaded()) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'BOOKS_NOT_LOADED',
        ),
      );
    }
    Book? book;
    try {
      book = Book(
        id: _uuid.v4(),
        title: title,
        author: author,
        isbn: isbn,
        coverUrl: coverUrl,
        description: description,
        pageCount: pageCount,
        categories: categories,
        personalRating: personalRating,
        status: status,
        notes: notes,
        currentPage: currentPage,
        startedAt: startedAt,
        finishedAt: finishedAt,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      items.add(book);
      notifyAndScheduleSave();
      await flush();
      HapticHelper.light();
      return Result.success(book);
    } catch (e, s) {
      if (book != null) {
        items.removeWhere((item) => item.id == book!.id);
        notifyAndScheduleSave();
        try {
          await flush();
        } catch (_) {
          // The rollback stays queued like any other failed save.
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorBookCreate,
        code: 'ADD_BOOK',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }
}
