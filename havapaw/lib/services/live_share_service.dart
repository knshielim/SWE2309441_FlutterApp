import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// The live-location link sent to emergency contacts.
///
/// Turning emergency mode on creates liveShares/{token} (a random, unguessable id).
/// The liveLocation Cloud Function shows the pet's newest position to anyone who opens
/// the link, and stops as soon as emergency mode is switched off (active: false).
class LiveShareService {
  static const String baseUrl = 'https://us-central1-havapaw-11e23.cloudfunctions.net/liveLocation';

  static String urlFor(String token) => '$baseUrl?t=$token';

  static String newToken([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>>? _petDoc(String petId) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || petId.isEmpty) return null;
    return _db.collection('users').doc(uid).collection('pets').doc(petId);
  }

  /// Starts sharing and returns the token. Reuses the current link if one is already live.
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

  /// The live token for a pet, or null when emergency mode is off.
  static Future<String?> currentToken(String petId) async {
    final pet = _petDoc(petId);
    if (pet == null) return null;
    final t = (await pet.get()).data()?['emergencyShareToken'];
    return t is String && t.length == 32 ? t : null;
  }

  /// Stops sharing: the link shows "Location sharing has ended" from now on.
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
        // Removing the token from the pet below still ends the link (the page checks it)
        debugPrint('LiveShare: could not mark the share ended: $e');
      }
    }
    await pet.update({'emergencyShareToken': FieldValue.delete()});
  }

  /// Saves the phone's position on the share, used by the page while the collar has no GPS fix.
  /// Returns false when the phone's location is off or not allowed.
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
