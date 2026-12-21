import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/services/session_monitor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('pressing Log out is not recorded as unexpected', () async {
    await SessionMonitor.onAuthState('u1');
    await SessionMonitor.markManualSignOut();
    await SessionMonitor.onAuthState(null);
    expect(await SessionMonitor.unexpectedSignOutTime(), isNull);
  });

  test('a sign-out without Log out is recorded', () async {
    final t = DateTime(2026, 12, 16, 10, 0);
    await SessionMonitor.onAuthState('u1', now: t);
    await SessionMonitor.onAuthState(null, now: t.add(const Duration(minutes: 30)));
    expect(await SessionMonitor.unexpectedSignOutTime(), t.add(const Duration(minutes: 30)));
  });

  test('a first start with nobody signed in is not recorded', () async {
    await SessionMonitor.onAuthState(null);
    expect(await SessionMonitor.unexpectedSignOutTime(), isNull);
  });

  test('a brief null before the saved user is restored is ignored', () async {
    final t = DateTime(2026, 12, 16, 10, 0);
    await SessionMonitor.onAuthState('u1', now: t);
    await SessionMonitor.onAuthState(null, now: t.add(const Duration(hours: 2)));
    await SessionMonitor.onAuthState('u1', now: t.add(const Duration(hours: 2, seconds: 2)));
    expect(await SessionMonitor.unexpectedSignOutTime(), isNull);
  });

  test('the sign-in history records what happened, newest first', () async {
    final t = DateTime(2026, 12, 21, 9, 0);
    await SessionMonitor.onAuthState('u1', now: t);
    await SessionMonitor.onAuthState(null, now: t.add(const Duration(hours: 1)));
    final h = await SessionMonitor.history();
    expect(h.map((e) => e.$2), ['Signed out by Firebase (Log out was not pressed)', 'Signed in']);
    expect(SessionMonitor.unexpected.value, t.add(const Duration(hours: 1)));
    await SessionMonitor.clearUnexpected();
    expect(SessionMonitor.unexpected.value, isNull);
  });

  test('the history keeps only the newest entries', () async {
    for (var i = 0; i < SessionMonitor.maxLogEntries + 5; i++) {
      await SessionMonitor.log('e$i');
    }
    final h = await SessionMonitor.history();
    expect(h.length, SessionMonitor.maxLogEntries);
    expect(h.first.$2, 'e${SessionMonitor.maxLogEntries + 4}');
  });
}
