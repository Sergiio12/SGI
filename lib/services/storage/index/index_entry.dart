// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';

@immutable
class IndexEntry {
  final String id;
  final String type;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  const IndexEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  factory IndexEntry.fromJson(Map<String, dynamic> json) {
    return IndexEntry(
      id: json['id'] as String,
      type: json['type'] as String,
      title: json['title'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
}
