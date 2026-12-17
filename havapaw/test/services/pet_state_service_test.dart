import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/models/collar_data.dart';
import 'package:havapaw/models/pet.dart';
import 'package:havapaw/services/alert_history_service.dart';
import 'package:havapaw/services/pet_state_service.dart';

Pet _pet() => Pet(
      name: 'Peach',
      type: 'dog',
      breed: 'Mixed',
      birthday: '2022-01-01',
      weight: 7.5,
      length: 40,
      height: 30,
      collarId: 'collar1',
      ownerId: 'owner1',
    );

final _now = DateTime(2026, 12, 17, 12);

CollarData _reading({int? steps, int? hr = 90, double? temp = 34.5, Duration age = const Duration(seconds: 30)}) =>
    CollarData(
      deviceId: 'd',
      deviceName: 'c',
      timestamp: _now.subtract(age),
      steps: steps,
      heartRate: hr,
      temperature: temp,
      skinContact: true,
    );

PetState _state(CollarData? r) => PetStateService.describe(r, _pet(), now: _now).state;

void main() {
  group('PetStateService', () {
    test('no reading', () => expect(_state(null), PetState.noData));
    test('old reading means offline', () {
      expect(_state(_reading(steps: 10, age: const Duration(minutes: 10))), PetState.offline);
    });
    test('room-temperature probe without skin contact means not worn', () {
      final r = CollarData(
          deviceId: 'd', deviceName: 'c', timestamp: _now, steps: 0, temperature: 26, skinContact: false);
      expect(_state(r), PetState.notWorn);
    });
    test('steps split resting, active and very active', () {
      expect(_state(_reading(steps: 20)), PetState.resting);
      expect(_state(_reading(steps: 150)), PetState.active);
      expect(_state(_reading(steps: 600)), PetState.veryActive);
    });
    test('a very high heart rate needs attention whatever the steps', () {
      expect(_state(_reading(steps: 20, hr: 260)), PetState.attention);
    });
  });

  group('AlertCategory', () {
    test('maps server alert types to tabs', () {
      expect(AlertCategory.forType('geofenceExit'), AlertCategory.location);
      expect(AlertCategory.forType('lowBattery'), AlertCategory.collar);
      expect(AlertCategory.forType('highHeartRate'), AlertCategory.health);
      expect(AlertCategory.forType('baselineDeviation'), AlertCategory.health);
      expect(AlertCategory.all.includes('lowBattery'), isTrue);
      expect(AlertCategory.health.includes('geofenceExit'), isFalse);
    });
  });
}
