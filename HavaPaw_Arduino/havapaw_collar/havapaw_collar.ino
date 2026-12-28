// HavaPaw collar: Bluetooth pairing, Wi-Fi upload every 30 seconds
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <WiFi.h>
#include <HTTPClient.h>
#include <WiFiClientSecure.h>
#include <TinyGPSPlus.h>
#include <ArduinoJson.h>
#include <Preferences.h>
#include <esp_wifi.h>
#include "havapaw_sensors.h"

// Testing only: 1 stops resets on a weak USB port. Keep 0 on battery
#define DISABLE_BROWNOUT_DETECTOR 0

// 1 = USB mode: no Bluetooth or Wi-Fi, readings go over the cable to tools/usb_bridge.py
#define USB_MODE 0
#if DISABLE_BROWNOUT_DETECTOR
#include "soc/soc.h"
#include "soc/rtc_cntl_reg.h"
#endif

// Must match the app's collar_ble_protocol.dart
#define SERVICE_UUID        "7b1e0001-5f8a-4b2c-9e3d-1a2b3c4d5e6f"
#define CONFIG_CHAR_UUID    "7b1e0002-5f8a-4b2c-9e3d-1a2b3c4d5e6f"
#define STATUS_CHAR_UUID    "7b1e0003-5f8a-4b2c-9e3d-1a2b3c4d5e6f"
#define DEVICE_ID_CHAR_UUID "7b1e0004-5f8a-4b2c-9e3d-1a2b3c4d5e6f"

static const char GOOGLE_ROOT_CAS[] =
// GTS Root R1
"-----BEGIN CERTIFICATE-----\n"
"MIIFVzCCAz+gAwIBAgINAgPlk28xsBNJiGuiFzANBgkqhkiG9w0BAQwFADBHMQsw\n"
"CQYDVQQGEwJVUzEiMCAGA1UEChMZR29vZ2xlIFRydXN0IFNlcnZpY2VzIExMQzEU\n"
"MBIGA1UEAxMLR1RTIFJvb3QgUjEwHhcNMTYwNjIyMDAwMDAwWhcNMzYwNjIyMDAw\n"
"MDAwWjBHMQswCQYDVQQGEwJVUzEiMCAGA1UEChMZR29vZ2xlIFRydXN0IFNlcnZp\n"
"Y2VzIExMQzEUMBIGA1UEAxMLR1RTIFJvb3QgUjEwggIiMA0GCSqGSIb3DQEBAQUA\n"
"A4ICDwAwggIKAoICAQC2EQKLHuOhd5s73L+UPreVp0A8of2C+X0yBoJx9vaMf/vo\n"
"27xqLpeXo4xL+Sv2sfnOhB2x+cWX3u+58qPpvBKJXqeqUqv4IyfLpLGcY9vXmX7w\n"
"Cl7raKb0xlpHDU0QM+NOsROjyBhsS+z8CZDfnWQpJSMHobTSPS5g4M/SCYe7zUjw\n"
"TcLCeoiKu7rPWRnWr4+wB7CeMfGCwcDfLqZtbBkOtdh+JhpFAz2weaSUKK0Pfybl\n"
"qAj+lug8aJRT7oM6iCsVlgmy4HqMLnXWnOunVmSPlk9orj2XwoSPwLxAwAtcvfaH\n"
"szVsrBhQf4TgTM2S0yDpM7xSma8ytSmzJSq0SPly4cpk9+aCEI3oncKKiPo4Zor8\n"
"Y/kB+Xj9e1x3+naH+uzfsQ55lVe0vSbv1gHR6xYKu44LtcXFilWr06zqkUspzBmk\n"
"MiVOKvFlRNACzqrOSbTqn3yDsEB750Orp2yjj32JgfpMpf/VjsPOS+C12LOORc92\n"
"wO1AK/1TD7Cn1TsNsYqiA94xrcx36m97PtbfkSIS5r762DL8EGMUUXLeXdYWk70p\n"
"aDPvOmbsB4om3xPXV2V4J95eSRQAogB/mqghtqmxlbCluQ0WEdrHbEg8QOB+DVrN\n"
"VjzRlwW5y0vtOUucxD/SVRNuJLDWcfr0wbrM7Rv1/oFB2ACYPTrIrnqYNxgFlQID\n"
"AQABo0IwQDAOBgNVHQ8BAf8EBAMCAYYwDwYDVR0TAQH/BAUwAwEB/zAdBgNVHQ4E\n"
"FgQU5K8rJnEaK0gnhS9SZizv8IkTcT4wDQYJKoZIhvcNAQEMBQADggIBAJ+qQibb\n"
"C5u+/x6Wki4+omVKapi6Ist9wTrYggoGxval3sBOh2Z5ofmmWJyq+bXmYOfg6LEe\n"
"QkEzCzc9zolwFcq1JKjPa7XSQCGYzyI0zzvFIoTgxQ6KfF2I5DUkzps+GlQebtuy\n"
"h6f88/qBVRRiClmpIgUxPoLW7ttXNLwzldMXG+gnoot7TiYaelpkttGsN/H9oPM4\n"
"7HLwEXWdyzRSjeZ2axfG34arJ45JK3VmgRAhpuo+9K4l/3wV3s6MJT/KYnAK9y8J\n"
"ZgfIPxz88NtFMN9iiMG1D53Dn0reWVlHxYciNuaCp+0KueIHoI17eko8cdLiA6Ef\n"
"MgfdG+RCzgwARWGAtQsgWSl4vflVy2PFPEz0tv/bal8xa5meLMFrUKTX5hgUvYU/\n"
"Z6tGn6D/Qqc6f1zLXbBwHSs09dR2CQzreExZBfMzQsNhFRAbd03OIozUhfJFfbdT\n"
"6u9AWpQKXCBfTkBdYiJ23//OYb2MI3jSNwLgjt7RETeJ9r/tSQdirpLsQBqvFAnZ\n"
"0E6yove+7u7Y/9waLd64NnHi/Hm3lCXRSHNboTXns5lndcEZOitHTtNCjv0xyBZm\n"
"2tIMPNuzjsmhDYAPexZ3FL//2wmUspO8IFgV6dtxQ/PeEMMA3KgqlbbC1j+Qa3bb\n"
"bP6MvPJwNQzcmRk13NfIRmPVNnGuV/u3gm3c\n"
"-----END CERTIFICATE-----\n"
// GTS Root R4
"-----BEGIN CERTIFICATE-----\n"
"MIICCTCCAY6gAwIBAgINAgPlwGjvYxqccpBQUjAKBggqhkjOPQQDAzBHMQswCQYD\n"
"VQQGEwJVUzEiMCAGA1UEChMZR29vZ2xlIFRydXN0IFNlcnZpY2VzIExMQzEUMBIG\n"
"A1UEAxMLR1RTIFJvb3QgUjQwHhcNMTYwNjIyMDAwMDAwWhcNMzYwNjIyMDAwMDAw\n"
"WjBHMQswCQYDVQQGEwJVUzEiMCAGA1UEChMZR29vZ2xlIFRydXN0IFNlcnZpY2Vz\n"
"IExMQzEUMBIGA1UEAxMLR1RTIFJvb3QgUjQwdjAQBgcqhkjOPQIBBgUrgQQAIgNi\n"
"AATzdHOnaItgrkO4NcWBMHtLSZ37wWHO5t5GvWvVYRg1rkDdc/eJkTBa6zzuhXyi\n"
"QHY7qca4R9gq55KRanPpsXI5nymfopjTX15YhmUPoYRlBtHci8nHc8iMai/lxKvR\n"
"HYqjQjBAMA4GA1UdDwEB/wQEAwIBhjAPBgNVHRMBAf8EBTADAQH/MB0GA1UdDgQW\n"
"BBSATNbrdP9JNqPV2Py1PsVq8JQdjDAKBggqhkjOPQQDAwNpADBmAjEA6ED/g94D\n"
"9J+uHXqnLrmvT/aDHQ4thQEd0dlq7A/Cr8deVl5c1RxYIigL9zC2L7F8AjEA8GE8\n"
"p/SgguMh1YQdc4acLa/KNJvxn7kjNuK8YAOdgLOaVsjh4rsUecrNIdSUtUlD\n"
"-----END CERTIFICATE-----\n";

// GPS
#define GPS_RX_PIN 16          // ESP32 RX2  <- GPS TX
#define GPS_TX_PIN 17          // ESP32 TX2  -> GPS RX
#define GPS_MAX_AGE_MS 120000  // a position older than this is not sent
HardwareSerial gpsSerial(2);
TinyGPSPlus gps;
double lastLat = 0, lastLng = 0;
uint32_t lastFixMs = 0;
bool haveFix = false;

// Bluetooth is only for pairing. It turns off once online, as there is not enough memory for both
const unsigned long BLE_PAIRING_WINDOW_MS = 120000;    // after boot, when already paired
const unsigned long BLE_OFF_AFTER_PAIRING_MS = 10000;  // after new settings, so the app receives WIFI_OK
bool bleOn = false;
unsigned long bleOffAt = 0;  // 0 = keep Bluetooth on (not paired yet)
BLEServer *bleServer = nullptr;

Preferences prefs;
BLECharacteristic *statusChar = nullptr;
BLECharacteristic *deviceIdChar = nullptr;

String deviceId;
String wifiSsid;
String wifiPass;
String ingestUrl;
String deviceToken;

String configBuffer;
bool provisionPending = false;
unsigned long lastPostMs = 0;
// Above this the heart-rate sensor is touching skin
const uint32_t SKIN_CONTACT_IR = 50000;
const unsigned long POST_INTERVAL_MS = 30000;   // one upload every 30 s (proposal duty cycle)

// Send a status message to the app
void notifyStatus(const String &msg) {
  Serial.println("[STATUS] " + msg);
  if (statusChar) {
    statusChar->setValue(msg.c_str());
    statusChar->notify();
  }
}

// Make the collar ID from its chip
String makeDeviceId() {
  uint64_t mac = ESP.getEfuseMac();
  char buf[24];
  snprintf(buf, sizeof(buf), "HavaPaw-ESP32-%04X", (uint16_t)(mac & 0xFFFF));
  return String(buf);
}

// Join the Wi-Fi
bool connectWifi() {
  if (wifiSsid.isEmpty()) return false;
  WiFi.mode(WIFI_STA);
  esp_wifi_set_country_code("MY", true);  // Malaysia: channels 1-13 (default only scans 1-11 actively)
  WiFi.setTxPower(WIFI_POWER_11dBm);  // lower transmit power to reduce current spikes
  WiFi.begin(wifiSsid.c_str(), wifiPass.c_str());
  Serial.printf("Connecting WiFi SSID=%s\n", wifiSsid.c_str());
  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < 20000) {
    delay(250);
    Serial.print(".");
  }
  Serial.println();
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println(WiFi.localIP());
    notifyStatus("WIFI_OK");
    return true;
  }
  // Say why it failed (the ESP32 only sees 2.4 GHz networks)
  Serial.printf("WiFi failed, status %d. Scanning...\n", (int)WiFi.status());
  WiFi.disconnect();
  int n = WiFi.scanNetworks();
  int found = -1;
  for (int i = 0; i < n; i++) {
    if (WiFi.SSID(i) == wifiSsid) found = i;
  }
  if (found >= 0) {
    Serial.printf("  '%s' is visible (signal %d dBm, channel %d) -> check the Wi-Fi password\n",
                  wifiSsid.c_str(), WiFi.RSSI(found), WiFi.channel(found));
  } else {
    Serial.printf("  '%s' NOT visible -> hotspot off, out of range or 5 GHz only. Networks seen:\n",
                  wifiSsid.c_str());
    for (int i = 0; i < n && i < 10; i++) Serial.printf("    %s (%d dBm)\n", WiFi.SSID(i).c_str(), WiFi.RSSI(i));
  }
  WiFi.scanDelete();
  WiFi.begin(wifiSsid.c_str(), wifiPass.c_str());  // keep trying in the background
  notifyStatus("WIFI_FAIL");
  return false;
}

// Build one reading to send. False if the sensors are not ready
bool buildReading(String &body) {
  SensorSnapshot s = sensorsSnapshot();
  // Temperature is needed; heart rate is sent only when it is ready
  if (!s.tempValid) {
    notifyStatus("SENSOR_WAIT: temperature");
    return false;
  }
  if (!s.hrValid) Serial.println("Heart rate not ready, uploading without it");

  StaticJsonDocument<768> doc;
  doc["deviceId"] = deviceId;

  time_t now = time(nullptr);
  if (now > 100000) {
    char iso[32];
    strftime(iso, sizeof(iso), "%Y-%m-%dT%H:%M:%SZ", gmtime(&now));
    doc["timestamp"] = iso;
  }

  if (s.hrValid) doc["heartRate"] = s.heartRate;
  doc["temperature"] = roundf(s.tempC * 100.0f) / 100.0f;
  if (s.spo2Valid) doc["bloodOxygen"] = roundf(s.spo2);
  if (s.stepsValid) doc["steps"] = (int)s.steps;
  if (s.mpuOk) {
    // Latest movement sample
    doc["accelerometerX"] = roundf(s.ax * 1000.0f) / 1000.0f;
    doc["accelerometerY"] = roundf(s.ay * 1000.0f) / 1000.0f;
    doc["accelerometerZ"] = roundf(s.az * 1000.0f) / 1000.0f;
  }
  if (s.batteryPct >= 0) doc["batteryLevel"] = s.batteryPct;
  doc["skinContact"] = s.irLevel > SKIN_CONTACT_IR;

  if (haveFix && (millis() - lastFixMs) < GPS_MAX_AGE_MS) {
    doc["latitude"] = lastLat;
    doc["longitude"] = lastLng;
  }

  serializeJson(doc, body);
  return true;
}

// Send a reading to the server
bool postCollarReading() {
  if (WiFi.status() != WL_CONNECTED) {
    if (!connectWifi()) return false;
  }
  if (ingestUrl.isEmpty() || deviceToken.length() != 64) {
    notifyStatus("ERROR:missing_config");
    return false;
  }

  for (int i = 0; i < 20 && time(nullptr) < 100000; i++) {
    delay(250);
  }
  if (time(nullptr) < 100000) {
    notifyStatus("TIME_WAIT");
    return false;
  }

  String body;
  if (!buildReading(body)) return false;

  // HTTPS needs about 40 KB of free memory
  Serial.printf("Free memory %u bytes (largest block %u)\n", ESP.getFreeHeap(), ESP.getMaxAllocHeap());

  WiFiClientSecure client;
  client.setCACert(GOOGLE_ROOT_CAS);
  client.setHandshakeTimeout(30);  // seconds; the handshake is slower at 80 MHz
  HTTPClient http;
  http.setConnectTimeout(15000);
  http.setTimeout(15000);
  http.begin(client, ingestUrl);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-Device-Token", deviceToken);
  int code = http.POST(body);
  String resp = http.getString();
  http.end();

  Serial.printf("Ingest POST %d: %s\n", code, resp.c_str());
  if (code < 0) {
    char tlsError[128] = "";
    client.lastError(tlsError, sizeof(tlsError));
    Serial.printf("  HTTP error: %s | TLS error: %s\n", http.errorToString(code).c_str(), tlsError);
  }
  if (code >= 200 && code < 300) {
    notifyStatus("FIREBASE_OK");
    return true;
  }
  notifyStatus("FIREBASE_FAIL");
  return false;
}

// Save the Wi-Fi details sent by the app
void applyConfigJson(const String &json) {
  StaticJsonDocument<768> doc;
  DeserializationError err = deserializeJson(doc, json);
  if (err) {
    notifyStatus("ERROR:bad_json");
    return;
  }

  wifiSsid = doc["ssid"] | "";
  wifiPass = doc["pass"] | "";
  ingestUrl = doc["url"] | "";
  deviceToken = doc["token"] | "";
  String incomingId = doc["deviceId"] | "";
  if (incomingId.length() > 0) deviceId = incomingId;

  prefs.begin("havapaw", false);
  prefs.putString("ssid", wifiSsid);
  prefs.putString("pass", wifiPass);
  prefs.putString("url", ingestUrl);
  prefs.putString("token", deviceToken);
  prefs.putString("deviceId", deviceId);
  prefs.end();

  if (deviceIdChar) deviceIdChar->setValue(deviceId.c_str());

  provisionPending = true;
}

// Runs when the app sends Wi-Fi details
class ConfigCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *characteristic) override {
    String value = characteristic->getValue().c_str();
    if (value.length() == 0) return;
    configBuffer += value;
    // Got the full message
    if (configBuffer.indexOf('{') >= 0 && configBuffer.lastIndexOf('}') > configBuffer.indexOf('{')) {
      String json = configBuffer.substring(configBuffer.indexOf('{'), configBuffer.lastIndexOf('}') + 1);
      configBuffer = "";
      applyConfigJson(json);
    }
  }
};

// Runs when the app connects or disconnects
class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *server) override {
    Serial.println("BLE client connected");
  }
  void onDisconnect(BLEServer *server) override {
    Serial.println("BLE client disconnected");
    if (bleOn) {
      delay(100);
      server->startAdvertising();
    }
  }
};

// Start Bluetooth for pairing
void setupBle() {
  BLEDevice::init(deviceId.c_str());
  BLEDevice::setMTU(517);  // lets the app send the Wi-Fi settings in larger pieces
  BLEDevice::setPower(ESP_PWR_LVL_N0);  // lower transmit power: less current, fine at room distances
  BLEServer *server = BLEDevice::createServer();
  bleServer = server;
  bleOn = true;
  server->setCallbacks(new ServerCallbacks());

  BLEService *service = server->createService(SERVICE_UUID);

  BLECharacteristic *configChar = service->createCharacteristic(
      CONFIG_CHAR_UUID,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  configChar->setCallbacks(new ConfigCallbacks());

  statusChar = service->createCharacteristic(
      STATUS_CHAR_UUID,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  statusChar->addDescriptor(new BLE2902());
  statusChar->setValue("READY");

  deviceIdChar = service->createCharacteristic(
      DEVICE_ID_CHAR_UUID,
      BLECharacteristic::PROPERTY_READ);
  deviceIdChar->setValue(deviceId.c_str());

  service->start();

  BLEAdvertising *advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(SERVICE_UUID);
  advertising->setScanResponse(true);
  advertising->setMinPreferred(0x06);
  BLEDevice::startAdvertising();
  Serial.println("BLE advertising as " + deviceId);
}

// Turn Bluetooth off to free memory (restart to pair again)
void shutdownBle() {
  if (!bleOn) return;
  BLEDevice::getAdvertising()->stop();
  statusChar = nullptr;
  deviceIdChar = nullptr;
  bleOn = false;
  bleServer = nullptr;
  BLEDevice::deinit(true);
  Serial.printf("Bluetooth off to free memory for uploads (restart the collar to pair again). Free memory %u bytes\n",
                ESP.getFreeHeap());
}

// Load the saved Wi-Fi details
void loadSavedConfig() {
  prefs.begin("havapaw", true);
  wifiSsid = prefs.getString("ssid", "");
  wifiPass = prefs.getString("pass", "");
  ingestUrl = prefs.getString("url", "");
  deviceToken = prefs.getString("token", "");
  deviceId = prefs.getString("deviceId", "");
  prefs.end();
  if (deviceId.isEmpty()) deviceId = makeDeviceId();
}

// Start the collar
void setup() {
#if DISABLE_BROWNOUT_DETECTOR
  WRITE_PERI_REG(RTC_CNTL_BROWN_OUT_REG, 0);
#endif
  Serial.begin(115200);
  delay(500);
  Serial.printf("HavaPaw collar starting (brownout detector %s)\n",
                DISABLE_BROWNOUT_DETECTOR ? "OFF" : "on");
  setCpuFrequencyMhz(80);
  loadSavedConfig();

#if USB_MODE
  Serial.println("USB mode: no Bluetooth or Wi-Fi, readings go over the cable");
  Serial.println("Device ID: " + deviceId);
  sensorsBegin();
  gpsSerial.begin(9600, SERIAL_8N1, GPS_RX_PIN, GPS_TX_PIN);
  notifyStatus("READY");
  return;
#endif

  // Start Bluetooth before the sensors
  Serial.println("Starting Bluetooth...");
  setupBle();
  delay(200);
  sensorsBegin();
  gpsSerial.begin(9600, SERIAL_8N1, GPS_RX_PIN, GPS_TX_PIN);
  notifyStatus("READY");

  // Get the time from the internet
  configTime(0, 0, "pool.ntp.org", "time.nist.gov");

  if (!wifiSsid.isEmpty()) {
    connectWifi();
  }
  // Already paired: keep Bluetooth on for a short time in case of re-pairing
  if (!deviceToken.isEmpty()) bleOffAt = BLE_PAIRING_WINDOW_MS;
}

// Read the GPS
void updateGps() {
  while (gpsSerial.available() > 0) gps.encode(gpsSerial.read());
  if (gps.location.isValid() && gps.location.isUpdated()) {
    lastLat = gps.location.lat();
    lastLng = gps.location.lng();
    lastFixMs = millis();
    haveFix = true;
  }

  // Every 30 seconds, print the GPS status to find out why there is no position
  static unsigned long lastGpsLogMs = 0;
  if (millis() - lastGpsLogMs > 30000) {
    lastGpsLogMs = millis();
    if (gps.charsProcessed() < 10) {
      // Nothing from the module at all: check power and the TX/RX wires
      Serial.println("[GPS] no data from the GPS module: check its power and that GPS TX goes to ESP32 pin 16");
    } else {
      Serial.printf("[GPS] satellites=%u fix=%s chars=%lu bad=%lu\n",
                    gps.satellites.isValid() ? (unsigned)gps.satellites.value() : 0,
                    gps.location.isValid() ? "yes" : "no (needs open sky, first fix can take 5-15 min)",
                    (unsigned long)gps.charsProcessed(), (unsigned long)gps.failedChecksum());
    }
  }
}

// Main loop
void loop() {
  updateGps();

#if USB_MODE
  // USB mode: one reading every 30 seconds over the cable
  if (millis() - lastPostMs > POST_INTERVAL_MS) {
    lastPostMs = millis();
    String body;
    if (buildReading(body)) Serial.println("DATA " + body);
    else Serial.println("Device ID: " + deviceId);
  }
  delay(20);
  return;
#endif

  if (provisionPending) {
    provisionPending = false;
    if (connectWifi()) {
      // Give the app time to finish, then turn Bluetooth off
      bleOffAt = millis() + BLE_OFF_AFTER_PAIRING_MS;
    }
  }

  // Paired and online: turn Bluetooth off
  if (bleOn && bleOffAt != 0 && millis() > bleOffAt && !deviceToken.isEmpty() &&
      WiFi.status() == WL_CONNECTED && bleServer && bleServer->getConnectedCount() == 0) {
    shutdownBle();
  }

  // Every 30 seconds, say why nothing is uploading yet
  static unsigned long lastWaitMs = 0;
  bool readyToUpload = !bleOn && WiFi.status() == WL_CONNECTED && !deviceToken.isEmpty();
  if (!readyToUpload && millis() - lastWaitMs > POST_INTERVAL_MS) {
    lastWaitMs = millis();
    Serial.printf("[UPLOAD WAIT] paired=%s wifi=%s bluetooth=%s phones=%u bluetooth_off_in=%lds\n",
                  deviceToken.isEmpty() ? "no (pair from the app)" : "yes",
                  WiFi.status() == WL_CONNECTED ? "connected" : "not connected",
                  bleOn ? "on" : "off",
                  (unsigned)(bleServer ? bleServer->getConnectedCount() : 0),
                  bleOffAt == 0 ? -1L : (long)(bleOffAt - millis()) / 1000);
  }

  // Upload every 30 seconds
  if (!bleOn && WiFi.status() == WL_CONNECTED && !deviceToken.isEmpty() &&
      millis() - lastPostMs > POST_INTERVAL_MS) {
    lastPostMs = millis();
    postCollarReading();
  }

  delay(20);
}
