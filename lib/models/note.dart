// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';

enum SortOption { updatedAt, createdAt, title }

class Note extends BrainItem {
  final String title;
  final String content;
  final List<NoteAttachment> attachments;
  final String notebook;
  final String? projectId;
  final List<String> linkedTaskIds;
  final List<String> linkedNoteIds;
  final List<String> linkedGoalIds;
  final bool isPinned;
  final int colorValue;
  final String emoji;

  Note({
    required super.id,
    required this.title,
    this.content = '',
    this.attachments = const [],
    this.notebook = 'General',
    this.projectId,
    this.linkedTaskIds = const [],
    this.linkedNoteIds = const [],
    this.linkedGoalIds = const [],
    this.isPinned = false,
    this.colorValue = 0xFF1E1E2E,
    this.emoji = '📝',
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  Note copyWith({
    String? title,
    String? content,
    List<NoteAttachment>? attachments,
    String? notebook,
    String? projectId,
    List<String>? linkedTaskIds,
    List<String>? linkedNoteIds,
    List<String>? linkedGoalIds,
    bool? isPinned,
    int? colorValue,
    String? emoji,
    bool? isFavorite,
    bool? isDeleted,
    bool clearProjectId = false,
    List<String>? tags,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      attachments: attachments ?? this.attachments,
      notebook: notebook ?? this.notebook,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      linkedTaskIds: linkedTaskIds ?? this.linkedTaskIds,
      linkedNoteIds: linkedNoteIds ?? this.linkedNoteIds,
      linkedGoalIds: linkedGoalIds ?? this.linkedGoalIds,
      isPinned: isPinned ?? this.isPinned,
      colorValue: colorValue ?? this.colorValue,
      emoji: emoji ?? this.emoji,
      isFavorite: isFavorite ?? this.isFavorite,
      isDeleted: isDeleted ?? this.isDeleted,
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
        'attachments': attachments.map((a) => a.toJson()).toList(),

        'notebook': notebook,
        'projectId': projectId,
        'linkedTaskIds': linkedTaskIds,
        'linkedNoteIds': linkedNoteIds,
        'linkedGoalIds': linkedGoalIds,
        'tags': tags,
        'isPinned': isPinned,
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
        'colorValue': colorValue,
        'emoji': emoji,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'],
        title: json['title'],
        content: json['content'] ?? '',
        attachments: (json['attachments'] as List<dynamic>?)
                ?.map((a) =>
                    NoteAttachment.fromJson(Map<String, dynamic>.from(a)))
                .toList() ??
            [],
        notebook: json['notebook'] ?? 'General',
        projectId: json['projectId'],
        linkedTaskIds: List<String>.from(json['linkedTaskIds'] ?? []),
        linkedNoteIds: List<String>.from(json['linkedNoteIds'] ?? []),
        linkedGoalIds: List<String>.from(json['linkedGoalIds'] ?? []),
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        isPinned: json['isPinned'] ?? false,
        colorValue: json['colorValue'] ?? 0xFF1E1E2E,
        emoji: json['emoji'] ?? '📝',
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

class NoteAttachment {
  final String id;
  final String fileName;
  final String path;
  final int size;

  NoteAttachment({
    required this.id,
    required this.fileName,
    required this.path,
    required this.size,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoteAttachment &&
          id == other.id &&
          fileName == other.fileName &&
          path == other.path &&
          size == other.size;

  @override
  int get hashCode => Object.hash(id, fileName, path, size);

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'path': path,
        'size': size,
      };

  factory NoteAttachment.fromJson(Map<String, dynamic> json) => NoteAttachment(
        id: json['id'],
        fileName: json['fileName'],
        path: json['path'],
        size: json['size'] ?? 0,
      );
}
