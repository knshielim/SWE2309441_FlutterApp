import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/models/medication.dart';
import 'package:havapaw/services/medication_reminder_service.dart';

Medication _med({
  List<int> times = const [8 * 60, 20 * 60],
  DateTime? start,
  DateTime? end,
  bool active = true,
  bool weekly = false,
  String name = 'Antibiotic',
}) =>
    Medication(
      id: name,
      petId: 'peach',
      name: name,
      dosage: '1 tablet',
      frequency: 'Twice daily',
      startDate: start ?? DateTime(2026, 12, 1),
      endDate: end,
      reminderTimes: times,
      isActive: active,
      weekly: weekly,
    );

void main() {
  final now = DateTime(2026, 12, 17, 12, 0); // Thursday, noon

  test('daily doses start with the next one after now', () {
    final doses = MedicationReminderService.upcoming(_med(), now, days: 2);
    expect(doses, [
      DateTime(2026, 12, 17, 20, 0),
      DateTime(2026, 12, 18, 8, 0),
      DateTime(2026, 12, 18, 20, 0),
    ]);
  });

  test('no doses before the start date or after the end date', () {
    final doses = MedicationReminderService.upcoming(
      _med(start: DateTime(2026, 12, 19), end: DateTime(2026, 12, 20)),
      now,
    );
    expect(doses.first, DateTime(2026, 12, 19, 8, 0));
    expect(doses.last, DateTime(2026, 12, 20, 20, 0));
    expect(doses.length, 4);
  });

  test('paused medications and medications without times are not reminded', () {
    expect(MedicationReminderService.upcoming(_med(active: false), now), isEmpty);
    expect(MedicationReminderService.upcoming(_med(times: const []), now), isEmpty);
  });

  test('weekly medication repeats on the start date weekday', () {
    // 1 Dec 2026 is a Tuesday
    final doses = MedicationReminderService.upcoming(_med(times: const [9 * 60], weekly: true), now, days: 14);
    expect(doses, [DateTime(2026, 12, 22, 9, 0), DateTime(2026, 12, 29, 9, 0)]);
    expect(doses.every((d) => d.weekday == DateTime.tuesday), isTrue);
  });

  test('plan merges all medications in time order and respects the limit', () {
    final plan = MedicationReminderService.plan(
      [_med(name: 'A', times: const [21 * 60]), _med(name: 'B', times: const [13 * 60])],
      now,
      limit: 3,
    );
    expect(plan.map((d) => d.medication.name), ['B', 'A', 'B']);
    expect(plan.first.time, DateTime(2026, 12, 17, 13, 0));
  });

  test('default times follow the chosen frequency', () {
    expect(Medication.defaultTimesFor('twice_daily'), [480, 1200]);
    expect(Medication.defaultTimesFor('every_8_hours'), [360, 840, 1320]);
    expect(Medication.defaultTimesFor('as_needed'), isEmpty);
    expect(Medication.formatTime(1230), '20:30');
  });

  test('reminder settings survive saving and loading', () {
    final m = _med(weekly: true);
    final back = Medication.fromMap(m.toMap(), 'x');
    expect(back.reminderTimes, [480, 1200]);
    expect(back.weekly, isTrue);
  });
}
