import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../models/geofence.dart';

// Adds, reads, changes and deletes safe zones
class GeofenceService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // The signed-in user's ID
  static String get _uid => _auth.currentUser!.uid;

  // Where the user's safe zones are saved
  static CollectionReference get _geofencesRef =>
      _db.collection('users').doc(_uid).collection('geofences');

  // Add a safe zone
  static Future<void> addGeofence(Geofence geofence) async {
    await _geofencesRef.add({
      ...geofence.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Active safe zones for a pet
  static Stream<QuerySnapshot> getGeofencesForPetStream(String petId) {
    return _geofencesRef
        .where('petId', isEqualTo: petId)
        .where('isActive', isEqualTo: true)
        .snapshots();
  }

  // Safe zones for a pet, newest first
  static Stream<List<Geofence>> getGeofencesForPet(String petId) {
    return getGeofencesForPetStream(petId).map((snapshot) {
      final zones = snapshot.docs
          .map((doc) => Geofence.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      zones.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return zones;
    });
  }

  // Change a safe zone
  static Future<void> updateGeofence(
    String geofenceId,
    Map<String, dynamic> data,
  ) async {
    await _geofencesRef.doc(geofenceId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete a safe zone
  static Future<void> deleteGeofence(String geofenceId) async {
    await _geofencesRef.doc(geofenceId).delete();
  }

  // Turn a safe zone on or off
  static Future<void> toggleGeofenceStatus(String geofenceId, bool isActive) async {
    await _geofencesRef.doc(geofenceId).update({'isActive': isActive});
  }

  // Is the pet inside the safe zone?
  static bool isPetWithinGeofence(LatLng petLocation, Geofence geofence) {
    final distance = Geolocator.distanceBetween(
      petLocation.latitude,
      petLocation.longitude,
      geofence.latitude,
      geofence.longitude,
    );
    return distance <= geofence.radius;
  }
}
