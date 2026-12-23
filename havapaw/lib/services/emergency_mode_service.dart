import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/collar_data.dart';
import 'live_share_service.dart';

// The collar's last GPS position
class PetLocation {
  final double latitude;
  final double longitude;
  final DateTime time;
  const PetLocation(this.latitude, this.longitude, this.time);

  // Google Maps link to this spot
  String get mapsUrl =>
      'https://maps.google.com/?q=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
}

// Emergency levels
enum EmergencyLevel {
  none,
  warning,
  critical,
}

// Emergency mode for a lost or very sick pet. It marks the pet as in an emergency, finds its last GPS
// position and starts a live location link to send to emergency contacts.
class EmergencyModeService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // The pet's record in Firebase
  static DocumentReference<Map<String, dynamic>>? _petDoc(String petId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || petId.isEmpty) return null;
    return _db.collection('users').doc(uid).collection('pets').doc(petId);
  }

  // Turn emergency mode on. Returns false if the live link could not be made
  static Future<bool> activateEmergencyMode({
    required String petId,
    required EmergencyLevel level,
    required CollarData? currentData,
    String petName = '',
  }) async {
    final doc = _petDoc(petId);
    if (doc == null) throw StateError('not_signed_in');
    final hasFix = currentData?.latitude != null && currentData?.longitude != null;
    await doc.update({
      'emergencyMode': true,
      'emergencyLevel': level.name,
      'emergencyActivatedAt': FieldValue.serverTimestamp(),
      if (hasFix)
        'lastKnownLocation': {
          'latitude': currentData!.latitude,
          'longitude': currentData.longitude,
          'timestamp': currentData.timestamp.toIso8601String(),
        },
    });
    try {
      await LiveShareService.start(petId: petId, petName: petName);
      return true;
    } catch (e) {
      debugPrint('Emergency mode is on, but the live link failed: $e');
      return false;
    }
  }

  // Turn emergency mode off
  static Future<void> deactivateEmergencyMode(String petId) async {
    final doc = _petDoc(petId);
    if (doc == null) throw StateError('not_signed_in');
    // Stop the live link first so contacts stop seeing the location
    await LiveShareService.stop(petId);
    await doc.update({
      'emergencyMode': false,
      'emergencyLevel': null,
      'emergencyDeactivatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Find the last reading with a GPS position, or null if there is none
  static Future<PetLocation?> findLastKnownLocation(String petId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .where('petId', isEqualTo: petId)
        .orderBy('timestamp', descending: true)
        .limit(300)
        .get();
    for (final doc in snapshot.docs) {
      final data = CollarData.fromMap(doc.data(), doc.id);
      final lat = data.latitude;
      final lng = data.longitude;
      if (lat == null || lng == null) continue;
      if (lat == 0 && lng == 0) continue;
      if (lat.abs() > 90 || lng.abs() > 180) continue;
      return PetLocation(lat, lng, data.timestamp);
    }
    return null;
  }

  // Live emergency status for a pet
  static Stream<Map<String, dynamic>> getEmergencyStatus(String petId) {
    final doc = _petDoc(petId);
    if (doc == null) return Stream.value({});
    return doc.snapshots().map((snapshot) {
      final data = snapshot.data();
      return {
        'emergencyMode': data?['emergencyMode'] ?? false,
        'emergencyLevel': data?['emergencyLevel'],
      };
    });
  }
}
