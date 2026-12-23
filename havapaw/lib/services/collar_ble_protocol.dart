// Bluetooth settings shared by the app and the collar
class CollarBleProtocol {
  // Collar Bluetooth names start with this
  static const String namePrefix = 'HavaPaw-ESP32';

  // Bluetooth service for Wi-Fi setup
  static const String serviceUuid = '7b1e0001-5f8a-4b2c-9e3d-1a2b3c4d5e6f';

  static const String configCharUuid = '7b1e0002-5f8a-4b2c-9e3d-1a2b3c4d5e6f';

  static const String statusCharUuid = '7b1e0003-5f8a-4b2c-9e3d-1a2b3c4d5e6f';

  // Collar ID (read only)
  static const String deviceIdCharUuid = '7b1e0004-5f8a-4b2c-9e3d-1a2b3c4d5e6f';

  // Whether a Bluetooth name looks like a collar
  static bool isLikelyCollarName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final n = name.trim();
    return n.startsWith(namePrefix) || n.toUpperCase().contains('ESP32');
  }
}
