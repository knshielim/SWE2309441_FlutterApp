import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Someone the owner wants to tell when their pet is lost or very unwell.
class EmergencyContact {
  final String name;
  final String phone; // as typed, e.g. +60 12-345 6789

  const EmergencyContact({required this.name, required this.phone});

  /// Digits only with the leading + kept, for sms: links.
  String get smsNumber => phone.replaceAll(RegExp(r'[^\d+]'), '');

  /// Digits only (country code, no +), as WhatsApp links need.
  String get whatsappNumber {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    // A local Malaysian number (01x...) gets the country code
    if (!phone.trim().startsWith('+') && digits.startsWith('0')) digits = '6$digits';
    return digits;
  }

  Map<String, dynamic> toMap() => {'name': name, 'phone': phone};

  static EmergencyContact? fromMap(Object? m) {
    if (m is! Map) return null;
    final name = (m['name'] ?? '').toString().trim();
    final phone = (m['phone'] ?? '').toString().trim();
    if (phone.isEmpty) return null;
    return EmergencyContact(name: name.isEmpty ? phone : name, phone: phone);
  }
}

/// Emergency contacts are kept on the user's own document: users/{uid}.emergencyContacts.
class EmergencyContactsService {
  static const int maxContacts = 5;

  static DocumentReference<Map<String, dynamic>>? _userDoc() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  static Stream<List<EmergencyContact>> stream() {
    final doc = _userDoc();
    if (doc == null) return Stream.value(const []);
    return doc.snapshots().map((s) => parse(s.data()?['emergencyContacts']));
  }

  static List<EmergencyContact> parse(Object? raw) {
    if (raw is! List) return const [];
    return raw.map(EmergencyContact.fromMap).whereType<EmergencyContact>().toList();
  }

  static Future<void> save(List<EmergencyContact> contacts) async {
    final doc = _userDoc();
    if (doc == null) throw StateError('not_signed_in');
    await doc.set({'emergencyContacts': contacts.map((c) => c.toMap()).toList()}, SetOptions(merge: true));
  }
}
