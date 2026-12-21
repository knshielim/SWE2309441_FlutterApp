import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/models/alert_explanation.dart';
import 'package:havapaw/models/ml_explanation.dart';
import 'package:havapaw/services/ml_health_classifier_service.dart';

ExplanationFactor _f(String key, FactorStatus status) =>
    ExplanationFactor(key: key, value: '', reference: '', status: status);

void main() {
  final normal = [
    _f('why_heart_rate', FactorStatus.normal),
    _f('why_temperature', FactorStatus.normal),
    _f('why_movement', FactorStatus.info),
  ];

  test('resting and active are shown as they are', () {
    expect(MlExplanation.from(PetActivityState.resting, normal).key, 'ml_says_resting');
    expect(MlExplanation.from(PetActivityState.active, normal).tone, MlTone.calm);
  });

  test('anomaly on a quiet day with normal vitals is explained, not a warning', () {
    final quiet = [...normal, _f('why_activity', FactorStatus.low)];
    final e = MlExplanation.from(PetActivityState.anomaly, quiet);
    expect(e.key, 'ml_says_quiet_day');
    expect(e.tone, MlTone.calm);
    expect(e.softened, isTrue);
  });

  test('anomaly with every reading normal says the model was unsure', () {
    final e = MlExplanation.from(PetActivityState.stressed, normal);
    expect(e.key, 'ml_says_unsure');
    expect(e.softened, isTrue);
  });

  test('anomaly backed by a vital sign stays a concern', () {
    final hot = [
      _f('why_heart_rate', FactorStatus.high),
      _f('why_temperature', FactorStatus.normal),
      _f('why_activity', FactorStatus.low),
    ];
    final e = MlExplanation.from(PetActivityState.anomaly, hot);
    expect(e.key, 'ml_says_unusual');
    expect(e.tone, MlTone.concern);
    expect(e.softened, isFalse);
    expect(MlExplanation.flaggedVitals(hot), ['why_heart_rate']);
  });
}
