import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/consent_screen.dart';
import 'services/notification_service.dart';
import 'services/selected_pet_service.dart';
import 'services/sound_service.dart';
import 'services/walk_state_service.dart';
import 'services/session_monitor.dart';
import 'services/medication_reminder_service.dart';
import 'dart:async';

// Starts the app and loads Firebase, language, and saved settings.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await EasyLocalization.ensureInitialized();

  // Sign-in history: whether this start found a saved sign-in
  DateTime? installedAt, updatedAt;
  try {
    final t = await const MethodChannel('havapaw/app_info').invokeMapMethod<String, dynamic>('installTimes');
    if (t != null) {
      installedAt = DateTime.fromMillisecondsSinceEpoch(t['installed'] as int);
      updatedAt = DateTime.fromMillisecondsSinceEpoch(t['updated'] as int);
    }
  } catch (_) {
    // Not on Android: install times are not needed
  }
  final startUser = FirebaseAuth.instance.currentUser;
  await SessionMonitor.logStart(signedIn: startUser != null, email: startUser?.email, installedAt: installedAt, updatedAt: updatedAt);

  await NotificationService.initialize();
  await SelectedPetService.loadSelectedPetId();
  await WalkStateService.loadWalkState();
  await SoundService.init();

  final prefs = await SharedPreferences.getInstance();
  final savedLangCode = prefs.getString('language_code') ?? 'en';
  Locale initialLocale = const Locale('en', 'US');

  if (savedLangCode == 'id') {
    initialLocale = const Locale('id', 'ID');
  } else if (savedLangCode == 'ms') {
    initialLocale = const Locale('ms', 'MY');
  } else if (savedLangCode == 'zh') {
    initialLocale = const Locale('zh', 'CN');
  }

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('id', 'ID'),
        Locale('ms', 'MY'),
        Locale('zh', 'CN'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('en', 'US'),
      startLocale: initialLocale,
      child: const HavaPawApp(),
    ),
  );
}

// Root widget that shows Login or Home based on auth state.
class HavaPawApp extends StatelessWidget {
  const HavaPawApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HavaPaw',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const AuthWrapper(),
        '/home': (context) => const AuthWrapper(),
      },
    );
  }
}

// Decides between the login screen and the app from the Firebase sign-in state.
// It is the only place that does this, so signing in or out never needs manual navigation
// and the screens cannot fight over which page to show.
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  // Created once: a new stream on every rebuild would reset the login page (and what was typed).
  final Stream<User?> _authChanges = FirebaseAuth.instance.authStateChanges();
  StreamSubscription<User?>? _monitor;

  @override
  void initState() {
    super.initState();
    // Separate listener that records sign-outs the user did not ask for
    _monitor = FirebaseAuth.instance.authStateChanges().listen((u) {
      SessionMonitor.onAuthState(u?.uid, email: u?.email);
      // Keep medication reminders on this phone in step with the signed-in account
      if (u != null) {
        MedicationReminderService.watch(u.uid);
      } else {
        MedicationReminderService.stop();
      }
    }, onError: (Object e) {
      // A sign-in stream error is not a sign-out: the user stays signed in
      debugPrint('Auth stream error: $e');
      SessionMonitor.log('Sign-in check failed: $e');
    });
  }

  @override
  void dispose() {
    _monitor?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authChanges,
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, snapshot) {
        // If the sign-in stream reports an error, snapshot.data becomes null even though
        // the user is still signed in. Falling back to currentUser keeps them in the app
        // instead of showing the login page; after a real sign-out currentUser is null too.
        final user = snapshot.data ?? FirebaseAuth.instance.currentUser;
        if (user == null) return const LoginScreen();
        return ConsentGate(key: ValueKey(user.uid));
      },
    );
  }
}
