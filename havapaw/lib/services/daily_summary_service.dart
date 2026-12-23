import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/daily_summary.dart';

// Reads the daily totals
class DailySummaryService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Last days of totals for a pet, oldest first
  static Stream<List<DailySummary>> streamForPet(String petId, {int days = 60}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || petId.isEmpty) return Stream.value([]);

    return _db
        .collection('users')
        .doc(uid)
        .collection('pets')
        .doc(petId)
        .collection('dailyStats')
        .snapshots()
        .map((snapshot) {
      // Sort here, since sorting in Firestore failed on some projects
      final all = snapshot.docs.map((doc) => DailySummary.fromMap(doc.data(), doc.id)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      return all.length > days ? all.sublist(all.length - days) : all;
    });
  }
}
