import 'package:flutter/foundation.dart';
import 'package:easy_localization/easy_localization.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

/// Notices when the user is signed out without pressing Log out (for example because Firebase
/// rejected the saved session), so it can be told apart from the app's data being wiped by a
/// reinstall, which clears this record too.
class SessionMonitor {
  static const _logKey = 'session_log';
  static const maxLogEntries = 40;

  /// Set as soon as an unexpected sign-out is noticed, so the login page can show it
  /// even if it opened a moment before the record was saved.
  static final ValueNotifier<DateTime?> unexpected = ValueNotifier(null);

  /// Adds a line to the sign-in history on this phone (newest last).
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

  /// The sign-in history, newest first, as (time, event) pairs.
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

  /// True when this start is the first after the app was removed and installed again.
  /// Android can bring back the app's settings from a backup, but never the sign-in.
  static bool reinstalledThisStart = false;

  /// Records how the app started: whether a sign-in was kept, and whether the app was
  /// installed again or updated since the last start (times from Android, or null).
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

  /// Call just before a deliberate sign-out (Log out, declining consent).
  static Future<void> markManualSignOut({String? email}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualKey, true);
      await log('Log out pressed${email == null ? '' : ' ($email)'}');
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }

  /// Call with every auth state change: the signed-in user's uid, or null when signed out.
  static Future<void> onAuthState(String? uid, {String? email, DateTime? now}) async {
    final at0 = now ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (uid != null) {
        if (prefs.getString(_lastUidKey) != uid) await log('Signed in${email == null ? '' : ' as $email'}', now: at0);
        await prefs.setString(_lastUidKey, uid);
        await prefs.setBool(_manualKey, false);
        // A null event a moment before the saved user was restored is not a sign-out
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
      unexpected.value = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unexpectedKey);
    } catch (e) {
      debugPrint('SessionMonitor: $e');
    }
  }
}
