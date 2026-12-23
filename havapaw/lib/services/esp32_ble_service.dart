import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'collar_ble_protocol.dart';

// A collar found by the Bluetooth scan
class DiscoveredCollar {
  final String remoteId;
  final String name;
  final int rssi;
  final BluetoothDevice device;

  const DiscoveredCollar({
    required this.remoteId,
    required this.name,
    required this.rssi,
    required this.device,
  });
}

// Wi-Fi details sent to the collar
class CollarProvisionPayload {
  final String wifiSsid;
  final String wifiPassword;
  final String ingestUrl;
  final String deviceToken;
  final String deviceId;

  const CollarProvisionPayload({
    required this.wifiSsid,
    required this.wifiPassword,
    required this.ingestUrl,
    required this.deviceToken,
    required this.deviceId,
  });

  // Turn into text to send
  String toJsonString() => jsonEncode({
        'ssid': wifiSsid,
        'pass': wifiPassword,
        'url': ingestUrl,
        'token': deviceToken,
        'deviceId': deviceId,
      });
}

// Finds the collar and sets up its Wi-Fi over Bluetooth
class Esp32BleService {
  Esp32BleService._();

  static StreamSubscription<List<ScanResult>>? _scanSub;
  static final Map<String, DiscoveredCollar> _found = {};

  // Whether Bluetooth is on
  static Future<bool> isBluetoothOn() async {
    try {
      return await FlutterBluePlus.isSupported &&
          await FlutterBluePlus.adapterState.first == BluetoothAdapterState.on;
    } catch (_) {
      return false;
    }
  }

  // Ask for Bluetooth permissions
  static Future<bool> ensurePermissions() async {
    final permissions = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ];

    final statuses = await permissions.request();
    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? true;
    final connectOk = statuses[Permission.bluetoothConnect]?.isGranted ?? true;
    final locationOk =
        statuses[Permission.locationWhenInUse]?.isGranted ?? false;

    // Android needs location to scan
    return scanOk && connectOk && locationOk;
  }

  // Scan and keep updating the list of collars
  static Stream<List<DiscoveredCollar>> scan({
    Duration timeout = const Duration(seconds: 12),
  }) async* {
    await stopScan();
    _found.clear();

    if (!await FlutterBluePlus.isSupported) {
      throw StateError('bluetooth_not_available');
    }

    final adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        throw StateError('bluetooth_off');
      }
    }

    if (!await ensurePermissions()) {
      throw StateError('bluetooth_permissions_required');
    }

    final controller = StreamController<List<DiscoveredCollar>>();

    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        if (!CollarBleProtocol.isLikelyCollarName(name) &&
            name.trim().isEmpty) {
          // Also allow collars without a name
          final hasService = r.advertisementData.serviceUuids.any(
            (u) =>
                u.str.toLowerCase() ==
                CollarBleProtocol.serviceUuid.toLowerCase(),
          );
          if (!hasService) continue;
        } else if (!CollarBleProtocol.isLikelyCollarName(name) &&
            name.trim().isNotEmpty) {
          if (!name.toUpperCase().contains('ESP32') &&
              !name.toUpperCase().contains('HAVAPAW') &&
              !name.toUpperCase().contains('COLLAR')) {
            continue;
          }
        }

        final displayName =
            name.trim().isEmpty ? 'ESP32 (${r.device.remoteId})' : name.trim();
        _found[r.device.remoteId.str] = DiscoveredCollar(
          remoteId: r.device.remoteId.str,
          name: displayName,
          rssi: r.rssi,
          device: r.device,
        );
      }
      if (!controller.isClosed) {
        final list = _found.values.toList()
          ..sort((a, b) => b.rssi.compareTo(a.rssi));
        controller.add(list);
      }
    });

    await FlutterBluePlus.startScan(
      timeout: timeout,
      androidUsesFineLocation: true,
    );

    // Send the list as it grows
    yield* controller.stream;

    await Future<void>.delayed(timeout);
    await stopScan();
    if (!controller.isClosed) await controller.close();
  }

  // Scan for a while and return what was found
  static Future<List<DiscoveredCollar>> scanOnce({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    await stopScan();
    _found.clear();

    if (!await FlutterBluePlus.isSupported) {
      throw StateError('bluetooth_not_available');
    }

    final adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        throw StateError('bluetooth_off');
      }
    }

    if (!await ensurePermissions()) {
      throw StateError('bluetooth_permissions_required');
    }

    final completer = Completer<List<DiscoveredCollar>>();
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        final hasService = r.advertisementData.serviceUuids.any(
          (u) =>
              u.str.toLowerCase() ==
              CollarBleProtocol.serviceUuid.toLowerCase(),
        );
        final likely = CollarBleProtocol.isLikelyCollarName(name) ||
            hasService ||
            name.toUpperCase().contains('COLLAR');
        if (!likely) continue;

        final displayName =
            name.trim().isEmpty ? 'ESP32 (${r.device.remoteId})' : name.trim();
        _found[r.device.remoteId.str] = DiscoveredCollar(
          remoteId: r.device.remoteId.str,
          name: displayName,
          rssi: r.rssi,
          device: r.device,
        );
      }
    });

    await FlutterBluePlus.startScan(
      timeout: timeout,
      androidUsesFineLocation: true,
    );

    await Future<void>.delayed(timeout);
    await stopScan();
    final list = _found.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    if (!completer.isCompleted) completer.complete(list);
    return list;
  }

  // Stop scanning
  static Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (e) {
      debugPrint('BLE: $e'); // non-fatal, logged for debugging
    }
    await _scanSub?.cancel();
    _scanSub = null;
  }

  // Send Wi-Fi details to the collar and link it to the pet
  static Future<String> provisionAndBind({
    required DiscoveredCollar collar,
    required CollarProvisionPayload payload,
    Duration timeout = const Duration(seconds: 45),

    Future<void> Function(String deviceId)? onDeviceIdResolved,
  }) async {
    await stopScan();
    final device = collar.device;

    try {
      await device.connect(timeout: timeout);
    } catch (e) {
      debugPrint('BLE connect failed: $e');
      throw StateError('connection_failed');
    }

    try {
      final services = await device.discoverServices();
      final service = services.firstWhere(
        (s) =>
            s.uuid.str.toLowerCase() ==
            CollarBleProtocol.serviceUuid.toLowerCase(),
        orElse: () => throw StateError('gatt_service_missing'),
      );

      final configChar = service.characteristics.firstWhere(
        (c) =>
            c.uuid.str.toLowerCase() ==
            CollarBleProtocol.configCharUuid.toLowerCase(),
        orElse: () => throw StateError('gatt_config_missing'),
      );

      BluetoothCharacteristic? statusChar;
      try {
        statusChar = service.characteristics.firstWhere(
          (c) =>
              c.uuid.str.toLowerCase() ==
              CollarBleProtocol.statusCharUuid.toLowerCase(),
        );
      } catch (_) {
        statusChar = null;
      }

      BluetoothCharacteristic? deviceIdChar;
      try {
        deviceIdChar = service.characteristics.firstWhere(
          (c) =>
              c.uuid.str.toLowerCase() ==
              CollarBleProtocol.deviceIdCharUuid.toLowerCase(),
        );
      } catch (_) {
        deviceIdChar = null;
      }

      String boundId = payload.deviceId;
      if (deviceIdChar != null) {
        try {
          final bytes = await deviceIdChar.read();
          final id = utf8.decode(bytes).trim();
          if (id.isNotEmpty) boundId = id;
        } catch (e) {
          debugPrint('BLE: $e'); // non-fatal, logged for debugging
        }
      }

      if (onDeviceIdResolved != null) {
        await onDeviceIdResolved(boundId);
      }

      final effectivePayload = CollarProvisionPayload(
        wifiSsid: payload.wifiSsid,
        wifiPassword: payload.wifiPassword,
        ingestUrl: payload.ingestUrl,
        deviceToken: payload.deviceToken,
        deviceId: boundId,
      );

      StreamSubscription<List<int>>? statusSub;
      final statusCompleter = Completer<String>();

      if (statusChar != null) {
        await statusChar.setNotifyValue(true);
        statusSub = statusChar.onValueReceived.listen((bytes) {
          final msg = utf8.decode(bytes, allowMalformed: true).trim();
          debugPrint('ESP32 status: $msg');
          if (msg.contains('FIREBASE_OK') || msg.contains('WIFI_OK')) {
            if (!statusCompleter.isCompleted) statusCompleter.complete(msg);
          } else if (msg.contains('WIFI_FAIL') ||
              msg.contains('FIREBASE_FAIL') ||
              msg.startsWith('ERROR')) {
            if (!statusCompleter.isCompleted) {
              statusCompleter.completeError(StateError(msg));
            }
          }
        });
      }

      final jsonBytes = utf8.encode(effectivePayload.toJsonString());
      // Send in small pieces that fit
      final chunk = (device.mtuNow - 3).clamp(20, 160);
      for (var i = 0; i < jsonBytes.length; i += chunk) {
        final end =
            (i + chunk < jsonBytes.length) ? i + chunk : jsonBytes.length;
        await configChar.write(
          jsonBytes.sublist(i, end),
          withoutResponse: false,
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }

      if (statusChar != null) {
        try {
          await statusCompleter.future.timeout(timeout);
        } on TimeoutException {
          // Sent fine; the collar may still be joining Wi-Fi
          debugPrint('Status timeout — binding anyway');
        } catch (e) {
          rethrow;
        } finally {
          await statusSub?.cancel();
        }
      } else {
        // No status from the collar, wait a bit and carry on
        await Future<void>.delayed(const Duration(seconds: 3));
      }

      return boundId;
    } finally {
      try {
        await device.disconnect();
      } catch (e) {
        debugPrint('BLE: $e'); // non-fatal, logged for debugging
      }
    }
  }
}
