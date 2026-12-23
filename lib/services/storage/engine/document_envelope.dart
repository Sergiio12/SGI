// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import '../storage_config.dart';

@immutable
class DocumentEnvelope {
  final String id;
  final String type;
  final int schemaVersion;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<String, dynamic> data;

  const DocumentEnvelope({
    required this.id,
    required this.type,
    this.schemaVersion = StorageConfig.currentSchemaVersion,
    required this.createdAt,
    required this.updatedAt,
    required this.data,
  });

  factory DocumentEnvelope.fromJson(Map<String, dynamic> json) {
    return DocumentEnvelope(
      id: json['id'] as String,
      type: json['type'] as String,
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      data: Map<String, dynamic>.from(json['data'] as Map),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'schemaVersion': schemaVersion,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'data': data,
      };

  DocumentEnvelope copyWith({
    String? id,
    String? type,
    int? schemaVersion,
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, dynamic>? data,
  }) {
    return DocumentEnvelope(
      id: id ?? this.id,
      type: type ?? this.type,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      data: data ?? this.data,
    );
  }
}
