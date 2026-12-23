import 'package:easy_localization/easy_localization.dart';
import 'dart:math';

import '../models/collar_data.dart';
import '../models/daily_summary.dart';
import '../models/pet.dart';

// Health status levels
enum HealthStatus {
  normal,
  warning,
  critical,
}

// Types of health alert
enum HealthAlertType {
  highHeartRate, // heart rate too high
  stressWarning, // high heart rate while still
  lowActivity,
  highTemperature, // temperature too high
  dehydrationRisk, // possible dehydration
}

// One health alert
class HealthAlert {
  final HealthAlertType type;
  final String message;
  final String recommendation;
  final DateTime timestamp;
  final double severity; // 0 to 1

  HealthAlert({
    required this.type,
    required this.message,
    required this.recommendation,
    required this.timestamp,
    required this.severity,
  });
}

// Health checks and alerts based on the pet's own normal levels
class HealthIntelligenceService {
  // Default limits
  static const double highHeartRateThreshold = 140.0; // bpm
  static const double highTemperatureThreshold = 39.5; // °C
  // Low activity: today is over 35% below the last 3 days (Malar et al., 2026)
  static const double lowActivityThreshold = 0.65;
  static const int learningPeriodDays = 3; // days to average
  static const int minTodayReadingsForActivity = 120;

  // Normal heart rate ranges (bpm)
  static const Map<String, Map<String, double>> breedHeartRateRanges = {
    'dog': {'min': 60.0, 'max': 140.0},
    'cat': {'min': 140.0, 'max': 220.0},
  };

  // Dog size from weight
  static String dogSizeClass(double weight) {
    if (weight < 5) return 'toy';
    if (weight < 12) return 'small';
    if (weight < 30) return 'medium';
    if (weight < 55) return 'large';
    return 'giant';
  }

  // Usual resting heart rate for this kind of pet
  static double getPopulationRestingHeartRateBaseline(Pet pet) {
    final age = calculatePetAge(pet.birthday);
    final petType = pet.type.toLowerCase();

    double base;
    if (petType == 'cat') {
      base = 170.0;
    } else {
      final sizeClass = dogSizeClass(pet.weight);
      // Resting heart rate by size (Invoxia data)
      base = switch (sizeClass) {
        'toy' => 59.7,
        'small' => 59.7,
        'medium' => 59.7,
        'large' => 52.4,
        'giant' => 52.4,
        _ => 59.7,
      };
    }

    if (age < 1) {
      base += 15; // young pets are higher
    } else if (age > 8) {
      base -= 8;
    }

    return base.clamp(45.0, 210.0);
  }

  // Movement level from the motion sensor
  static double calculateActivityIndex(double? x, double? y, double? z) {
    if (x == null || y == null || z == null) return 0.0;
    return (x * x + y * y + z * z).toDouble();
  }

  // Age from the birthday
  static int calculatePetAge(String birthday) {
    try {
      final birthDate = DateTime.parse(birthday);
      final now = DateTime.now();
      int age = now.year - birthDate.year;
      if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) {
        age--;
      }
      return age;
    } catch (e) {
      return 0;
    }
  }

  // Heart rate alert limit for this pet
  static double getIndividualizedHeartRateThreshold(Pet pet) {
    final age = calculatePetAge(pet.birthday);
    final weight = pet.weight;
    final petType = pet.type.toLowerCase();

    // Starting range
    final baseRange = breedHeartRateRanges[petType] ?? breedHeartRateRanges['dog'];
    double maxThreshold = baseRange?['max'] ?? highHeartRateThreshold;

    // Older pets
    if (age > 8) {
      maxThreshold -= 10;
    } else if (age < 2) {
      maxThreshold += 10;
    }

    // Heavier pets
    if (weight > 30) {
      maxThreshold -= 5;
    }

    return maxThreshold.clamp(60.0, 220.0);
  }

  // Temperature alert limit for this pet
  static double getIndividualizedTemperatureThreshold(Pet pet) {
    final age = calculatePetAge(pet.birthday);
    final petType = pet.type.toLowerCase();

    double threshold = highTemperatureThreshold;

    // Older pets
    if (age > 10) {
      threshold -= 0.3;
    }

    // Cats run a bit warmer
    if (petType == 'cat') {
      threshold += 0.5;
    }

    return threshold.clamp(38.0, 41.0);
  }

  // Health score from 0 to 100
  static int calculateHealthScore(CollarData data, Pet pet) {
    var score = 100;

    final heartRate = data.heartRate?.toDouble();
    if (heartRate != null) {
      final maxHr = getIndividualizedHeartRateThreshold(pet);
      final minHr = getPopulationRestingHeartRateBaseline(pet) * 0.6;
      if (heartRate > maxHr + 20 || heartRate < minHr * 0.8) {
        score -= 20;
      } else if (heartRate > maxHr || heartRate < minHr) {
        score -= 10;
      }
    }

    final temperature = data.temperature;
    if (temperature != null) {
      final maxTemp = getIndividualizedTemperatureThreshold(pet);
      if (temperature > maxTemp + 1.0) {
        score -= 20;
      } else if (temperature > maxTemp || temperature < 36.0) {
        score -= 10;
      }
    }

    final spo2 = data.bloodOxygen;
    if (spo2 != null) {
      if (spo2 < 90) {
        score -= 20;
      } else if (spo2 < 95) {
        score -= 10;
      }
    }

    return score.clamp(0, 100);
  }

  // Overall health status
  static HealthStatus analyzeHealthStatus(CollarData data, Pet pet) {
    final heartRate = data.heartRate?.toDouble() ?? 0.0;
    final temperature = data.temperature ?? 0.0;

    // This pet's limits
    final maxHeartRate = getIndividualizedHeartRateThreshold(pet);
    final maxTemperature = getIndividualizedTemperatureThreshold(pet);

    // Very high
    if (heartRate > maxHeartRate + 20 || temperature > maxTemperature + 1.0) {
      return HealthStatus.critical;
    }

    // High
    if (heartRate > maxHeartRate || temperature > maxTemperature) {
      return HealthStatus.warning;
    }

    return HealthStatus.normal;
  }

  // Stress: high heart rate while not moving
  static HealthAlert? detectStressWarning(CollarData data, Pet pet) {
    final heartRate = data.heartRate?.toDouble() ?? 0.0;
    final steps = data.steps ?? 0;

    // This pet's limit
    final maxHeartRate = getIndividualizedHeartRateThreshold(pet);

    // High heart rate and little movement
    if (heartRate > maxHeartRate && steps < 100) {
      return HealthAlert(
        type: HealthAlertType.stressWarning,
        message: 'hi_stress_m'.tr(),
        recommendation: 'hi_stress_r'.tr(),
        timestamp: DateTime.now(),
        severity: 0.7,
      );
    }

    return null;
  }

  // High heart rate alert
  static HealthAlert? detectHighHeartRate(CollarData data, Pet pet) {
    final heartRate = data.heartRate?.toDouble() ?? 0.0;

    // This pet's limit
    final maxHeartRate = getIndividualizedHeartRateThreshold(pet);

    if (heartRate > maxHeartRate) {
      return HealthAlert(
        type: HealthAlertType.highHeartRate,
        message: 'hi_hhr_m'.tr(namedArgs: {'bpm': heartRate.toStringAsFixed(0)}),
        recommendation: 'hi_hhr_r'.tr(),
        timestamp: DateTime.now(),
        severity: heartRate > maxHeartRate + 20 ? 0.9 : 0.6,
      );
    }

    return null;
  }

  // High temperature alert
  static HealthAlert? detectHighTemperature(CollarData data, Pet pet) {
    final temperature = data.temperature ?? 0.0;

    // This pet's limit
    final maxTemperature = getIndividualizedTemperatureThreshold(pet);

    if (temperature > maxTemperature) {
      return HealthAlert(
        type: HealthAlertType.highTemperature,
        message: 'hi_temp_m'.tr(namedArgs: {'t': temperature.toStringAsFixed(1)}),
        recommendation: 'hi_temp_r'.tr(),
        timestamp: DateTime.now(),
        severity: temperature > maxTemperature + 1.0 ? 0.9 : 0.6,
      );
    }

    return null;
  }

  // Average steps over the last 3 days
  static double threeDayAverageFromSummaries(List<DailySummary> summaries, {DateTime? now}) {
    final today = DailySummary.dayKey(now ?? DateTime.now());
    final earlier = summaries
        .where((s) => s.date.compareTo(today) < 0 && s.avgStepsPerReading != null)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recentDays = earlier.sublist(max(0, earlier.length - learningPeriodDays));
    if (recentDays.isEmpty) return 0.0;
    return recentDays.map((s) => s.avgStepsPerReading!).reduce((a, b) => a + b) / recentDays.length;
  }

  // Same, from raw readings
  static double calculateThreeDayAverage(List<CollarData> recentData, {DateTime? now}) =>
      threeDayAverageFromSummaries(DailySummary.fromReadings(recentData), now: now);

  // Today's totals
  static DailySummary? _todaySummary(List<DailySummary> summaries, DateTime now) {
    final today = DailySummary.dayKey(now);
    for (final s in summaries) {
      if (s.date == today) return s;
    }
    return null;
  }

  // Today's activity compared with the last 3 days
  static double? activityRatioFromSummaries(List<DailySummary> summaries, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final threeDayAverage = threeDayAverageFromSummaries(summaries, now: at);
    if (threeDayAverage <= 0) return null;
    final todayAverage = _todaySummary(summaries, at)?.avgStepsPerReading;
    if (todayAverage == null) return null;
    return todayAverage / threeDayAverage;
  }

  // Same, from raw readings
  static double? calculateActivityRatio(
    CollarData current,
    List<CollarData> historicalData, {
    DateTime? now,
  }) =>
      activityRatioFromSummaries(DailySummary.fromReadings([...historicalData, current]), now: now);

  // Low activity alert
  static HealthAlert? detectLowActivity(
    CollarData currentData,
    List<CollarData> historicalData, {
    DateTime? now,
    List<DailySummary>? summaries,
  }) {
    final at = now ?? DateTime.now();
    final days = summaries ?? DailySummary.fromReadings([...historicalData, currentData]);
    // Wait for enough readings today, so a morning nap is not a low day
    if ((_todaySummary(days, at)?.stepsN ?? 0) < minTodayReadingsForActivity) return null;
    final ratio = activityRatioFromSummaries(days, now: at);
    if (ratio != null && ratio < lowActivityThreshold) {
      final percentage = (ratio * 100).toStringAsFixed(0);
      return HealthAlert(
        type: HealthAlertType.lowActivity,
        message: 'hi_lowact_m'.tr(namedArgs: {'pct': percentage}),
        recommendation: 'hi_lowact_r'.tr(),
        timestamp: DateTime.now(),
        severity: 0.5,
      );
    }

    return null;
  }

  // All health alerts for a reading
  static List<HealthAlert> generateHealthAlerts(
    CollarData currentData,
    Pet pet,
    List<CollarData> historicalData, {
    List<DailySummary>? summaries,
  }) {
    final alerts = <HealthAlert>[];

    // Stress, heart rate and temperature
    final stressAlert = detectStressWarning(currentData, pet);
    if (stressAlert != null) alerts.add(stressAlert);

    final highHeartRateAlert = detectHighHeartRate(currentData, pet);
    if (highHeartRateAlert != null) alerts.add(highHeartRateAlert);

    final highTempAlert = detectHighTemperature(currentData, pet);
    if (highTempAlert != null) alerts.add(highTempAlert);

    // Low activity
    final lowActivityAlert = detectLowActivity(currentData, historicalData, summaries: summaries);
    if (lowActivityAlert != null) alerts.add(lowActivityAlert);

    return alerts;
  }

  // Trend checks (for later)
  static List<HealthAlert> predictiveAnalysis(
    List<CollarData> recentData,
    Pet pet,
  ) {
    final alerts = <HealthAlert>[];

    // Need at least 5 readings
    if (recentData.length < 5) return alerts;

    // Is activity going down?
    final recentSteps = recentData.take(5).map((d) => d.steps ?? 0).toList();
    final trendDecreasing = _isDecreasingTrend(recentSteps);

    if (trendDecreasing) {
      alerts.add(HealthAlert(
        type: HealthAlertType.dehydrationRisk,
        message: 'hi_trend_m'.tr(),
        recommendation: 'hi_trend_r'.tr(),
        timestamp: DateTime.now(),
        severity: 0.4,
      ));
    }

    return alerts;
  }

  // Whether numbers keep going down
  static bool _isDecreasingTrend(List<int> values) {
    if (values.length < 2) return false;
    int decreasingCount = 0;
    for (int i = 1; i < values.length; i++) {
      if (values[i] < values[i - 1]) decreasingCount++;
    }
    return decreasingCount >= values.length / 2;
  }
}
