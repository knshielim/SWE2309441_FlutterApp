import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/pet.dart';

// Adds, reads, changes and deletes pets
class PetService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // The signed-in user's ID
  static String get _uid => _auth.currentUser!.uid;

  // Where the user's pets are saved
  static CollectionReference get _petsRef =>
      _db.collection('users').doc(_uid).collection('pets');

  // Add a pet
  static Future<void> addPet(Pet pet) async {
    await _petsRef.add({
      ...pet.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Live list of the user's pets
  static Stream<QuerySnapshot> getPetsStream() {
    return _petsRef.orderBy('createdAt', descending: false).snapshots();
  }

  // Change a pet's details
  static Future<void> updatePet(String petId, Map<String, dynamic> data) async {
    await _petsRef.doc(petId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete a pet
  static Future<void> deletePet(String petId) async {
    await _petsRef.doc(petId).delete();
  }

  // Get one pet
  static Future<Pet?> getPetById(String petId) async {
    final doc = await _petsRef.doc(petId).get();
    if (!doc.exists) return null;
    return Pet.fromMap(doc.data() as Map<String, dynamic>, doc.id);
  }
}
