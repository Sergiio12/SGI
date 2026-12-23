// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'brain_item.dart';

/// The point in time the declared holdings describe. Movements after
/// [valuedAt] are added to (or subtracted from) the declared total, so the
/// current patrimony changes with the ledger without rewriting the holdings.
class PatrimonySnapshot extends BrainItem {
  final DateTime valuedAt;

  PatrimonySnapshot({
    required super.id,
    required this.valuedAt,
    super.tags = const [],
    super.isFavorite = false,
    required super.createdAt,
    required super.updatedAt,
  });

  PatrimonySnapshot copyWith({
    DateTime? valuedAt,
    DateTime? updatedAt,
    List<String>? tags,
    bool? isFavorite,
  }) {
    return PatrimonySnapshot(
      id: id,
      valuedAt: valuedAt ?? this.valuedAt,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'valuedAt': valuedAt.toIso8601String(),
    'tags': tags,
    'isFavorite': isFavorite,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory PatrimonySnapshot.fromJson(Map<String, dynamic> json) =>
      PatrimonySnapshot(
        id: json['id'],
        valuedAt: DateTime.parse(json['valuedAt']),
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}
