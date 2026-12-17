import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../firebase_options.dart';

const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  'havapaw_channel',
  'HavaPaw Notifications',
  description: 'Notifications from HavaPaw app',
  importance: Importance.max,
);

// Handles push notifications received while the app is in the background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

// Sets up Firebase and local notifications.
class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static String? fcmToken;

  /// An alert notification the user tapped, waiting for the home screen to open it.
  /// Holds the push data: type, petId and alertId.
  static final ValueNotifier<Map<String, String>?> pendingAlert = ValueNotifier(null);

  /// Returns the tapped alert (if any) and clears it so it only opens once.
  static Map<String, String>? takePendingAlert() {
    final value = pendingAlert.value;
    pendingAlert.value = null;
    return value;
  }

  static void _openFromData(Map<String, dynamic>? data) {
    if (data == null || data['type'] == null) return;
    pendingAlert.value = data.map((k, v) => MapEntry(k, '$v'));
  }

  static void _openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) _openFromData(decoded);
    } catch (e) {
      debugPrint('Notifications: bad payload $e');
    }
  }

  // Initializes notification permissions and listeners.
  static Future<void> initialize() async {
    await _requestPermissions();
    await _initializeLocalNotifications();
    await _getFCMToken();

    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) saveTokenForCurrentUser();
    });

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
    FirebaseMessaging.instance.getInitialMessage().then(_handleInitialMessage);
  }

  // Asks the user for notification permission.
  static Future<void> _requestPermissions() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  // Sets up local notification settings for Android and iOS.
  static Future<void> _initializeLocalNotifications() async {
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );

    await _localNotifications.initialize(
      initializationSettings,
      // Tapping a notification shown while the app was open
      onDidReceiveNotificationResponse: (r) => _openFromPayload(r.payload),
    );

    // The app was started by tapping one of those notifications
    try {
      final launch = await _localNotifications.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) _openFromPayload(launch!.notificationResponse?.payload);
    } catch (e) {
      debugPrint('Notifications: $e');
    }

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_androidChannel);
  }

  // Gets the Firebase Cloud Messaging token for this device.
  static Future<void> _getFCMToken() async {
    try {
      fcmToken = await _messaging.getToken();
      _messaging.onTokenRefresh.listen((newToken) {
        fcmToken = newToken;
        saveTokenForCurrentUser();
      });
    } catch (_) {
      // Token may not be available on all platforms during development.
    }
  }

  // Stores the FCM token at users/{uid}/fcmTokens/{token}.
  static Future<void> saveTokenForCurrentUser() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final token = fcmToken;
    if (uid == null || token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('fcmTokens')
          .doc(token)
          .set({
        'token': token,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Will be retried on the next sign-in or token refresh.
    }
  }

  static Future<void> removeTokenForCurrentUser() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final token = fcmToken;
    if (uid == null || token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('fcmTokens')
          .doc(token)
          .delete();
    } catch (e) {
      debugPrint('Notifications: $e'); // non-fatal, logged for debugging
    }
  }

  // Shows a local notification when a push message arrives in the foreground.
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    await _showLocalNotification(
      title: message.notification?.title ?? 'New Notification',
      body: message.notification?.body ?? '',
      payload: jsonEncode(message.data),
    );
  }

  // Runs when the user opens the app from a notification.
  static void _handleMessageOpenedApp(RemoteMessage message) => _openFromData(message.data);

  // Runs when the app was opened from a terminated state via notification.
  static void _handleInitialMessage(RemoteMessage? message) => _openFromData(message?.data);

  /// Shows a notification on this phone (used when emergency mode is turned on).
  static Future<void> showLocal({required String title, required String body}) async {
    try {
      await _showLocalNotification(title: title, body: body);
    } catch (e) {
      debugPrint('Notifications: $e');
    }
  }

  // Displays a notification on the device.
  static Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        'havapaw_channel',
        'HavaPaw Notifications',
        channelDescription: 'Notifications from HavaPaw app',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }
}
