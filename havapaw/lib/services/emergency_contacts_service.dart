import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// A person to tell in an emergency
class EmergencyContact {
  final String name;
  final String phone; // as typed

  const EmergencyContact({required this.name, required this.phone});

  // Number for SMS links
  String get smsNumber => phone.replaceAll(RegExp(r'[^\d+]'), '');

  // Number for WhatsApp links
  String get whatsappNumber {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    // Add the Malaysia code to local numbers
    if (!phone.trim().startsWith('+') && digits.startsWith('0')) digits = '6$digits';
    return digits;
  }

  // Turn into data for Firebase
  Map<String, dynamic> toMap() => {'name': name, 'phone': phone};

  // Make a contact from saved data
  static EmergencyContact? fromMap(Object? m) {
    if (m is! Map) return null;
    final name = (m['name'] ?? '').toString().trim();
    final phone = (m['phone'] ?? '').toString().trim();
    if (phone.isEmpty) return null;
    return EmergencyContact(name: name.isEmpty ? phone : name, phone: phone);
  }
}

// Saves emergency contacts on the user's account
class EmergencyContactsService {
  static const int maxContacts = 5;

  // The user's account in Firebase
  static DocumentReference<Map<String, dynamic>>? _userDoc() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  // Live list of contacts
  static Stream<List<EmergencyContact>> stream() {
    final doc = _userDoc();
    if (doc == null) return Stream.value(const []);
    return doc.snapshots().map((s) => parse(s.data()?['emergencyContacts']));
  }

  // Read the saved list
  static List<EmergencyContact> parse(Object? raw) {
    if (raw is! List) return const [];
    return raw.map(EmergencyContact.fromMap).whereType<EmergencyContact>().toList();
  }

  // Save the contacts
  static Future<void> save(List<EmergencyContact> contacts) async {
    final doc = _userDoc();
    if (doc == null) throw StateError('not_signed_in');
    await doc.set({'emergencyContacts': contacts.map((c) => c.toMap()).toList()}, SetOptions(merge: true));
  }
}
