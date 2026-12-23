import '../models/collar_data.dart';
import '../models/collar_wear.dart';
import '../models/pet.dart';
import '../widgets/collar_status_bar.dart';
import 'health_intelligence_service.dart';

// What the pet is doing now, in one word
enum PetState {
  noData, // no reading yet
  offline, // last reading is too old
  notWorn, // collar is not on the pet
  attention, // a reading is far too high
  watch, // a reading is a little high
  resting,
  active,
  veryActive,
}

// The pet's state and when it was measured
class PetStateInfo {
  final PetState state;
  final DateTime? updatedAt;

  const PetStateInfo(this.state, this.updatedAt);

  // True when the state is about the pet, not the collar
  bool get isLive => state.index >= PetState.attention.index;
}

// Works out what the pet is doing
class PetStateService {
  // Fewer steps than this in 5 minutes means resting (same as the server)
  static const int restSteps = 100;

  // More steps than this means running or playing
  static const int veryActiveSteps = 400;

  // Describe the pet from the latest reading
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
