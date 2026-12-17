import '../models/collar_data.dart';
import '../models/collar_wear.dart';
import '../models/pet.dart';
import '../widgets/collar_status_bar.dart';
import 'health_intelligence_service.dart';

/// What the pet is doing right now, in one word, worked out from the latest collar reading.
enum PetState {
  noData, // no reading yet
  offline, // last reading is too old to describe the pet now
  notWorn, // collar is reading room air
  attention, // a vital is well above the pet's limit
  watch, // a vital is a little above the pet's limit
  resting,
  active,
  veryActive,
}

class PetStateInfo {
  final PetState state;
  final DateTime? updatedAt;

  const PetStateInfo(this.state, this.updatedAt);

  /// True for the states that describe the pet's body, as opposed to the collar.
  bool get isLive => state.index >= PetState.attention.index;
}

class PetStateService {
  /// Same cut-off the server uses to split resting from active (steps in the last 5 minutes).
  static const int restSteps = 100;

  /// Above this many steps in 5 minutes the pet is running or playing.
  static const int veryActiveSteps = 400;

  static PetStateInfo describe(CollarData? reading, Pet pet, {DateTime? now}) {
    if (reading == null) return const PetStateInfo(PetState.noData, null);
    final at = reading.timestamp;
    if (CollarStatusBar.isStale(reading, now: now)) return PetStateInfo(PetState.offline, at);
    if (CollarWear.isOffBody(reading)) return PetStateInfo(PetState.notWorn, at);

    switch (HealthIntelligenceService.analyzeHealthStatus(reading, pet)) {
      case HealthStatus.critical:
        return PetStateInfo(PetState.attention, at);
      case HealthStatus.warning:
        return PetStateInfo(PetState.watch, at);
      case HealthStatus.normal:
        break;
    }

    final steps = reading.steps ?? 0;
    if (steps >= veryActiveSteps) return PetStateInfo(PetState.veryActive, at);
    if (steps >= restSteps) return PetStateInfo(PetState.active, at);
    return PetStateInfo(PetState.resting, at);
  }
}
