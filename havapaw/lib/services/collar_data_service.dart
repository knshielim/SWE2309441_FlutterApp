import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/collar_data.dart';

// Reads and saves collar readings
class CollarDataService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Latest reading for a pet
  static Stream<CollarData?> getLatestCollarDataForPet(String petId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);

    return _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .where('petId', isEqualTo: petId)
        .orderBy('timestamp', descending: true)
        .limit(10)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      // Only readings from the collar
      final esp32Data = snapshot.docs
          .map((doc) => CollarData.fromMap(doc.data(), doc.id))
          .where((data) => data.deviceId.contains('ESP32'))
          .toList();
      
      if (esp32Data.isEmpty) return null;
      return esp32Data.first;
    });
  }

  // Latest reading for the user
  static Stream<CollarData?> getLatestCollarData() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);

    return _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      final doc = snapshot.docs.first;
      return CollarData.fromMap(doc.data(), doc.id);
    });
  }

  // Save a reading typed in by hand
  static Future<void> saveCollarData(CollarData collarData) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final dataToSave = {
      ...collarData.toMap(),
      'syncedAt': FieldValue.serverTimestamp(),
    };
    debugPrint('Saving to Firestore: $dataToSave');

    await _db.collection('users').doc(uid).collection('collarData').add(dataToSave);
  }

  // Recent readings for a pet
  static Stream<List<CollarData>> getCollarDataForPet(String petId, {int limit = 50}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .where('petId', isEqualTo: petId)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => CollarData.fromMap(doc.data(), doc.id))
          .where((data) => data.deviceId.contains('ESP32'))
          .toList();
    });
  }

  // Readings between two times
  static Stream<List<CollarData>> getCollarDataInRange(DateTime start, DateTime end) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(uid)
        .collection('collarData')
        .where('timestamp', isGreaterThanOrEqualTo: start.toIso8601String())
        .where('timestamp', isLessThanOrEqualTo: end.toIso8601String())
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => CollarData.fromMap(doc.data(), doc.id))
          .toList();
    });
  }
}
