import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'notification_service.dart';
import 'session_monitor.dart';

// Sign up, log in, log out and profile changes
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  // The signed-in user
  static User? get currentUser => _auth.currentUser;
  // Tells the app when the user signs in or out
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Create an account
  static Future<UserCredential?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _db.collection('users').doc(cred.user!.uid).set({
      'name': name,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await cred.user!.updateDisplayName(name);
    return cred;
  }

  // Log in with email and password
  static Future<UserCredential?> login({
    required String email,
    required String password,
  }) async {
    return _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  // Log out
  static Future<void> signOut() async {
    await SessionMonitor.markManualSignOut(email: _auth.currentUser?.email);
    await NotificationService.removeTokenForCurrentUser();
    await _auth.signOut();
  }

  // Get the user's name
  static Future<String> getUserName() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return '';
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data()?['name'] ?? '';
  }

  // Change the user's name
  static Future<void> updateProfile({required String name}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    await _db.collection('users').doc(uid).update({'name': name});
    await _auth.currentUser!.updateDisplayName(name);
  }

  // Send a password reset email
  static Future<void> resetPassword({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Log in with Google
  static Future<UserCredential?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _auth.signInWithCredential(credential);

    final userDoc = await _db.collection('users').doc(userCredential.user!.uid).get();
    if (!userDoc.exists) {
      await _db.collection('users').doc(userCredential.user!.uid).set({
        'name': userCredential.user!.displayName ?? '',
        'email': userCredential.user!.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    return userCredential;
  }
}
