// Schedules phone notifications for medication reminders.
//
// Every medication has reminder times (minutes after midnight). This service
// watches the user's medications and keeps the phone's scheduled
// notifications in step: one notification per dose for the next 30 days.
// The list is rebuilt whenever a medication changes and every time the app
// starts, so reminders keep rolling forward while the app is used.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/medication.dart';

/// One dose to remind about.
class MedicationDose {
  final DateTime time;
  final Medication medication;

  const MedicationDose(this.time, this.medication);
}

class MedicationReminderService {
  MedicationReminderService._();

  /// Setting in Notification settings that turns all reminders on or off.
  static const prefKey = 'medication_reminders';
  static const _idsKey = 'medication_reminder_ids';

  /// How far ahead reminders are scheduled.
  static const daysAhead = 30;

  /// Android allows about 500 scheduled alarms per app; stay well below it.
  static const maxScheduled = 400;

  /// Notification ids used for reminders start here, away from the ids
  /// used by other HavaPaw notifications (0 – 99999).
  static const _firstId = 200000;

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  static String? _uid;
  static List<Medication> _latest = const [];
  static Future<void> _queue = Future.value();

  /// Doses of [m] that are after [now], within the next [days] days.
  static List<DateTime> upcoming(Medication m, DateTime now, {int days = daysAhead}) {
    if (!m.isActive || m.reminderTimes.isEmpty) return const [];
    final times = [...m.reminderTimes]..sort();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(m.startDate.year, m.startDate.month, m.startDate.day);
    final end = m.endDate == null ? null : DateTime(m.endDate!.year, m.endDate!.month, m.endDate!.day);
    final out = <DateTime>[];
    for (var d = 0; d < days; d++) {
      final day = DateTime(today.year, today.month, today.day + d);
      if (day.isBefore(start)) continue;
      if (end != null && day.isAfter(end)) break;
      if (m.weekly && day.weekday != start.weekday) continue;
      for (final t in times) {
        final at = DateTime(day.year, day.month, day.day, t ~/ 60, t % 60);
        if (at.isAfter(now)) out.add(at);
      }
    }
    return out;
  }

  /// All doses of all medications, soonest first, capped at [limit].
  static List<MedicationDose> plan(List<Medication> meds, DateTime now, {int limit = maxScheduled}) {
    final doses = [
      for (final m in meds)
        for (final t in upcoming(m, now)) MedicationDose(t, m),
    ]..sort((a, b) => a.time.compareTo(b.time));
    return doses.length > limit ? doses.sublist(0, limit) : doses;
  }

  /// Starts keeping reminders in step with the signed-in user's medications.
  static void watch(String uid) {
    if (_uid == uid && _sub != null) return;
    _sub?.cancel();
    _uid = uid;
    _sub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('medications')
        .snapshots()
        .listen(
      (snap) {
        _latest = [for (final d in snap.docs) Medication.fromMap(d.data(), d.id)];
        _enqueue(() => _apply(uid, _latest));
      },
      onError: (Object e) => debugPrint('MedicationReminders: $e'),
    );
  }

  /// Stops watching and removes all scheduled reminders (used on sign-out).
  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _uid = null;
    _latest = const [];
    await _enqueue(_cancelScheduled);
  }

  /// Re-applies the reminders, e.g. after the on/off setting changes.
  static Future<void> refresh() {
    final uid = _uid;
    if (uid == null) return Future.value();
    return _enqueue(() => _apply(uid, _latest));
  }

  // Runs one update at a time so two quick changes cannot mix their ids.
  static Future<void> _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) => job()).catchError((Object e) => debugPrint('MedicationReminders: $e'));
    return _queue;
  }

  static Future<void> _cancelScheduled() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_idsKey) ?? const [];
    for (final id in ids) {
      await _plugin.cancel(int.parse(id));
    }
    await prefs.remove(_idsKey);
  }

  static Future<Map<String, String>> _petNames(String uid) async {
    try {
      final pets = await FirebaseFirestore.instance.collection('users').doc(uid).collection('pets').get();
      return {for (final p in pets.docs) p.id: '${p.data()['name'] ?? ''}'};
    } catch (e) {
      debugPrint('MedicationReminders: $e');
      return const {};
    }
  }

  static Future<void> _apply(String uid, List<Medication> meds) async {
    await _cancelScheduled();
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(prefKey) ?? true)) return;

    final doses = plan(meds, DateTime.now());
    if (doses.isEmpty) return;

    final names = await _petNames(uid);
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    var exact = false;
    try {
      exact = await android?.canScheduleExactNotifications() ?? false;
    } catch (_) {}

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'havapaw_medication',
        'Medication reminders',
        channelDescription: 'Reminders to give your pet its medication',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    final ids = <String>[];
    for (var i = 0; i < doses.length; i++) {
      final dose = doses[i];
      final m = dose.medication;
      final pet = names[m.petId] ?? '';
      final id = _firstId + i;
      try {
        await _plugin.zonedSchedule(
          id,
          pet.isEmpty ? 'med_reminder_title_nopet'.tr() : 'med_reminder_title'.tr(namedArgs: {'pet': pet}),
          'med_reminder_body'.tr(namedArgs: {'name': m.name, 'dosage': m.dosage}),
          // An exact moment in time, so the phone's time zone does not matter.
          tz.TZDateTime.from(dose.time, tz.UTC),
          details,
          androidScheduleMode:
              exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
        ids.add('$id');
      } catch (e) {
        debugPrint('MedicationReminders: could not schedule $id: $e');
      }
    }
    await prefs.setStringList(_idsKey, ids);
  }
}
