import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Remembers if the pet is out on a walk
class WalkStateService {
  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(false);
  static bool _isOnWalk = false;
  static const String _walkStateKey = 'is_on_walk';

  // Load the saved walk state
  static Future<void> loadWalkState() async {
    final prefs = await SharedPreferences.getInstance();
    _isOnWalk = prefs.getBool(_walkStateKey) ?? false;
    notifier.value = _isOnWalk;
  }

  // Start or end a walk
  static Future<void> setWalkState(bool isOnWalk) async {
    _isOnWalk = isOnWalk;
    notifier.value = isOnWalk;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_walkStateKey, isOnWalk);

    // The server checks this before sending a "left the safe zone" alert
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set({'onWalk': isOnWalk}, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Walk state: $e'); // non-fatal, logged for debugging
      }
    }
  }

  // Whether on a walk
  static bool get isOnWalk => _isOnWalk;

  // Switch walk on or off
  static Future<void> toggleWalkState() async {
    await setWalkState(!_isOnWalk);
  }
}
