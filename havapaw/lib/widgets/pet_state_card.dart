import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../models/collar_data.dart';
import '../models/pet.dart';
import '../services/pet_state_service.dart';
import '../theme/app_theme.dart';
import 'collar_status_bar.dart';

/// A clear one-line note of what the pet is doing right now (resting, active, needs attention...).
/// Rebuilds every 30 s so it switches to "Collar offline" when readings stop.
class PetStateCard extends StatelessWidget {
  final CollarData? reading;
  final Pet pet;
  final DateTime? now; // for tests

  const PetStateCard({super.key, required this.reading, required this.pet, this.now});

  static (IconData, Color) styleFor(PetState s) => switch (s) {
        PetState.noData => (Icons.hourglass_empty_rounded, AppColors.textGrey),
        PetState.offline => (Icons.cloud_off_rounded, AppColors.textGrey),
        PetState.notWorn => (Icons.link_off_rounded, const Color(0xFFB45309)),
        PetState.attention => (Icons.error_rounded, AppColors.alertRed),
        PetState.watch => (Icons.warning_rounded, AppColors.amber),
        PetState.resting => (Icons.bedtime_rounded, const Color(0xFF6366F1)),
        PetState.active => (Icons.directions_walk_rounded, AppColors.primaryTeal),
        PetState.veryActive => (Icons.directions_run_rounded, const Color(0xFF16A34A)),
      };

  @override
  Widget build(BuildContext context) {
    if (now != null) return _build(context);
    return RefreshEvery(builder: _build);
  }

  Widget _build(BuildContext context) {
    final info = PetStateService.describe(reading, pet, now: now);
    final (icon, color) = styleFor(info.state);
    final key = info.state.name;
    final args = {'pet': pet.name};
    final title = 'ps_${key}_title'.tr(namedArgs: args);
    final desc = 'ps_${key}_desc'.tr(namedArgs: args);
    final updated = info.updatedAt;

    return Semantics(
      container: true,
      label: '${'current_state'.tr()}: $title. $desc',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'current_state'.tr().toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                      if (updated != null)
                        Text(
                          CollarStatusBar.timeAgo(updated, now: now),
                          style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.slateDark),
                  ),
                  const SizedBox(height: 2),
                  Text(desc, style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey, height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
