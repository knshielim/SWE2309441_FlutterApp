import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/collar_data.dart';
import 'live_share_service.dart';

/// The collar's most recent GPS position.
class PetLocation {
  final double latitude;
  final double longitude;
  final DateTime time;
  const PetLocation(this.latitude, this.longitude, this.time);

  String get mapsUrl =>
      'https://maps.google.com/?q=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
}

// Emergency status levels
enum EmergencyLevel {
  none,
  warning,
  critical,
}

/// Emergency mode for a lost or seriously unwell pet.
///
/// It marks the pet as in an emergency (stored on the pet's document, so every
/// device signed in to the account sees it) and finds the collar's last GPS
/// position. Turning it on also starts a live-location link (see LiveShareService) that the
/// owner sends to their emergency contacts by SMS or WhatsApp; turning it off ends the link.
/// The app cannot send an SMS by itself, so the owner taps send for each contact.
class EmergencyModeService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static DocumentReference<Map<String, dynamic>>? _petDoc(String petId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || petId.isEmpty) return null;
    return _db.collection('users').doc(uid).collection('pets').doc(petId);
  }

  /// Turns emergency mode on. Throws if it could not be saved.
  /// Returns false when emergency mode is on but the live-location link could not be
  /// created (the share sheet then sends the last known position instead).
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

  /// Turns emergency mode off. Throws if it could not be saved.
  static Future<void> deactivateEmergencyMode(String petId) async {
    final doc = _petDoc(petId);
    if (doc == null) throw StateError('not_signed_in');
    // End the link first, so contacts stop seeing the location. If that fails the
    // owner must know, so the error is passed on and emergency mode stays on.
    await LiveShareService.stop(petId);
    await doc.update({
      'emergencyMode': false,
      'emergencyLevel': null,
      'emergencyDeactivatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Looks back through the pet's recent readings for the latest one that had a GPS fix.
  /// Returns null when the collar has not had a fix (e.g. it has only been used indoors).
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

  /// Live emergency status for a pet.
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
