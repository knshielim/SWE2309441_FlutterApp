import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/emergency_contacts_screen.dart';
import '../services/emergency_contacts_service.dart';
import '../services/live_share_service.dart';
import '../theme/app_theme.dart';

/// Message sent to contacts. Kept separate so it can be tested.
String emergencyMessage(String petName, String url) =>
    'emergency_live_message'.tr(namedArgs: {'name': petName, 'url': url});

Uri smsUri(EmergencyContact c, String message) =>
    Uri.parse('sms:${c.smsNumber}?body=${Uri.encodeComponent(message)}');

Uri whatsappUri(EmergencyContact c, String message) =>
    Uri.parse('https://wa.me/${c.whatsappNumber}?text=${Uri.encodeComponent(message)}');

/// Opens the sheet that sends the live-location link to the owner's emergency contacts.
/// Starts sharing first if it is not running yet.
Future<void> showEmergencyShareSheet(BuildContext context, {required String petId, required String petName}) async {
  String token;
  try {
    token = await LiveShareService.currentToken(petId) ?? await LiveShareService.start(petId: petId, petName: petName);
  } catch (e) {
    debugPrint('LiveShare: $e');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('emergency_error'.tr())));
    }
    return;
  }
  // The phone's position stands in until the collar has a GPS fix
  unawaited(LiveShareService.savePhonePosition(token));
  if (!context.mounted) return;
  final url = LiveShareService.urlFor(token);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.cardWhite,
    builder: (_) => _ShareSheet(petName: petName, url: url),
  );
}

class _ShareSheet extends StatelessWidget {
  final String petName;
  final String url;

  const _ShareSheet({required this.petName, required this.url});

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
    final message = emergencyMessage(petName, url);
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
                Text('send_live_location_desc'.tr(namedArgs: {'name': petName}),
                    style: const TextStyle(fontSize: 13, color: AppColors.textGrey, height: 1.4)),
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
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())),
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                        label: Text(contacts.isEmpty ? 'ec_add'.tr() : 'emergency_contacts'.tr()),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryTeal,
                          side: const BorderSide(color: AppColors.primaryTeal),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: message));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text('emergency_copied_body'.tr())));
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text('copy_link'.tr()),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.slateDark,
                          side: const BorderSide(color: AppColors.divider),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
