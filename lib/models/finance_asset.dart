// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

/// How a holding is kept. The order is the display order in the patrimony list.
enum AssetKind { cash, bank, investment, property, other }

class FinanceAsset extends BrainItem {
  final String name;
  final AssetKind kind;

  /// Bank, broker, home safe... Empty when the user does not say.
  final String place;
  final double amount;
  final String notes;

  FinanceAsset({
    required super.id,
    required this.name,
    required this.kind,
    this.place = '',
    required this.amount,
    this.notes = '',
    super.tags = const [],
    super.isFavorite = false,
    required super.createdAt,
    required super.updatedAt,
  });

  FinanceAsset copyWith({
    String? name,
    AssetKind? kind,
    String? place,
    double? amount,
    String? notes,
    List<String>? tags,
    bool? isFavorite,
  }) {
    return FinanceAsset(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      place: place ?? this.place,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'place': place,
    'amount': amount,
    'notes': notes,
    'tags': tags,
    'isFavorite': isFavorite,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory FinanceAsset.fromJson(Map<String, dynamic> json) => FinanceAsset(
    id: json['id'],
    name: json['name'] as String? ?? '',
    kind: AssetKind.values.firstWhere(
      (value) => value.name == json['kind'],
      orElse: () => AssetKind.other,
    ),
    place: json['place'] as String? ?? '',
    amount: _readAmount(json['amount']),
    notes: json['notes'] as String? ?? '',
    tags: List<String>.from(json['tags'] ?? []),
    isFavorite: json['isFavorite'] ?? false,
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: DateTime.parse(json['updatedAt']),
  );

  /// One corrupt amount must not drop the whole holding: clamp it to zero.
  static double _readAmount(Object? raw) {
    final value = jsonDouble(raw) ?? 0;
    return value >= 0 ? value : 0;
  }
}
