// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

enum TagType { note, task, project, goal }

class Tag {
  final String id;
  final String name;
  final Color color;
  final TagType type;

  const Tag({
    required this.id,
    required this.name,
    this.color = Colors.blue,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color.toARGB32(),
        'type': type.name,
      };

  factory Tag.fromJson(Map<String, dynamic> json) => Tag(
        id: json['id'],
        name: json['name'],
        color: Color(json['color']),
        type: _parseTagType(json['type'] ?? 'note'),
      );

  static TagType _parseTagType(String str) {
    for (final t in TagType.values) {
      if (t.name == str || 'TagType.${t.name}' == str) return t;
    }
    return TagType.note;
  }

  Tag copyWith({String? name, Color? color, TagType? type}) => Tag(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        type: type ?? this.type,
      );

  /// Default tag names in the active language. Existing stores keep their
  /// documents; [TagsProvider] only migrates names that still equal one of the
  /// two built-in defaults.
  static List<Tag> localizedDefaultTagsForType(
    TagType type,
    AppLocalizations l10n,
  ) => defaultTagsForType(type).map((tag) => tag.copyWith(
        name: localizedDefaultTagName(tag.id, l10n) ?? tag.name,
      )).toList();

  static String? localizedDefaultTagName(String id, AppLocalizations l10n) =>
      switch (id) {
        'research' => l10n.defaultTagResearch,
        'personal' => l10n.defaultTagPersonal,
        'ideas' => l10n.defaultTagIdeas,
        'important' => l10n.defaultTagImportant,
        'urgent' => l10n.defaultTagUrgent,
        'blocked' => l10n.defaultTagBlocked,
        'inprogress' => l10n.defaultTagInProgress,
        'review' => l10n.defaultTagReview,
        'active' => l10n.defaultTagActive,
        'onhold' => l10n.defaultTagOnHold,
        'completed' => l10n.defaultTagCompleted,
        'archived' => l10n.defaultTagArchived,
        'shortterm' => l10n.defaultTagShortTerm,
        'longterm' => l10n.defaultTagLongTerm,
        'health' => l10n.defaultTagHealth,
        'learning' => l10n.defaultTagLearning,
        'project_launch' => l10n.projectTemplateLaunchTag,
        'project_learning' => l10n.projectTemplateLearningTag,
        'project_event' => l10n.projectTemplateEventTag,
        _ => null,
      };

  /// Stable ids used by the built-in project templates.
  static const String projectLaunchTagId = 'project_launch';
  static const String projectLearningTagId = 'project_learning';
  static const String projectEventTagId = 'project_event';
  static const List<String> projectTemplateTagIds = [
    projectLaunchTagId,
    projectLearningTagId,
    projectEventTagId,
  ];

  static List<Tag> defaultTagsForType(TagType type) {
    switch (type) {
      case TagType.note:
        return [
          const Tag(
              id: 'research',
              name: '🔍 Investigación',
              color: Colors.blue,
              type: TagType.note),
          const Tag(
              id: 'personal',
              name: '🏠 Personal',
              color: Colors.green,
              type: TagType.note),
          const Tag(
              id: 'ideas',
              name: '💡 Ideas',
              color: Colors.amber,
              type: TagType.note),
          const Tag(
              id: 'important',
              name: '⭐ Importante',
              color: Colors.orange,
              type: TagType.note),
        ];
      case TagType.task:
        return [
          const Tag(
              id: 'urgent',
              name: '🔥 Urgente',
              color: Colors.red,
              type: TagType.task),
          const Tag(
              id: 'blocked',
              name: '🚫 Bloqueado',
              color: Colors.grey,
              type: TagType.task),
          const Tag(
              id: 'inprogress',
              name: '⚙️ En progreso',
              color: Colors.blue,
              type: TagType.task),
          const Tag(
              id: 'review',
              name: '👁️ Revisar',
              color: Colors.purple,
              type: TagType.task),
        ];
      case TagType.project:
        return [
          const Tag(
              id: 'active',
              name: '✅ Activo',
              color: Colors.green,
              type: TagType.project),
          const Tag(
              id: 'onhold',
              name: '⏸️ En espera',
              color: Colors.amber,
              type: TagType.project),
          const Tag(
              id: 'completed',
              name: '🎉 Completado',
              color: Colors.teal,
              type: TagType.project),
          const Tag(
              id: 'archived',
              name: '📦 Archivado',
              color: Colors.grey,
              type: TagType.project),
          const Tag(
              id: projectLaunchTagId,
              name: 'Lanzamiento',
              color: Colors.blue,
              type: TagType.project),
          const Tag(
              id: projectLearningTagId,
              name: 'Aprendizaje',
              color: Colors.purple,
              type: TagType.project),
          const Tag(
              id: projectEventTagId,
              name: 'Evento',
              color: Colors.pink,
              type: TagType.project),
        ];
      case TagType.goal:
        return [
          const Tag(
              id: 'shortterm',
              name: '🎯 Corto plazo',
              color: Colors.blue,
              type: TagType.goal),
          const Tag(
              id: 'longterm',
              name: '🏔️ Largo plazo',
              color: Colors.purple,
              type: TagType.goal),
          const Tag(
              id: 'health',
              name: '💪 Salud',
              color: Colors.red,
              type: TagType.goal),
          const Tag(
              id: 'learning',
              name: '📚 Aprendizaje',
              color: Colors.orange,
              type: TagType.goal),
        ];
    }
  }
}
