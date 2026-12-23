// Sets phone reminders for medications, 30 days ahead, and updates them when a medication changes
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/medication.dart';

// One dose to remind about
class MedicationDose {
  final DateTime time;
  final Medication medication;

  const MedicationDose(this.time, this.medication);
}

// Keeps medication reminders up to date
class MedicationReminderService {
  MedicationReminderService._();

  // Setting that turns all reminders on or off
  static const prefKey = 'medication_reminders';
  static const _idsKey = 'medication_reminder_ids';

  // How many days ahead to set reminders
  static const daysAhead = 30;

  // Stay well under Android's limit of about 500 alarms
  static const maxScheduled = 400;

  // Reminder IDs start here, away from other notifications
  static const _firstId = 200000;

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  static String? _uid;
  static List<Medication> _latest = const [];
  static Future<void> _queue = Future.value();

  // Next doses of a medication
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

  // All upcoming doses, soonest first
  static List<MedicationDose> plan(List<Medication> meds, DateTime now, {int limit = maxScheduled}) {
    final doses = [
      for (final m in meds)
        for (final t in upcoming(m, now)) MedicationDose(t, m),
    ]..sort((a, b) => a.time.compareTo(b.time));
    return doses.length > limit ? doses.sublist(0, limit) : doses;
  }

  // Start keeping reminders up to date for this user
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

  // Stop and remove all reminders (on log out)
  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _uid = null;
    _latest = const [];
    await _enqueue(_cancelScheduled);
  }

  // Set the reminders again
  static Future<void> refresh() {
    final uid = _uid;
    if (uid == null) return Future.value();
    return _enqueue(() => _apply(uid, _latest));
  }

  // Do one update at a time
  static Future<void> _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) => job()).catchError((Object e) => debugPrint('MedicationReminders: $e'));
    return _queue;
  }

  // Remove the reminders that are set
  static Future<void> _cancelScheduled() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_idsKey) ?? const [];
    for (final id in ids) {
      await _plugin.cancel(int.parse(id));
    }
    await prefs.remove(_idsKey);
  }

  // Pet names, for the reminder text
  static Future<Map<String, String>> _petNames(String uid) async {
    try {
      final pets = await FirebaseFirestore.instance.collection('users').doc(uid).collection('pets').get();
      return {for (final p in pets.docs) p.id: '${p.data()['name'] ?? ''}'};
    } catch (e) {
      debugPrint('MedicationReminders: $e');
      return const {};
    }
  }

  // Set reminders for all medications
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
          // Exact time, whatever the phone's time zone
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
