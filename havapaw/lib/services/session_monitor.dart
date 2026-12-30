import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:easy_localization/easy_localization.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

// Keeps a sign-in history on this phone, to find out why a user was signed out
class SessionMonitor {
  static const _logKey = 'session_log';
  static const maxLogEntries = 40;

  // Set when an unexpected sign-out happens, so the login page can show it
  static final ValueNotifier<DateTime?> unexpected = ValueNotifier(null);

  // Add a line to the sign-in history
  static Future<void> log(String event, {DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = [...(prefs.getStringList(_logKey) ?? const <String>[])];
      list.add('${(now ?? DateTime.now()).toIso8601String()}|$event');
      if (list.length > maxLogEntries) list.removeRange(0, list.length - maxLogEntries);
      await prefs.setStringList(_logKey, list);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  // The sign-in history, newest first
  static Future<List<(DateTime, String)>> history() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final out = <(DateTime, String)>[];
      for (final line in (prefs.getStringList(_logKey) ?? const <String>[]).reversed) {
        final i = line.indexOf('|');
        final t = i > 0 ? DateTime.tryParse(line.substring(0, i)) : null;
        if (t != null) out.add((t, line.substring(i + 1)));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static const _installedKey = 'session_app_installed_at';
  static const _updatedKey = 'session_app_updated_at';

  // True if the app was removed and installed again (this always clears the sign-in)
  static bool reinstalledThisStart = false;

  // Note how the app started, and whether it was reinstalled or updated
  static Future<void> logStart({required bool signedIn, String? email, DateTime? installedAt, DateTime? updatedAt, DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fmt = DateFormat('d MMM HH:mm');
      final knownInstall = DateTime.tryParse(prefs.getString(_installedKey) ?? '');
      final knownUpdate = DateTime.tryParse(prefs.getString(_updatedKey) ?? '');
      reinstalledThisStart = installedAt != null && knownInstall != null && installedAt != knownInstall;
      if (reinstalledThisStart) {
        await log('App was removed and installed again at ${fmt.format(installedAt!)}. This always clears the sign-in.', now: now);
      } else if (updatedAt != null && knownUpdate != null && updatedAt != knownUpdate) {
        await log('App updated at ${fmt.format(updatedAt)} (sign-in kept)', now: now);
      }
      if (installedAt != null) await prefs.setString(_installedKey, installedAt.toIso8601String());
      if (updatedAt != null) await prefs.setString(_updatedKey, updatedAt.toIso8601String());
      await log(signedIn ? 'App started: still signed in${email == null ? '' : ' as $email'}' : 'App started: no saved sign-in on this phone', now: now);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  static const _lastUidKey = 'session_last_uid';
  static const _manualKey = 'session_signed_out_by_user';
  static const _unexpectedKey = 'session_unexpected_signout_at';

  // Call just before the user logs out on purpose
  static Future<void> markManualSignOut({String? email}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualKey, true);
      await log('Log out pressed${email == null ? '' : ' ($email)'}');
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  // Call whenever the user signs in or out
  static Future<void> onAuthState(String? uid, {String? email, DateTime? now}) async {
    final at0 = now ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != null) {
        if (prefs.getString(_lastUidKey) != uid) {
          await log('Signed in${email == null ? '' : ' as $email'}', now: at0);
          await prefs.setString(_signedInAtKey, at0.toIso8601String());
        }
        await prefs.setString(_lastUidKey, uid);
        await prefs.setBool(_manualKey, false);
        // A short gap while the saved user loads is not a sign-out
        final at = DateTime.tryParse(prefs.getString(_unexpectedKey) ?? '');
        if (at != null && at0.difference(at).inSeconds < 10) {
          await prefs.remove(_unexpectedKey);
          if (unexpected.value == at) unexpected.value = null;
        }
        return;
      }
      final hadUser = prefs.getString(_lastUidKey) != null;
      final manual = prefs.getBool(_manualKey) ?? false;
      if (hadUser && !manual) {
        unexpected.value = at0;
        // Extra details: how long the sign-in lasted and when the last check worked
        final fmt = DateFormat('d MMM HH:mm');
        final since = DateTime.tryParse(prefs.getString(_signedInAtKey) ?? '');
        final lastOk = DateTime.tryParse(prefs.getString(_lastOkKey) ?? '');
        if (since != null || lastOk != null) {
          await log(
              '${since == null ? '' : 'Was signed in since ${fmt.format(since)}. '}'
              'Last good sign-in check: ${lastOk == null ? 'none' : fmt.format(lastOk)}. '
              'App was ${appInBackground ? 'in the background' : 'open'}.',
              now: at0);
        }
        await log(
            reinstalledThisStart
                ? 'Signed out because the app was installed again (Log out was not pressed)'
                : 'Signed out by Firebase (Log out was not pressed)',
            now: at0);
        await prefs.setString(_unexpectedKey, at0.toIso8601String());
        debugPrint('SessionMonitor: signed out without pressing Log out');
      }
      await prefs.remove(_lastUidKey);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  // When the last unexpected sign-out happened
  static Future<DateTime?> unexpectedSignOutTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DateTime.tryParse(prefs.getString(_unexpectedKey) ?? '');
    } catch (_) {
      return null;
    }
  }

  // Clear the unexpected sign-out note
  static Future<void> clearUnexpected() async {
    try {
      unexpected.value = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unexpectedKey);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  // Set by the app when it goes to the background or comes back
  static bool appInBackground = false;

  static const _signedInAtKey = 'session_signed_in_at';
  static const _lastOkKey = 'session_last_check_ok';
  static DateTime? _lastCheck;
  static String? _lastError;

  // Ask Firebase to renew the sign-in now, and note the exact reason if it fails.
  // Runs when the app opens or comes back, at most every 15 minutes.
  static Future<void> checkSignIn({bool force = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final now = DateTime.now();
    if (!force && _lastCheck != null && now.difference(_lastCheck!) < const Duration(minutes: 15)) return;
    _lastCheck = now;
    String? error;
    try {
      await user.getIdToken(true).timeout(const Duration(seconds: 20));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastOkKey, now.toIso8601String());
      if (_lastError != null) await log('Sign-in check OK again');
      _lastError = null;
      return;
    } on FirebaseAuthException catch (e) {
      error = '${e.code}${e.message == null ? '' : ' (${e.message})'}';
    } on TimeoutException {
      error = 'timed out (no internet?)';
    } catch (e) {
      error = '$e';
    }
    // Only note a new kind of error, so the list does not fill up when offline
    if (error != _lastError) await log('Sign-in check failed: $error');
    _lastError = error;
  }
}
