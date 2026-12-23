// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

enum TripStatus { pending, inProgress, completed, cancelled }

class Trip extends BrainItem {
  final String title;
  final String description;
  final String destination;
  final double? latitude;
  final double? longitude;
  final DateTime? startDate;
  final DateTime? endDate;
  final TripStatus status;
  final List<String> photos;
  final String notes;
  final String? companion;
  final int? rating;
  final bool isArchived;

  Trip({
    required super.id,
    required this.title,
    this.description = '',
    this.destination = '',
    this.latitude,
    this.longitude,
    this.startDate,
    this.endDate,
    this.status = TripStatus.pending,
    this.photos = const [],
    this.notes = '',
    this.companion,
    this.rating,
    this.isArchived = false,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  bool get isOverdue =>
      endDate != null &&
      endDate!.isBefore(DateTime.now()) &&
      status != TripStatus.completed &&
      status != TripStatus.cancelled;

  bool get isActive =>
      status != TripStatus.completed && status != TripStatus.cancelled;

  bool get isUpcoming =>
      startDate != null && startDate!.isAfter(DateTime.now()) && status == TripStatus.pending;

  Trip copyWith({
    String? title,
    String? description,
    String? destination,
    double? latitude,
    double? longitude,
    DateTime? startDate,
    DateTime? endDate,
    TripStatus? status,
    List<String>? photos,
    String? notes,
    String? companion,
    int? rating,
    List<String>? tags,
    bool? isArchived,
    bool? isFavorite,
    bool? isDeleted,
    bool clearLatitude = false,
    bool clearLongitude = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
    bool clearCompanion = false,
    bool clearRating = false,
  }) {
    return Trip(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      destination: destination ?? this.destination,
      latitude: clearLatitude ? null : (latitude ?? this.latitude),
      longitude: clearLongitude ? null : (longitude ?? this.longitude),
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      status: status ?? this.status,
      photos: photos ?? this.photos,
      notes: notes ?? this.notes,
      companion: clearCompanion ? null : (companion ?? this.companion),
      rating: clearRating ? null : (rating ?? this.rating),
      isArchived: isArchived ?? this.isArchived,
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
        'description': description,
        'destination': destination,
        'latitude': latitude,
        'longitude': longitude,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'status': status.name,
        'photos': photos,
        'notes': notes,
        'companion': companion,
        'rating': rating,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (isArchived) 'isArchived': isArchived,
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
        id: json['id'],
        title: json['title'],
        description: json['description'] ?? '',
        destination: json['destination'] ?? '',
        latitude: jsonDouble(json['latitude']),
        longitude: jsonDouble(json['longitude']),
        startDate: json['startDate'] != null ? DateTime.parse(json['startDate']) : null,
        endDate: json['endDate'] != null ? DateTime.parse(json['endDate']) : null,
        status: _tripStatusFromJson(json['status']),
        photos: List<String>.from(json['photos'] ?? []),
        notes: json['notes'] ?? '',
        companion: json['companion'],
        rating: json['rating'],
        isArchived: json['isArchived'] ?? false,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

TripStatus _tripStatusFromJson(Object? value) {
  if (value is String) {
    for (final s in TripStatus.values) {
      if (s.name == value) return s;
    }
  }
  if (value is int && value >= 0 && value < TripStatus.values.length) {
    return TripStatus.values[value];
  }
  return TripStatus.pending;
}
