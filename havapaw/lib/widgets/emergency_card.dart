import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/collar_data.dart';
import '../models/pet.dart';
import '../services/emergency_mode_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'emergency_share_sheet.dart';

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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('emergency_sharing_stopped'.tr())));
        }
      } else {
        final linkOk = await EmergencyModeService.activateEmergencyMode(
          petId: widget.petId,
          level: EmergencyLevel.warning,
          currentData: widget.latestReading,
          petName: widget.pet.name,
        );
        await NotificationService.showLocal(
          title: 'emergency_on_title'.tr(namedArgs: {'name': widget.pet.name}),
          body: 'emergency_on_body'.tr(),
        );
        await _loadLocation();
        if (!linkOk) debugPrint('Emergency mode: on without a live link; the last position will be shared');
        // Straight to telling the emergency contacts
        if (mounted) await showEmergencyShareSheet(context, petId: widget.petId, petName: widget.pet.name);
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

  Future<void> _share({bool active = false}) async {
    // In an emergency: send the live link to the emergency contacts
    if (active) {
      await showEmergencyShareSheet(context, petId: widget.petId, petName: widget.pet.name);
      return;
    }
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
        return EmergencyCardView(
          petName: widget.pet.name,
          active: active,
          busy: _busy,
          loadingLocation: _loadingLocation,
          locationLabel: _location != null ? _timeLabel(_location!.time) : null,
          onToggle: () => _toggle(active),
          onShare: () => _share(active: active),
          onRefresh: _loadLocation,
        );
      },
    );
  }
}

/// How the emergency card looks. Kept apart from the data so it can be previewed and tested.
class EmergencyCardView extends StatelessWidget {
  final String petName;
  final bool active;
  final bool busy;
  final bool loadingLocation;
  final String? locationLabel; // null when there is no GPS position yet
  final VoidCallback onToggle;
  final VoidCallback onShare;
  final VoidCallback onRefresh;

  const EmergencyCardView({
    super.key,
    required this.petName,
    required this.active,
    required this.busy,
    required this.loadingLocation,
    required this.locationLabel,
    required this.onToggle,
    required this.onShare,
    required this.onRefresh,
  });

  static const _red = AppColors.alertRed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: active ? const Color(0xFFFEF2F2) : AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active ? _red.withValues(alpha: 0.45) : AppColors.divider,
          width: active ? 1.5 : 1,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: active ? _red : _red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.emergency_rounded, color: active ? Colors.white : _red, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'emergency_mode'.tr(),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slateDark),
                          ),
                        ),
                        if (active) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: _red, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              'active'.tr().toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                letterSpacing: 0.5,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (active ? 'emergency_short_active' : 'emergency_short').tr(namedArgs: {'name': petName}),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey, height: 1.3),
                    ),
                  ],
                ),
              ),
              if (!active) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: busy ? null : onToggle,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _red,
                    side: BorderSide(color: _red.withValues(alpha: 0.6)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: _red))
                      : Text('emergency_turn_on'.tr(),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // Last known GPS position
          Container(
            padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
            decoration: BoxDecoration(
              color: active ? Colors.white : AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  locationLabel != null ? Icons.location_on_rounded : Icons.location_off_rounded,
                  size: 18,
                  color: locationLabel != null ? AppColors.primaryTeal : AppColors.textGrey,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    loadingLocation
                        ? 'emergency_checking_gps'.tr()
                        : locationLabel != null
                            ? '${'emergency_last_gps'.tr()}: $locationLabel'
                            : 'emergency_no_gps_short'.tr(),
                    style: const TextStyle(fontSize: 12, color: AppColors.slateDark),
                  ),
                ),
                IconButton(
                  tooltip: 'refresh'.tr(),
                  onPressed: loadingLocation ? null : onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 18, color: AppColors.textGrey),
                  visualDensity: VisualDensity.compact,
                ),
                if (!active)
                  TextButton(
                    onPressed: loadingLocation ? null : onShare,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primaryTeal,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 36),
                    ),
                    child: Text('share'.tr(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          if (active) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: loadingLocation ? null : onShare,
                    icon: const Icon(Icons.share_location_rounded, size: 18),
                    label: Text('share_location'.tr(), style: const TextStyle(fontSize: 13.5)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _red,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: busy ? null : onToggle,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.slateDark,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.divider),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('emergency_turn_off'.tr(), style: const TextStyle(fontSize: 13.5)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
