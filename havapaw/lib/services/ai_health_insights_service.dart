import 'package:easy_localization/easy_localization.dart';
import '../models/collar_data.dart';
import '../models/daily_summary.dart';
import '../models/pet.dart';
import 'health_intelligence_service.dart';

// AI-generated insight categories
enum InsightCategory {
  health,
  behavior,
  nutrition,
  exercise,
  general,
}

class HealthInsight {
  final String title;
  final String description;
  final InsightCategory category;
  final double confidence; // 0.0 to 1.0
  final List<String> recommendations;
  final DateTime generatedAt;

  HealthInsight({
    required this.title,
    required this.description,
    required this.category,
    required this.confidence,
    required this.recommendations,
    required this.generatedAt,
  });
}

// Service for AI-powered health insights using LLM-like analysis
class AIHealthInsightsService {
  // Generate comprehensive health insights using rule-based AI
  static Future<List<HealthInsight>> generateHealthInsights(
    Pet pet,
    List<CollarData> recentData,
    List<CollarData> historicalData, {
    List<DailySummary>? summaries,
  }) async {
    final insights = <HealthInsight>[];

    if (recentData.isEmpty) return insights;

    // Analyze heart rate patterns
    insights.addAll(_analyzeHeartRatePatterns(pet, recentData));

    // Analyze activity patterns
    insights.addAll(_analyzeActivityPatterns(pet, recentData, historicalData, summaries));

    // Analyze temperature patterns
    insights.addAll(_analyzeTemperaturePatterns(pet, recentData));

    // Analyze sleep/rest patterns
    insights.addAll(_analyzeRestPatterns(pet, recentData));

    // Generate exercise recommendations
    insights.addAll(_generateExerciseRecommendations(pet, recentData));

    // Generate nutrition insights
    insights.addAll(_generateNutritionInsights(pet, recentData));

    // Sort by confidence
    insights.sort((a, b) => b.confidence.compareTo(a.confidence));

    return insights;
  }

  // Analyze heart rate patterns for anomalies
  static List<HealthInsight> _analyzeHeartRatePatterns(
    Pet pet,
    List<CollarData> data,
  ) {
    final insights = <HealthInsight>[];

    // Readings without a heart rate (sensor not settled) are skipped, not counted as 0 BPM.
    final heartRates = data
        .map((d) => d.heartRate?.toDouble())
        .whereType<double>()
        .where((hr) => hr > 0)
        .toList();
    if (heartRates.length < 5) return insights;
    final avgHeartRate = heartRates.reduce((a, b) => a + b) / heartRates.length;
    final variance = _calculateVariance(heartRates, avgHeartRate);

    // High heart rate variability
    if (variance > 100) {
      insights.add(HealthInsight(
        title: 'ins_hrv_t'.tr(),
        description: 'ins_hrv_d'.tr(namedArgs: {'v': variance.toStringAsFixed(1)}),
        category: InsightCategory.health,
        confidence: 0.75,
        recommendations: [
          'ins_hrv_r1'.tr(),
          'ins_hrv_r2'.tr(),
          'ins_hrv_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    // Consistently elevated heart rate
    if (avgHeartRate > HealthIntelligenceService.getIndividualizedHeartRateThreshold(pet)) {
      insights.add(HealthInsight(
        title: 'ins_hhr_t'.tr(),
        description: 'ins_hhr_d'.tr(namedArgs: {'bpm': avgHeartRate.toStringAsFixed(0), 'name': pet.name}),
        category: InsightCategory.health,
        confidence: 0.85,
        recommendations: [
          'ins_hhr_r1'.tr(),
          'ins_hhr_r2'.tr(),
          'ins_hhr_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    // Bradycardia (low heart rate)
    if (avgHeartRate < 60 && pet.type.toLowerCase() == 'dog') {
      insights.add(HealthInsight(
        title: 'ins_lhr_t'.tr(),
        description: 'ins_lhr_d'.tr(namedArgs: {'bpm': avgHeartRate.toStringAsFixed(0)}),
        category: InsightCategory.health,
        confidence: 0.80,
        recommendations: [
          'ins_lhr_r1'.tr(),
          'ins_lhr_r2'.tr(),
          'ins_lhr_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    return insights;
  }

  // Analyze activity patterns
  static List<HealthInsight> _analyzeActivityPatterns(
    Pet pet,
    List<CollarData> recentData,
    List<CollarData> historicalData,
    List<DailySummary>? summaries,
  ) {
    final insights = <HealthInsight>[];

    if (recentData.isEmpty) return insights;

    // Historical average steps per reading, from the daily summaries when given.
    double? avgHistoricalSteps;
    if (summaries != null) {
      final n = summaries.fold<int>(0, (a, s) => a + s.stepsN);
      if (n > 0) avgHistoricalSteps = summaries.fold<int>(0, (a, s) => a + s.stepsSum) / n;
    } else if (historicalData.isNotEmpty) {
      final historicalSteps = historicalData.map((d) => d.steps ?? 0).toList();
      avgHistoricalSteps = historicalSteps.reduce((a, b) => a + b) / historicalSteps.length;
    }

    final recentSteps = recentData.map((d) => d.steps ?? 0).toList();
    final avgRecentSteps = recentSteps.reduce((a, b) => a + b) / recentSteps.length;

    // Compare with historical data
    if (avgHistoricalSteps != null && avgHistoricalSteps > 0) {
      final changePercentage = ((avgRecentSteps - avgHistoricalSteps) / avgHistoricalSteps) * 100;

      if (changePercentage < -30) {
        insights.add(HealthInsight(
          title: 'ins_actdown_t'.tr(),
          description: 'ins_actdown_d'.tr(namedArgs: {'pct': changePercentage.abs().toStringAsFixed(0)}),
          category: InsightCategory.behavior,
          confidence: 0.85,
          recommendations: [
            'ins_actdown_r1'.tr(),
            'ins_actdown_r2'.tr(),
            'ins_actdown_r3'.tr(),
          ],
          generatedAt: DateTime.now(),
        ));
      } else if (changePercentage > 50) {
        insights.add(HealthInsight(
          title: 'ins_actup_t'.tr(),
          description: 'ins_actup_d'.tr(namedArgs: {'pct': changePercentage.toStringAsFixed(0)}),
          category: InsightCategory.exercise,
          confidence: 0.70,
          recommendations: [
            'ins_actup_r1'.tr(),
            'ins_actup_r2'.tr(),
            'ins_actup_r3'.tr(),
          ],
          generatedAt: DateTime.now(),
        ));
      }
    }

    // Sedentary behavior detection
    if (avgRecentSteps < 1000) {
      insights.add(HealthInsight(
        title: 'ins_actlow_t'.tr(),
        description: 'ins_actlow_d'.tr(namedArgs: {'steps': avgRecentSteps.toStringAsFixed(0)}),
        category: InsightCategory.exercise,
        confidence: 0.90,
        recommendations: [
          'ins_actlow_r1'.tr(),
          'ins_actlow_r2'.tr(),
          'ins_actlow_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    return insights;
  }

  // Analyze temperature patterns
  static List<HealthInsight> _analyzeTemperaturePatterns(
    Pet pet,
    List<CollarData> data,
  ) {
    final insights = <HealthInsight>[];

    if (data.length < 3) return insights;

    final temperatures = data.map((d) => d.temperature ?? 0.0).toList();
    final avgTemp = temperatures.reduce((a, b) => a + b) / temperatures.length;

    // Elevated temperature
    if (avgTemp > HealthIntelligenceService.getIndividualizedTemperatureThreshold(pet)) {
      insights.add(HealthInsight(
        title: 'ins_temphi_t'.tr(),
        description: 'ins_temphi_d'.tr(namedArgs: {'t': avgTemp.toStringAsFixed(1)}),
        category: InsightCategory.health,
        confidence: 0.80,
        recommendations: [
          'ins_temphi_r1'.tr(),
          'ins_temphi_r2'.tr(),
          'ins_temphi_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    // Temperature fluctuations
    final tempVariance = _calculateVariance(temperatures, avgTemp);
    if (tempVariance > 0.5) {
      insights.add(HealthInsight(
        title: 'ins_tempvar_t'.tr(),
        description: 'ins_tempvar_d'.tr(namedArgs: {'v': tempVariance.toStringAsFixed(2)}),
        category: InsightCategory.health,
        confidence: 0.65,
        recommendations: [
          'ins_tempvar_r1'.tr(),
          'ins_tempvar_r2'.tr(),
          'ins_tempvar_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    return insights;
  }

  // Analyze rest/sleep patterns
  static List<HealthInsight> _analyzeRestPatterns(
    Pet pet,
    List<CollarData> data,
  ) {
    final insights = <HealthInsight>[];

    if (data.length < 5) return insights;

    // Estimate rest periods based on low activity
    final lowActivityCount = data.where((d) => (d.steps ?? 0) < 50).length;
    final restPercentage = (lowActivityCount / data.length) * 100;

    if (restPercentage > 80) {
      insights.add(HealthInsight(
        title: 'ins_rest_hi_t'.tr(),
        description: 'ins_rest_hi_d'.tr(namedArgs: {'pct': restPercentage.toStringAsFixed(0)}),
        category: InsightCategory.behavior,
        confidence: 0.75,
        recommendations: [
          'ins_rest_hi_r1'.tr(),
          'ins_rest_hi_r2'.tr(),
          'ins_rest_hi_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    } else if (restPercentage < 20) {
      insights.add(HealthInsight(
        title: 'ins_rest_lo_t'.tr(),
        description: 'ins_rest_lo_d'.tr(namedArgs: {'pct': restPercentage.toStringAsFixed(0)}),
        category: InsightCategory.behavior,
        confidence: 0.70,
        recommendations: [
          'ins_rest_lo_r1'.tr(),
          'ins_rest_lo_r2'.tr(),
          'ins_rest_lo_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    return insights;
  }

  // Generate exercise recommendations
  static List<HealthInsight> _generateExerciseRecommendations(
    Pet pet,
    List<CollarData> data,
  ) {
    final insights = <HealthInsight>[];

    if (data.isEmpty) return insights;

    final age = HealthIntelligenceService.calculatePetAge(pet.birthday);
    final weight = pet.weight;

    // Age-appropriate exercise recommendations
    if (age < 1) {
      insights.add(HealthInsight(
        title: 'ins_puppy_t'.tr(),
        description: 'ins_puppy_d'.tr(),
        category: InsightCategory.exercise,
        confidence: 0.95,
        recommendations: [
          'ins_puppy_r1'.tr(),
          'ins_puppy_r2'.tr(),
          'ins_puppy_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    } else if (age > 8) {
      insights.add(HealthInsight(
        title: 'ins_senior_t'.tr(),
        description: 'ins_senior_d'.tr(),
        category: InsightCategory.exercise,
        confidence: 0.90,
        recommendations: [
          'ins_senior_r1'.tr(),
          'ins_senior_r2'.tr(),
          'ins_senior_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    // Weight-based exercise recommendations
    if (weight > 30) {
      insights.add(HealthInsight(
        title: 'ins_weight_t'.tr(),
        description: 'ins_weight_d'.tr(),
        category: InsightCategory.exercise,
        confidence: 0.85,
        recommendations: [
          'ins_weight_r1'.tr(),
          'ins_weight_r2'.tr(),
          'ins_actup_r1'.tr(),
        ],
        generatedAt: DateTime.now(),
      ));
    }

    return insights;
  }

  // Generate nutrition insights
  static List<HealthInsight> _generateNutritionInsights(
    Pet pet,
    List<CollarData> data,
  ) {
    final insights = <HealthInsight>[];

    final avgCalories = data.isNotEmpty
        ? data.map((d) => d.calories ?? 0).reduce((a, b) => a + b) / data.length
        : 0.0;

    // Calorie needs estimation
    final estimatedCalories = _estimateDailyCalories(pet);
    
    if (avgCalories > 0 && estimatedCalories > 0) {
      final ratio = avgCalories / estimatedCalories;

      if (ratio > 1.3) {
        insights.add(HealthInsight(
          title: 'ins_cal_hi_t'.tr(),
          description: 'ins_cal_hi_d'.tr(namedArgs: {'pct': ((ratio - 1) * 100).toStringAsFixed(0)}),
          category: InsightCategory.nutrition,
          confidence: 0.75,
        recommendations: [
          'ins_cal_hi_r1'.tr(),
          'ins_cal_hi_r2'.tr(),
          'ins_cal_hi_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
        ));
      } else if (ratio < 0.7) {
        insights.add(HealthInsight(
          title: 'ins_cal_lo_t'.tr(),
          description: 'ins_cal_lo_d'.tr(namedArgs: {'pct': ((1 - ratio) * 100).toStringAsFixed(0)}),
          category: InsightCategory.nutrition,
          confidence: 0.70,
          recommendations: [
          'ins_cal_lo_r1'.tr(),
          'ins_cal_lo_r2'.tr(),
          'ins_cal_lo_r3'.tr(),
        ],
        generatedAt: DateTime.now(),
        ));
      }
    }

    return insights;
  }

  // Estimate daily calorie needs based on pet profile
  static double _estimateDailyCalories(Pet pet) {
    final weight = pet.weight;
    final age = HealthIntelligenceService.calculatePetAge(pet.birthday);
    final petType = pet.type.toLowerCase();

    // RER (Resting Energy Rate) calculation
    double rer;
    if (petType == 'cat') {
      rer = 70 * (weight * weight * weight).toDouble();
    } else {
      rer = 70 * (weight * 0.75);
    }

    // Activity multiplier
    double multiplier = 1.6; // Average activity
    if (age < 1) multiplier = 3.0; // Growing
    else if (age > 7) multiplier = 1.2; // Senior

    return rer * multiplier;
  }

  // Calculate variance for statistical analysis
  static double _calculateVariance(List<double> values, double mean) {
    if (values.isEmpty) return 0.0;
    final squaredDiffs = values.map((v) => (v - mean) * (v - mean));
    return squaredDiffs.reduce((a, b) => a + b) / values.length;
  }

  // Generate natural language health summary (simulated LLM response)
  static String generateHealthSummary(
    Pet pet,
    List<HealthInsight> insights,
  ) {
    if (insights.isEmpty) {
      return 'ins_sum_good'.tr(namedArgs: {'name': pet.name});
    }

    final highPriorityInsights = insights.where((i) => i.confidence > 0.75).toList();
    final healthInsights = insights.where((i) => i.category == InsightCategory.health).toList();
    final behaviorInsights = insights.where((i) => i.category == InsightCategory.behavior).toList();

    final summary = StringBuffer();
    summary.writeln('ins_sum_head'.tr(namedArgs: {'name': pet.name}));
    summary.writeln();

    if (healthInsights.isNotEmpty) {
      summary.writeln('ins_sum_health'.tr());
      for (final insight in healthInsights.take(3)) {
        summary.writeln('• ${insight.title}: ${insight.description}');
      }
      summary.writeln();
    }

    if (behaviorInsights.isNotEmpty) {
      summary.writeln('ins_sum_behav'.tr());
      for (final insight in behaviorInsights.take(2)) {
        summary.writeln('• ${insight.title}: ${insight.description}');
      }
      summary.writeln();
    }

    if (highPriorityInsights.isNotEmpty) {
      summary.writeln('ins_sum_prio'.tr());
      for (final insight in highPriorityInsights.take(3)) {
        for (final rec in insight.recommendations.take(2)) {
          summary.writeln('• $rec');
        }
      }
    }

    summary.writeln();
    summary.writeln(highPriorityInsights.length > 2 ? 'ins_sum_attn_many'.tr() : 'ins_sum_attn_few'.tr());

    return summary.toString();
  }
}
