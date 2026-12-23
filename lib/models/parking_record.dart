// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/json_numbers.dart';
import 'brain_item.dart';

class ParkingRecord extends BrainItem {
  final double latitude;
  final double longitude;
  final String address;
  final DateTime parkedAt;
  final DateTime? leftAt;
  final String? notes;
  final String? photoUrl;
  final String? spotLabel;
  final String? vehiclePlate;
  final bool isActive;

  ParkingRecord({
    required super.id,
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.parkedAt,
    this.leftAt,
    this.notes,
    this.photoUrl,
    this.spotLabel,
    this.vehiclePlate,
    this.isActive = true,
    super.tags = const [],
    super.isFavorite = false,
    super.isDeleted = false,
    required super.createdAt,
    required super.updatedAt,
  });

  Duration get duration {
    final end = leftAt ?? DateTime.now();
    return end.difference(parkedAt);
  }

  String get formattedDuration {
    final d = duration;
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '$minutes min';
  }

  ParkingRecord copyWith({
    double? latitude,
    double? longitude,
    String? address,
    DateTime? parkedAt,
    DateTime? leftAt,
    String? notes,
    String? photoUrl,
    String? spotLabel,
    String? vehiclePlate,
    bool? isActive,
    List<String>? tags,
    bool? isFavorite,
    bool? isDeleted,
    bool clearLeftAt = false,
    bool clearNotes = false,
    bool clearPhotoUrl = false,
    bool clearSpotLabel = false,
    bool clearVehiclePlate = false,
  }) {
    return ParkingRecord(
      id: id,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      parkedAt: parkedAt ?? this.parkedAt,
      leftAt: clearLeftAt ? null : (leftAt ?? this.leftAt),
      notes: clearNotes ? null : (notes ?? this.notes),
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      spotLabel: clearSpotLabel ? null : (spotLabel ?? this.spotLabel),
      vehiclePlate: clearVehiclePlate ? null : (vehiclePlate ?? this.vehiclePlate),
      isActive: isActive ?? this.isActive,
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
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        'parkedAt': parkedAt.toIso8601String(),
        'leftAt': leftAt?.toIso8601String(),
        'notes': notes,
        'photoUrl': photoUrl,
        'spotLabel': spotLabel,
        'vehiclePlate': vehiclePlate,
        'isActive': isActive,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory ParkingRecord.fromJson(Map<String, dynamic> json) => ParkingRecord(
        id: json['id'],
        latitude: _requiredCoordinate(json['latitude'], 'latitude'),
        longitude: _requiredCoordinate(json['longitude'], 'longitude'),
        address: json['address'] ?? '',
        parkedAt: DateTime.parse(json['parkedAt']),
        leftAt: json['leftAt'] != null ? DateTime.parse(json['leftAt']) : null,
        notes: json['notes'],
        photoUrl: json['photoUrl'],
        spotLabel: json['spotLabel'],
        vehiclePlate: json['vehiclePlate'],
        isActive: json['isActive'] ?? true,
        tags: List<String>.from(json['tags'] ?? []),
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

double _requiredCoordinate(Object? value, String field) {
  final coordinate = jsonDouble(value);
  if (coordinate == null) {
    throw FormatException('Invalid parking $field.');
  }
  return coordinate;
}
