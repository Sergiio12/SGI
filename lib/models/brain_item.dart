// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/// Clase base para todos los items del segundo cerebro
abstract class BrainItem {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> tags;
  final bool isFavorite;
  final bool isDeleted;

  BrainItem({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.tags = const [],
    this.isFavorite = false,
    this.isDeleted = false,
  });

  Map<String, dynamic> toJson();
}
