import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';

// Reads the pet's GPS location
class PetLocationService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // How many recent readings to look through for a GPS position (300 = about 2.5 hours).
  // The collar only sends a position when its GPS has a fix, so indoors many readings have none.
  static const int searchReadings = 300;

  // Latest reading that has a GPS position, as (position, time)
  static Stream<(LatLng, DateTime?)?> lastFix(String petId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || petId.isEmpty) return Stream.value(null);
    return _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .where('petId', isEqualTo: petId)
        .orderBy('timestamp', descending: true)
        .limit(searchReadings)
        .snapshots()
        .map((snapshot) {
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final lat = (data['latitude'] as num?)?.toDouble();
        final lng = (data['longitude'] as num?)?.toDouble();
        if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) continue;
        if (lat == 0 && lng == 0) continue;
        if (lat.abs() > 90 || lng.abs() > 180) continue;
        final t = data['timestamp'];
        final time = t is Timestamp ? t.toDate() : (t is String ? DateTime.tryParse(t) : null);
        return (LatLng(lat, lng), time);
      }
      return null;
    });
  }

  // Latest location for a pet
  static Stream<LatLng?> getPetLocation(String petId) => lastFix(petId).map((f) => f?.$1);

  // When the location was last updated
  static Stream<DateTime?> getLocationTimestamp(String petId) => lastFix(petId).map((f) => f?.$2);
}
