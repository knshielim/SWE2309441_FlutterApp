// Check whether the collar is being worn
import 'collar_data.dart';

// Checks whether the collar is on the pet
class CollarWear {
  // Below this the sensor is just reading room air
  static const double offBodyTempC = 32.0;

  // Collar is off if it is cold and not touching the skin
  static bool isOffBody(CollarData reading) {
    final t = reading.temperature;
    return t != null && t < offBodyTempC && reading.skinContact != true;
  }
}
