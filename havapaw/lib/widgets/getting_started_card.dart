import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/geofence.dart';
import '../models/pet.dart';
import '../services/geofence_service.dart';
import '../theme/app_theme.dart';

/// A short checklist for new users: add a pet, connect the collar, set a safe zone.
/// Each step is a button that takes them to the right place. It hides itself once
/// everything is done, or when the user closes it.
class GettingStartedCard extends StatefulWidget {
  final Pet? pet; // null when no pet has been added yet
  final VoidCallback onAddPet;
  final VoidCallback onConnectCollar;
  final VoidCallback onSetSafeZone;

  const GettingStartedCard({
    super.key,
    required this.pet,
    required this.onAddPet,
    required this.onConnectCollar,
    required this.onSetSafeZone,
  });

  static const _prefsKey = 'getting_started_hidden';

  @override
  State<GettingStartedCard> createState() => _GettingStartedCardState();
}

class _GettingStartedCardState extends State<GettingStartedCard> {
  bool _hidden = true; // stay hidden until we know the user has not closed it

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _hidden = p.getBool(GettingStartedCard._prefsKey) ?? false);
    }).catchError((Object e) {
      debugPrint('GettingStartedCard: $e');
      if (mounted) setState(() => _hidden = false);
    });
  }

  void _close() {
    setState(() => _hidden = true);
    SharedPreferences.getInstance()
        .then((p) => p.setBool(GettingStartedCard._prefsKey, true))
        .catchError((Object e) {
      debugPrint('GettingStartedCard: $e');
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final pet = widget.pet;
    final petId = pet?.id;
    return StreamBuilder<List<Geofence>>(
      stream: petId == null ? Stream.value(const []) : GeofenceService.getGeofencesForPet(petId),
      builder: (context, snap) {
        final steps = [
          (pet != null, Icons.pets_rounded, 'gs_add_pet', 'gs_add_pet_desc', widget.onAddPet),
          (pet != null && pet.collarId.isNotEmpty, Icons.bluetooth_rounded, 'gs_collar', 'gs_collar_desc',
              widget.onConnectCollar),
          ((snap.data ?? const []).isNotEmpty, Icons.shield_rounded, 'gs_zone', 'gs_zone_desc', widget.onSetSafeZone),
        ];
        final done = steps.where((s) => s.$1).length;
        if (done == steps.length) return const SizedBox.shrink();
        // The first unfinished step is the one to do next
        final next = steps.indexWhere((s) => !s.$1);

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.flag_rounded, color: AppColors.primaryTeal, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('gs_title'.tr(),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
                  ),
                  Text('gs_progress'.tr(namedArgs: {'done': '$done', 'total': '${steps.length}'}),
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                  IconButton(
                    tooltip: 'close'.tr(),
                    onPressed: _close,
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textGrey),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: done / steps.length,
                    minHeight: 6,
                    backgroundColor: AppColors.divider,
                    color: AppColors.primaryTeal,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < steps.length; i++)
                _StepRow(
                  number: i + 1,
                  done: steps[i].$1,
                  isNext: i == next,
                  icon: steps[i].$2,
                  title: steps[i].$3.tr(),
                  desc: steps[i].$4.tr(),
                  // Later steps need the earlier ones (a collar needs a pet)
                  onTap: steps[i].$1 || (i > 0 && !steps[0].$1) ? null : steps[i].$5,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StepRow extends StatelessWidget {
  final int number;
  final bool done;
  final bool isNext;
  final IconData icon;
  final String title;
  final String desc;
  final VoidCallback? onTap;

  const _StepRow({
    required this.number,
    required this.done,
    required this.isNext,
    required this.icon,
    required this.title,
    required this.desc,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '${done ? 'gs_done'.tr() : ''} $title. $desc',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? AppColors.primaryTeal : (isNext ? AppColors.lightTeal : AppColors.background),
                  border: Border.all(color: done || isNext ? AppColors.primaryTeal : AppColors.divider),
                ),
                child: done
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                    : Text('$number',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isNext ? AppColors.primaryTeal : AppColors.textGrey)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: done ? AppColors.textGrey : AppColors.slateDark,
                          decoration: done ? TextDecoration.lineThrough : null,
                        )),
                    if (!done)
                      Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.3)),
                  ],
                ),
              ),
              if (isNext && onTap != null)
                Container(
                  margin: const EdgeInsets.only(left: 8, right: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.primaryTeal, borderRadius: BorderRadius.circular(20)),
                  child: Text('gs_start'.tr(),
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                )
              else if (!done && onTap != null)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
