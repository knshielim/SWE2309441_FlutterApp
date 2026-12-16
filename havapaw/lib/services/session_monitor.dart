import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notices when the user is signed out without pressing Log out (for example because Firebase
/// rejected the saved session), so it can be told apart from the app's data being wiped by a
/// reinstall, which clears this record too.
class SessionMonitor {
  static const _lastUidKey = 'session_last_uid';
  static const _manualKey = 'session_signed_out_by_user';
  static const _unexpectedKey = 'session_unexpected_signout_at';

  /// Call just before a deliberate sign-out (Log out, declining consent).
  static Future<void> markManualSignOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualKey, true);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  /// Call with every auth state change: the signed-in user's uid, or null when signed out.
  static Future<void> onAuthState(String? uid, {DateTime? now}) async {
    final at0 = now ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != null) {
        await prefs.setString(_lastUidKey, uid);
        await prefs.setBool(_manualKey, false);
        // A null event a moment before the saved user was restored is not a sign-out
        final at = DateTime.tryParse(prefs.getString(_unexpectedKey) ?? '');
        if (at != null && at0.difference(at).inSeconds < 10) {
          await prefs.remove(_unexpectedKey);
        }
        return;
      }
      final hadUser = prefs.getString(_lastUidKey) != null;
      final manual = prefs.getBool(_manualKey) ?? false;
      if (hadUser && !manual) {
        await prefs.setString(_unexpectedKey, at0.toIso8601String());
        debugPrint('SessionMonitor: signed out without pressing Log out');
      }
      await prefs.remove(_lastUidKey);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  /// When the last sign-out was not done by the user, or null.
  static Future<DateTime?> unexpectedSignOutTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DateTime.tryParse(prefs.getString(_unexpectedKey) ?? '');
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearUnexpected() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unexpectedKey);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }
}
