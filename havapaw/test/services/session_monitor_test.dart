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
    expect(h.map((e) => e.$2), [
      'Signed out by Firebase (Log out was not pressed)',
      'Was signed in since 21 Dec 09:00. Last good sign-in check: none. App was open.',
      'Signed in',
    ]);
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

  test('a changed install time is recorded as a reinstall that clears the sign-in', () async {
    SharedPreferences.setMockInitialValues({});
    final t = DateTime(2026, 12, 21, 16, 0);
    await SessionMonitor.logStart(signedIn: true, email: 'a@b.c', installedAt: t, updatedAt: t);
    await SessionMonitor.onAuthState('u1', email: 'a@b.c');
    final t2 = DateTime(2026, 12, 22, 15, 50);
    await SessionMonitor.logStart(signedIn: false, installedAt: t2, updatedAt: t2);
    expect(SessionMonitor.reinstalledThisStart, isTrue);
    await SessionMonitor.onAuthState(null);
    final events = (await SessionMonitor.history()).map((e) => e.$2).toList();
    expect(events.any((e) => e.startsWith('App was removed and installed again')), isTrue);
    expect(events.first, startsWith('Signed out because the app was installed again'));
    expect(events.any((e) => e == 'Signed in as a@b.c'), isTrue);
  });

  test('an update keeps the sign-in and is not a reinstall', () async {
    SharedPreferences.setMockInitialValues({});
    final t = DateTime(2026, 12, 21, 16, 0);
    await SessionMonitor.logStart(signedIn: true, installedAt: t, updatedAt: t);
    await SessionMonitor.logStart(signedIn: true, installedAt: t, updatedAt: t.add(const Duration(days: 1)));
    expect(SessionMonitor.reinstalledThisStart, isFalse);
    final events = (await SessionMonitor.history()).map((e) => e.$2).toList();
    expect(events.any((e) => e.startsWith('App updated at')), isTrue);
  });
}
