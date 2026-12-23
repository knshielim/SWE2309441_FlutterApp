import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

// The live location link sent to emergency contacts. It works while emergency mode is on and stops when it is
// turned off.
class LiveShareService {
  static const String baseUrl = 'https://us-central1-havapaw-11e23.cloudfunctions.net/liveLocation';

  // The link for a code
  static String urlFor(String token) => '$baseUrl?t=$token';

  // Make a random code that cannot be guessed
  static String newToken([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  // Firebase database
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  // The pet's record in Firebase
  static DocumentReference<Map<String, dynamic>>? _petDoc(String petId) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || petId.isEmpty) return null;
    return _db.collection('users').doc(uid).collection('pets').doc(petId);
  }

  // Start sharing and return the code (reuse the current one if there is one)
  static Future<String> start({required String petId, required String petName}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final pet = _petDoc(petId);
    if (uid == null || pet == null) throw StateError('not_signed_in');
    final existing = (await pet.get()).data()?['emergencyShareToken'];
    if (existing is String && existing.length == 32) return existing;

    final token = newToken();
    await _db.collection('liveShares').doc(token).set({
      'uid': uid,
      'petId': petId,
      'petName': petName,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await pet.update({'emergencyShareToken': token});
    return token;
  }

  // The current code, or null if not sharing
  static Future<String?> currentToken(String petId) async {
    final pet = _petDoc(petId);
    if (pet == null) return null;
    final t = (await pet.get()).data()?['emergencyShareToken'];
    return t is String && t.length == 32 ? t : null;
  }

  // Stop sharing
  static Future<void> stop(String petId) async {
    final pet = _petDoc(petId);
    if (pet == null) return;
    final token = await currentToken(petId);
    if (token != null) {
      try {
        await _db.collection('liveShares').doc(token).update({
          'active': false,
          'endedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        // The link still stops because the code is removed below
        debugPrint('LiveShare: could not mark the share ended: $e');
      }
    }
    await pet.update({'emergencyShareToken': FieldValue.delete()});
  }

  // Save the phone's location for the link when the collar has no GPS
  static Future<bool> savePhonePosition(String token) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return false;
      final p = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      await _db.collection('liveShares').doc(token).update({
        'phone': {'latitude': p.latitude, 'longitude': p.longitude, 'at': DateTime.now().toUtc().toIso8601String()},
      });
      return true;
    } catch (e) {
      debugPrint('LiveShare: phone position failed: $e');
      return false;
    }
  }
}
