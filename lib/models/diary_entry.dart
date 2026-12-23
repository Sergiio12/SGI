// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';

class DiaryEntry extends BrainItem {
  final String title;
  final String content;
  final DateTime date;
  final String? mood;
  final int? rating;
  final bool isPinned;
  final List<String> imagePaths;
  final Map<String, List<String>> linkedItemIds;

  DiaryEntry({
    required super.id,
    required this.title,
    this.content = '',
    required this.date,
    this.mood,
    this.rating,
    this.isPinned = false,
    this.imagePaths = const [],
    this.linkedItemIds = const {},
    super.tags = const [],
    required super.createdAt,
    required super.updatedAt,
  });

  DiaryEntry copyWith({
    String? title,
    String? content,
    DateTime? date,
    String? mood,
    int? rating,
    bool? isPinned,
    List<String>? imagePaths,
    Map<String, List<String>>? linkedItemIds,
    List<String>? tags,
    bool clearMood = false,
    bool clearRating = false,
  }) {
    return DiaryEntry(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      date: date ?? this.date,
      mood: clearMood ? null : (mood ?? this.mood),
      rating: clearRating ? null : (rating ?? this.rating),
      isPinned: isPinned ?? this.isPinned,
      imagePaths: imagePaths ?? this.imagePaths,
      linkedItemIds: linkedItemIds ?? this.linkedItemIds,
      tags: tags ?? this.tags,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'date': date.toIso8601String(),
        'mood': mood,
        'rating': rating,
        'isPinned': isPinned,
        'imagePaths': imagePaths,
        'linkedItemIds': linkedItemIds,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'],
        title: json['title'] ?? '',
        content: json['content'] ?? '',
        date: DateTime.parse(json['date']),
        mood: json['mood'],
        rating: json['rating'],
        isPinned: json['isPinned'] ?? false,
        imagePaths: List<String>.from(json['imagePaths'] ?? []),
        linkedItemIds: (json['linkedItemIds'] as Map<String, dynamic>?)
                ?.map((k, v) => MapEntry(k, List<String>.from(v))) ??
            {},
        tags: List<String>.from(json['tags'] ?? []),
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}
