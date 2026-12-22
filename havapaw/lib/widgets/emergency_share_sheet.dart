import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/emergency_contacts_screen.dart';
import '../services/emergency_contacts_service.dart';
import '../services/emergency_mode_service.dart';
import '../services/live_share_service.dart';
import '../theme/app_theme.dart';

/// Message sent to contacts. Kept separate so it can be tested.
String emergencyMessage(String petName, String url) =>
    'emergency_live_message'.tr(namedArgs: {'name': petName, 'url': url});

Uri smsUri(EmergencyContact c, String message) =>
    Uri.parse('sms:${c.smsNumber}?body=${Uri.encodeComponent(message)}');

Uri whatsappUri(EmergencyContact c, String message) =>
    Uri.parse('https://wa.me/${c.whatsappNumber}?text=${Uri.encodeComponent(message)}');

/// Short reason for a failed Firebase call, e.g. "permission-denied".
String _errorCode(Object e) => e is FirebaseException ? e.code : e.runtimeType.toString();

/// The pet's last known position for the fallback message: the collar's last
/// GPS fix, otherwise this phone's position. Null when neither is available.
Future<PetLocation?> _fallbackLocation(String petId) async {
  try {
    final collar = await EmergencyModeService.findLastKnownLocation(petId);
    if (collar != null) return collar;
  } catch (e) {
    debugPrint('LiveShare: collar position failed: $e');
  }
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
    final p = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 15),
    );
    return PetLocation(p.latitude, p.longitude, DateTime.now());
  } catch (e) {
    debugPrint('LiveShare: phone position failed: $e');
    return null;
  }
}

/// Opens the sheet that sends the live-location link to the owner's emergency contacts.
/// Starts sharing first if it is not running yet. If the live link cannot be created
/// (no internet, or the server rules are not deployed), the last known position is
/// sent instead, so the owner can always tell their contacts where the pet is.
Future<void> showEmergencyShareSheet(BuildContext context, {required String petId, required String petName}) async {
  String message;
  String? problem;
  try {
    final token =
        await LiveShareService.currentToken(petId) ?? await LiveShareService.start(petId: petId, petName: petName);
    // The phone's position stands in until the collar has a GPS fix
    unawaited(LiveShareService.savePhonePosition(token));
    message = emergencyMessage(petName, LiveShareService.urlFor(token));
  } catch (e) {
    debugPrint('LiveShare: live link failed: $e');
    problem = _errorCode(e);
    final loc = await _fallbackLocation(petId);
    if (!context.mounted) return;
    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('emergency_no_gps'.tr())));
      return;
    }
    message = 'emergency_share_message'.tr(namedArgs: {
      'name': petName,
      'time': DateFormat('d MMM, HH:mm').format(loc.time.toLocal()),
      'url': loc.mapsUrl,
    });
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.cardWhite,
    builder: (_) => _ShareSheet(petName: petName, message: message, problem: problem),
  );
}

class _ShareSheet extends StatelessWidget {
  final String petName;
  final String message;

  /// Set when the live link failed and the last known position is sent instead.
  final String? problem;

  const _ShareSheet({required this.petName, required this.message, this.problem});

  Future<void> _open(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('LiveShare: $e');
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('share_app_missing'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: StreamBuilder<List<EmergencyContact>>(
          stream: EmergencyContactsService.stream(),
          builder: (context, snap) {
            final contacts = snap.data ?? const <EmergencyContact>[];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('send_live_location'.tr(),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.slateDark)),
                const SizedBox(height: 6),
                Text(
                    problem == null
                        ? 'send_live_location_desc'.tr(namedArgs: {'name': petName})
                        : 'send_last_location_desc'.tr(namedArgs: {'name': petName}),
                    style: const TextStyle(fontSize: 13, color: AppColors.textGrey, height: 1.4)),
                if (problem != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'live_link_unavailable'.tr(namedArgs: {'code': problem!}),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.slateDark, height: 1.4),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (snap.hasData && contacts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('ec_none_share'.tr(), style: const TextStyle(fontSize: 13, color: AppColors.slateDark)),
                  ),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.4),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final c in contacts)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.lightTeal,
                                child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                                    style: const TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(c.phone, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                                  ],
                                ),
                              ),
                              IconButton.filledTonal(
                                tooltip: 'SMS',
                                onPressed: () => _open(context, smsUri(c, message)),
                                icon: const Icon(Icons.sms_rounded),
                              ),
                              const SizedBox(width: 6),
                              IconButton.filled(
                                tooltip: 'WhatsApp',
                                style: IconButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
                                onPressed: () => _open(context, whatsappUri(c, message)),
                                icon: const Icon(Icons.chat_rounded, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // One button per row: side by side, the longer labels were squeezed and wrapped
                _SheetButton(
                  icon: Icons.person_add_alt_1_rounded,
                  label: contacts.isEmpty ? 'ec_add'.tr() : 'emergency_contacts'.tr(),
                  color: AppColors.primaryTeal,
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())),
                ),
                const SizedBox(height: 8),
                _SheetButton(
                  icon: Icons.copy_rounded,
                  label: 'copy_link'.tr(),
                  color: AppColors.slateDark,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: message));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text('emergency_copied_body'.tr())));
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Full-width outlined button with its icon and label centred together.
class _SheetButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _SheetButton({required this.icon, required this.label, required this.color, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color == AppColors.slateDark ? AppColors.divider : color),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
        ),
      ),
    );
  }
}
