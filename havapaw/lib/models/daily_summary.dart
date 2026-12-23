import 'collar_data.dart';
import 'collar_wear.dart';

// One day's totals for a pet
class DailySummary {
  static const int restingStepsCutoff = 150;

  final String date; // day, as YYYY-MM-DD
  final int stepsSum;
  final int stepsN;
  final double restHrSum;
  final int restHrN;
  final int activeN; // readings where the pet was moving
  final int offBodyN; // readings while the collar was off

  // The collar sends a reading every 30 seconds
  static const double minutesPerReading = 0.5;

  const DailySummary({
    required this.date,
    this.stepsSum = 0,
    this.stepsN = 0,
    this.restHrSum = 0,
    this.restHrN = 0,
    this.activeN = 0,
    this.offBodyN = 0,
  });

  // Minutes the pet was active
  int get activeMinutes => (activeN * minutesPerReading).round();

  // Average steps per reading
  double? get avgStepsPerReading => stepsN > 0 ? stepsSum / stepsN : null;

  // Average heart rate while resting
  double? get restingHeartRate => restHrN > 0 ? restHrSum / restHrN : null;

  factory DailySummary.fromMap(Map<String, dynamic> map, String docId) {
    return DailySummary(
      date: (map['date'] as String?) ?? docId,
      stepsSum: (map['stepsSum'] as num?)?.toInt() ?? 0,
      stepsN: (map['stepsN'] as num?)?.toInt() ?? 0,
      restHrSum: (map['restHrSum'] as num?)?.toDouble() ?? 0,
      restHrN: (map['restHrN'] as num?)?.toInt() ?? 0,
      activeN: (map['activeN'] as num?)?.toInt() ?? 0,
      offBodyN: (map['offBodyN'] as num?)?.toInt() ?? 0,
    );
  }

  // Turn a date into a day key like 2026-12-22
  static String dayKey(DateTime t) {
    final d = t.toLocal();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  // Build daily totals from raw readings
  static List<DailySummary> fromReadings(Iterable<CollarData> readings) {
    final seen = <String>{};
    final steps = <String, List<int>>{};
    final restHr = <String, List<double>>{};
    for (final r in readings) {
      if (r.id != null && !seen.add(r.id!)) continue;
      if (CollarWear.isOffBody(r)) continue;
      final day = dayKey(r.timestamp);
      if (r.steps != null) steps.putIfAbsent(day, () => []).add(r.steps!);
      final hr = r.heartRate;
      if (hr != null && (r.steps ?? 0) <= restingStepsCutoff) {
        restHr.putIfAbsent(day, () => []).add(hr.toDouble());
      }
    }
    final days = {...steps.keys, ...restHr.keys}.toList()..sort();
    return [
      for (final day in days)
        DailySummary(
          date: day,
          stepsSum: (steps[day] ?? const []).fold(0, (a, b) => a + b),
          stepsN: steps[day]?.length ?? 0,
          restHrSum: (restHr[day] ?? const []).fold(0.0, (a, b) => a + b),
          restHrN: restHr[day]?.length ?? 0,
          activeN: (steps[day] ?? const []).where((v) => v > restingStepsCutoff).length,
        ),
    ];
  }
}
