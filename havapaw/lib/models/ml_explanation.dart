// Turns the machine-learning model's label into a plain sentence that agrees
// with the "Why this status?" checks.
//
// The model learned "stressed" and "anomaly" from examples where the pet was
// still AND had moved much less than usual. A pet that is simply having a
// quiet, restful day can match that pattern even though its heart rate,
// temperature and blood oxygen are all normal. Testers found it confusing to
// see "Anomaly" next to "All readings are normal", so when no vital sign is
// out of range the result is explained instead of shown as a warning.
import '../services/ml_health_classifier_service.dart';
import 'alert_explanation.dart';

enum MlTone { calm, concern }

class MlExplanation {
  /// Translation key for the sentence. Every key takes the named arg {pet};
  /// 'ml_says_unusual' also takes {items}.
  final String key;
  final MlTone tone;

  /// True when the model's raw label (stressed / anomaly) was softened
  /// because the vital signs do not back it up.
  final bool softened;

  const MlExplanation(this.key, this.tone, {this.softened = false});

  static const vitalKeys = {'why_heart_rate', 'why_temperature', 'why_spo2'};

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

  /// The vital signs that are out of range, as translation keys.
  static List<String> flaggedVitals(List<ExplanationFactor> factors) =>
      [for (final f in AlertExplanation.flagged(factors)) if (vitalKeys.contains(f.key)) f.key];
}
