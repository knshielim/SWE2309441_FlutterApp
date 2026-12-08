import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/collar_data.dart';
import '../models/pet.dart';
import '../services/emergency_mode_service.dart';
import '../theme/app_theme.dart';

/// Emergency mode: for when the pet is lost or seriously unwell.
/// Marks the pet as in an emergency and lets the owner send the collar's
/// last GPS position to someone else (copied as a Google Maps link).
class EmergencyCard extends StatefulWidget {
  final String petId;
  final Pet pet;
  final CollarData? latestReading;

  const EmergencyCard({super.key, required this.petId, required this.pet, this.latestReading});

  @override
  State<EmergencyCard> createState() => _EmergencyCardState();
}

class _EmergencyCardState extends State<EmergencyCard> {
  PetLocation? _location;
  bool _loadingLocation = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  @override
  void didUpdateWidget(EmergencyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new reading with a GPS fix replaces the stored position straight away.
    final r = widget.latestReading;
    if (r != null && r.latitude != null && r.longitude != null && !(r.latitude == 0 && r.longitude == 0) &&
        (_location == null || r.timestamp.isAfter(_location!.time))) {
      setState(() => _location = PetLocation(r.latitude!, r.longitude!, r.timestamp));
    }
    if (oldWidget.petId != widget.petId) _loadLocation();
  }

  Future<void> _loadLocation() async {
    setState(() => _loadingLocation = true);
    PetLocation? found;
    try {
      found = await EmergencyModeService.findLastKnownLocation(widget.petId);
    } catch (_) {
      found = null;
    }
    if (mounted) {
      setState(() {
        _location = found;
        _loadingLocation = false;
      });
    }
  }

  String _timeLabel(DateTime t) {
    final local = t.toLocal();
    final diff = DateTime.now().difference(local);
    final String ago;
    if (diff.inMinutes < 1) {
      ago = 'emergency_just_now'.tr();
    } else if (diff.inHours < 1) {
      ago = 'emergency_minutes_ago'.tr(namedArgs: {'n': '${diff.inMinutes}'});
    } else if (diff.inDays < 1) {
      ago = 'emergency_hours_ago'.tr(namedArgs: {'n': '${diff.inHours}'});
    } else {
      ago = 'emergency_days_ago'.tr(namedArgs: {'n': '${diff.inDays}'});
    }
    return '${DateFormat('d MMM, HH:mm').format(local)} ($ago)';
  }

  Future<void> _toggle(bool active) async {
    if (!active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('emergency_confirm_title'.tr()),
          content: Text('emergency_confirm_body'.tr(namedArgs: {'name': widget.pet.name})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('cancel'.tr())),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('activate'.tr(), style: const TextStyle(color: AppColors.alertRed)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    try {
      if (active) {
        await EmergencyModeService.deactivateEmergencyMode(widget.petId);
      } else {
        await EmergencyModeService.activateEmergencyMode(
          petId: widget.petId,
          level: EmergencyLevel.warning,
          currentData: widget.latestReading,
        );
        await _loadLocation();
      }
    } catch (e) {
      debugPrint('Emergency mode: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('emergency_error'.tr())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_location == null) {
      await _loadLocation();
    }
    if (!mounted) return;
    final loc = _location;
    if (loc == null) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('emergency_no_gps_title'.tr()),
          content: Text('emergency_no_gps'.tr()),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('ok'.tr()))],
        ),
      );
      return;
    }
    final message = 'emergency_share_message'.tr(namedArgs: {
      'name': widget.pet.name,
      'time': DateFormat('d MMM, HH:mm').format(loc.time.toLocal()),
      'url': loc.mapsUrl,
    });
    await Clipboard.setData(ClipboardData(text: message));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('emergency_copied'.tr()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('emergency_copied_body'.tr(), style: const TextStyle(fontSize: 13, color: AppColors.textGrey)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
              child: SelectableText(message, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('ok'.tr()))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: EmergencyModeService.getEmergencyStatus(widget.petId),
      builder: (context, snapshot) {
        final active = (snapshot.data?['emergencyMode'] ?? false) == true;
        final fg = active ? Colors.white : AppColors.slateDark;
        final sub = active ? Colors.white.withValues(alpha: 0.9) : AppColors.textGrey;

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [AppColors.alertRed, Color(0xFFDC2626)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: active ? null : AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: active ? AppColors.alertRed : AppColors.divider, width: active ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: active ? Colors.white.withValues(alpha: 0.2) : AppColors.alertRed.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.emergency_rounded, color: active ? Colors.white : AppColors.alertRed, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('emergency_mode'.tr(),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg)),
                  ),
                  if (active)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                      child: Text('active'.tr(),
                          style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                (active ? 'emergency_active_desc' : 'emergency_explain').tr(namedArgs: {'name': widget.pet.name}),
                style: TextStyle(fontSize: 13, height: 1.35, color: sub),
              ),
              const SizedBox(height: 12),
              // Last known GPS position
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_location != null ? Icons.location_on_rounded : Icons.location_off_rounded, size: 18, color: sub),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _loadingLocation
                        ? Text('emergency_checking_gps'.tr(), style: TextStyle(fontSize: 12, color: sub))
                        : Text(
                            _location != null
                                ? '${'emergency_last_gps'.tr()}: ${_timeLabel(_location!.time)}'
                                : 'emergency_no_gps_short'.tr(),
                            style: TextStyle(fontSize: 12, color: sub),
                          ),
                  ),
                  InkWell(
                    onTap: _loadingLocation ? null : _loadLocation,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(Icons.refresh_rounded, size: 18, color: sub),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : () => _toggle(active),
                      icon: Icon(active ? Icons.check_circle_rounded : Icons.emergency_rounded, size: 18),
                      label: Text(active ? 'deactivate'.tr() : 'activate'.tr(), style: const TextStyle(fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: active ? Colors.white : AppColors.alertRed,
                        foregroundColor: active ? AppColors.alertRed : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _loadingLocation ? null : _share,
                      icon: const Icon(Icons.share_location_rounded, size: 18),
                      label: Text('share_location'.tr(), style: const TextStyle(fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: active ? Colors.white.withValues(alpha: 0.2) : AppColors.primaryTeal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
