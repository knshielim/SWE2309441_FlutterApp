// Turns the AI model's result into a plain sentence. A quiet day can look like "stressed" to the model, so if
// all vital signs are normal we explain it calmly instead of showing a warning.
import '../services/ml_health_classifier_service.dart';
import 'alert_explanation.dart';

// Whether the message is calm or worrying
enum MlTone { calm, concern }

// Plain sentence for the AI model's result
class MlExplanation {
  // Text key for the sentence
  final String key;
  final MlTone tone;

  // True when the model's warning was toned down because the vital signs are normal
  final bool softened;

  const MlExplanation(this.key, this.tone, {this.softened = false});

  static const vitalKeys = {'why_heart_rate', 'why_temperature', 'why_spo2'};

  // Pick the sentence for the model's result
  static MlExplanation from(PetActivityState state, List<ExplanationFactor> factors) {
    switch (state) {
      case PetActivityState.resting:
        return const MlExplanation('ml_says_resting', MlTone.calm);
      case PetActivityState.active:
        return const MlExplanation('ml_says_active', MlTone.calm);
      case PetActivityState.stressed:
      case PetActivityState.anomaly:
        final flagged = AlertExplanation.flagged(factors);
        if (flagged.any((f) => vitalKeys.contains(f.key))) {
          return const MlExplanation('ml_says_unusual', MlTone.concern);
        }
        final quietDay = flagged.any((f) => f.key == 'why_activity');
        return MlExplanation(quietDay ? 'ml_says_quiet_day' : 'ml_says_unsure', MlTone.calm, softened: true);
    }
  }

  // Vital signs that are out of range
  static List<String> flaggedVitals(List<ExplanationFactor> factors) =>
      [for (final f in AlertExplanation.flagged(factors)) if (vitalKeys.contains(f.key)) f.key];
}
