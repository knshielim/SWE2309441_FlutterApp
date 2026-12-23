import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'privacy_policy_screen.dart';
import 'terms_of_service_screen.dart';

// Raise this when the data use changes, so users are asked again
const int kConsentVersion = 1;

// Asks for consent before using the app
class ConsentGate extends StatefulWidget {
  const ConsentGate({super.key});

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

// Shows the consent page if needed
class _ConsentGateState extends State<ConsentGate> {
  bool? _consented;
  bool _agreeTerms = false;
  bool _agreeData = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Check if the user already agreed
  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _consented = true); // not signed in, nothing to ask
      return;
    }
    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final consent = doc.data()?['consent'];
      final version = consent is Map ? (consent['version'] as num?)?.toInt() : null;
      if (!mounted) return;
      setState(() {
        _consented = version != null && version >= kConsentVersion;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _consented = false;
        _error = 'consent_check_error'.tr();
      });
    }
  }

  // Save that the user agreed
  Future<void> _accept() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'consent': {
          'version': kConsentVersion,
          'acceptedAt': FieldValue.serverTimestamp(),
          'termsAndPrivacy': true,
          'healthLocationData': true,
          'aiProcessing': true,
        },
      }, SetOptions(merge: true));
      if (!mounted) return;
      setState(() => _consented = true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'consent_save_error'.tr();
      });
    }
  }

  // User said no, so sign out
  Future<void> _decline() async {
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (_consented == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.primaryTeal)),
      );
    }
    if (_consented == true) return const HomeScreen();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 8),
            const Icon(Icons.verified_user_rounded, size: 48, color: AppColors.primaryTeal),
            const SizedBox(height: 16),
            Text(
              'consent_title'.tr(),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.slateDark),
            ),
            const SizedBox(height: 12),
            Text('consent_p1'.tr(), style: const TextStyle(fontSize: 14, height: 1.5)),
            const SizedBox(height: 12),
            Text('consent_p2'.tr(), style: const TextStyle(fontSize: 14, height: 1.5)),
            const SizedBox(height: 12),
            Text('consent_p3'.tr(), style: const TextStyle(fontSize: 14, height: 1.5)),
            const SizedBox(height: 16),
            Wrap(
              children: [
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                  ),
                  child: Text('privacy_policy'.tr()),
                ),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TermsOfServiceScreen()),
                  ),
                  child: Text('terms_of_service'.tr()),
                ),
              ],
            ),
            CheckboxListTile(
              value: _agreeTerms,
              onChanged: _saving ? null : (v) => setState(() => _agreeTerms = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text('consent_agree_terms'.tr()),
            ),
            CheckboxListTile(
              value: _agreeData,
              onChanged: _saving ? null : (v) => setState(() => _agreeData = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text('consent_agree_data'.tr()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: (_agreeTerms && _agreeData && !_saving) ? _accept : null,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text('consent_agree_continue'.tr()),
            ),
            TextButton(
              onPressed: _saving ? null : _decline,
              child: Text('consent_decline'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
