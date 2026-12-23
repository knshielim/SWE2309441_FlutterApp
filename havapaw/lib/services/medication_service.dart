import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/medication.dart';

// Adds, reads, changes and deletes medications
class MedicationService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // The signed-in user's ID
  static String get _uid => _auth.currentUser!.uid;

  // Where the user's medications are saved
  static CollectionReference get _medicationsRef =>
      _db.collection('users').doc(_uid).collection('medications');

  // Add a medication
  static Future<void> addMedication(Medication medication) async {
    await _medicationsRef.add({
      ...medication.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Medications for a pet
  static Stream<QuerySnapshot> getMedicationsForPetStream(String petId) {
    return _medicationsRef.where('petId', isEqualTo: petId).snapshots();
  }

  // Change a medication
  static Future<void> updateMedication(
    String medicationId,
    Map<String, dynamic> data,
  ) async {
    await _medicationsRef.doc(medicationId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete a medication
  static Future<void> deleteMedication(String medicationId) async {
    await _medicationsRef.doc(medicationId).delete();
  }

  // Turn a medication reminder on or off
  static Future<void> toggleMedicationStatus(
    String medicationId,
    bool isActive,
  ) async {
    await _medicationsRef.doc(medicationId).update({'isActive': isActive});
  }
}
