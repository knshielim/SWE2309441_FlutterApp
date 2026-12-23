import 'package:cloud_firestore/cloud_firestore.dart';

// A safe zone on the map
class Geofence {
  final String? id;
  final String petId;
  final String name;
  final double latitude;
  final double longitude;
  final double radius; // metres
  final bool isActive;
  final DateTime createdAt;

  Geofence({
    this.id,
    required this.petId,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radius,
    this.isActive = true,
    required this.createdAt,
  });

  // Turn into data for Firebase
  Map<String, dynamic> toMap() {
    return {
      'petId': petId,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  // Make a safe zone from Firebase data
  factory Geofence.fromMap(Map<String, dynamic> map, String docId) {
    return Geofence(
      id: docId,
      petId: map['petId'] ?? '',
      name: map['name'] ?? 'Safe Zone',
      latitude: (map['latitude'] ?? 0.0).toDouble(),
      longitude: (map['longitude'] ?? 0.0).toDouble(),
      radius: (map['radius'] ?? 100.0).toDouble(),
      isActive: map['isActive'] ?? true,
      createdAt: _parseDate(map['createdAt']),
    );
  }

  // Read the created date (old and new zones save it differently)
  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }
}
