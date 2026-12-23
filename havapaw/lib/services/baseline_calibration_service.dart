// Learns the pet's own normal heart rate
import '../models/collar_data.dart';
import '../models/daily_summary.dart';
import '../models/pet.dart';
import 'health_intelligence_service.dart';

// The pet's normal heart rate and alert limit
class CalibratedBaseline {
  final double hrBaseline;

  final double hrThreshold;

  // Days of resting heart-rate data used
  final int daysOfData;

  final double maturity;

  final bool usedFallback;

  CalibratedBaseline({
    required this.hrBaseline,
    required this.hrThreshold,
    required this.daysOfData,
    required this.maturity,
    required this.usedFallback,
  });
}

// Works out the pet's normal heart rate
class BaselineCalibrationService {
  // Learn over 30 days
  static const int calibrationWindowDays = 30;

  static const double _priorPseudoDays = 30.0;

  // Learn from raw readings
  static CalibratedBaseline calibrate(Pet pet, List<CollarData> historicalData) =>
      calibrateFromSummaries(pet, DailySummary.fromReadings(historicalData));

  // Learn from daily totals, mixing the pet's data with the usual value for its type
  static CalibratedBaseline calibrateFromSummaries(Pet pet, List<DailySummary> summaries) {
    final populationBaseline = HealthIntelligenceService.getPopulationRestingHeartRateBaseline(pet);
    final populationThreshold = HealthIntelligenceService.getIndividualizedHeartRateThreshold(pet);

    final dailyMeans = [
      for (final s in summaries)
        if (s.restingHeartRate != null) s.restingHeartRate!,
    ];

    if (dailyMeans.isEmpty) {
      return CalibratedBaseline(
        hrBaseline: populationBaseline,
        hrThreshold: populationThreshold,
        daysOfData: 0,
        maturity: 0.0,
        usedFallback: true,
      );
    }

    final individualMean = dailyMeans.reduce((a, b) => a + b) / dailyMeans.length;
    final daysOfData = dailyMeans.length;

    final blendedBaseline =
        (daysOfData * individualMean + _priorPseudoDays * populationBaseline) /
            (daysOfData + _priorPseudoDays);

    final offset = blendedBaseline - populationBaseline;
    final blendedThreshold = (populationThreshold + offset).clamp(60.0, 220.0);

    return CalibratedBaseline(
      hrBaseline: blendedBaseline,
      hrThreshold: blendedThreshold,
      daysOfData: daysOfData,
      maturity: (daysOfData / calibrationWindowDays).clamp(0.0, 1.0),
      usedFallback: false,
    );
  }
}
