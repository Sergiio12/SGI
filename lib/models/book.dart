// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';

enum BookStatus { reading, completed, wantToRead, onHold, dropped }

class Book extends BrainItem {
  final String title;
  final String? author;
  final String? isbn;
  final String? coverUrl;
  final String? description;
  final int? pageCount;
  final List<String> categories;
  final int? personalRating;
  final BookStatus status;
  final String notes;
  final int? currentPage;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  Book({
    required super.id,
    required this.title,
    this.author,
    this.isbn,
    this.coverUrl,
    this.description,
    this.pageCount,
    this.categories = const [],
    this.personalRating,
    this.status = BookStatus.wantToRead,
    this.notes = '',
    this.currentPage,
    this.startedAt,
    this.finishedAt,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  bool get isActive => status == BookStatus.reading;

  double get progress {
    if (pageCount == null || pageCount == 0 || currentPage == null) return 0;
    return (currentPage! / pageCount!).clamp(0.0, 1.0);
  }

  Book copyWith({
    String? title,
    String? author,
    String? isbn,
    String? coverUrl,
    String? description,
    int? pageCount,
    List<String>? categories,
    int? personalRating,
    BookStatus? status,
    String? notes,
    int? currentPage,
    DateTime? startedAt,
    DateTime? finishedAt,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
    bool clearAuthor = false,
    bool clearIsbn = false,
    bool clearCoverUrl = false,
    bool clearDescription = false,
    bool clearPageCount = false,
    bool clearPersonalRating = false,
    bool clearCurrentPage = false,
    bool clearStartedAt = false,
    bool clearFinishedAt = false,
  }) {
    return Book(
      id: id,
      title: title ?? this.title,
      author: clearAuthor ? null : (author ?? this.author),
      isbn: clearIsbn ? null : (isbn ?? this.isbn),
      coverUrl: clearCoverUrl ? null : (coverUrl ?? this.coverUrl),
      description: clearDescription ? null : (description ?? this.description),
      pageCount: clearPageCount ? null : (pageCount ?? this.pageCount),
      categories: categories ?? this.categories,
      personalRating: clearPersonalRating ? null : (personalRating ?? this.personalRating),
      status: status ?? this.status,
      notes: notes ?? this.notes,
      currentPage: clearCurrentPage ? null : (currentPage ?? this.currentPage),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      finishedAt: clearFinishedAt ? null : (finishedAt ?? this.finishedAt),
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'isbn': isbn,
        'coverUrl': coverUrl,
        'description': description,
        'pageCount': pageCount,
        'categories': categories,
        'personalRating': personalRating,
        'status': status.name,
        'notes': notes,
        'currentPage': currentPage,
        'startedAt': startedAt?.toIso8601String(),
        'finishedAt': finishedAt?.toIso8601String(),
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory Book.fromJson(Map<String, dynamic> json) => Book(
        id: json['id'],
        title: json['title'],
        author: json['author'],
        isbn: json['isbn'],
        coverUrl: json['coverUrl'],
        description: json['description'],
        pageCount: json['pageCount'],
        categories: List<String>.from(json['categories'] ?? []),
        personalRating: json['personalRating'],
        status: _bookStatusFromJson(json['status']),
        notes: json['notes'] ?? '',
        currentPage: json['currentPage'],
        startedAt: json['startedAt'] != null ? DateTime.parse(json['startedAt']) : null,
        finishedAt: json['finishedAt'] != null ? DateTime.parse(json['finishedAt']) : null,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

BookStatus _bookStatusFromJson(Object? value) {
  if (value is String) {
    for (final s in BookStatus.values) {
      if (s.name == value) return s;
    }
  }
  return BookStatus.wantToRead;
}
