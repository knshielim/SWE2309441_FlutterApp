import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'home_screen.dart';
import '../utils/validators.dart';
import '../utils/save_helper.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/app_theme.dart';
import '../services/collar_data_service.dart';
import '../services/pet_service.dart';
import '../services/medication_service.dart';
import '../services/selected_pet_service.dart';
import '../services/health_intelligence_service.dart';
import '../widgets/collapsible_section.dart';
import '../widgets/pet_state_card.dart';
import '../widgets/shortcut_widgets.dart';
import '../widgets/emergency_card.dart';
import '../services/daily_summary_service.dart';
import '../models/collar_data.dart';
import '../models/daily_summary.dart';
import '../models/pet.dart';
import '../models/medication.dart';
import 'settings_screen.dart';
import 'health_trends_screen.dart';
import 'alert_history_screen.dart';
import '../widgets/collar_status_bar.dart';
import '../widgets/spike_check_in_card.dart';
import '../models/spike_check.dart';
import '../services/baseline_calibration_service.dart';
import 'health_journal_screen.dart';
import '../widgets/health_insight_cards.dart';
import '../models/collar_wear.dart';
import 'vet_report_preview_screen.dart';
import 'ai_insights_screen.dart';
import 'collar_connection_screen.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  // Opens the form to add or edit a medication.
  void _showMedicationForm({Medication? medication, required String petId}) {
    if (petId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('pet_id_missing'.tr())),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MedicationFormSheet(
        existingMedication: medication,
        petId: petId,
        onSave: (newMedication) async {
          if (medication == null) {
            await MedicationService.addMedication(newMedication);
          } else {
            await MedicationService.updateMedication(medication.id ?? '', newMedication.toMap());
          }
        },
      ),
    );
  }

  // Asks the user to confirm before deleting a medication.
  void _confirmDeleteMedication(String medicationId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('delete_medication'.tr(), style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text('delete_medication_confirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr(), style: const TextStyle(color: AppColors.textGrey)),
          ),
          ElevatedButton(
            onPressed: () async {
              await saveWithTimeout(MedicationService.deleteMedication(medicationId));
              if (mounted) Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              minimumSize: const Size(80, 40),
            ),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final fullName = user?.displayName ?? 'there';
    final firstName = fullName.split(' ')[0];
    
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with user profile
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'health_monitor'.tr(),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.slateDark),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  ),
                  child: CircleAvatar(
                    backgroundColor: AppColors.lightTeal,
                    radius: 22,
                    child: Text(
                      firstName.isNotEmpty ? firstName[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        color: AppColors.primaryTeal,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Header with pet name
            ValueListenableBuilder<int>(
              valueListenable: SelectedPetService.notifier,
              builder: (context, _, child) {
                return StreamBuilder<QuerySnapshot>(
                  stream: PetService.getPetsStream(),
                  builder: (context, petSnapshot) {
                    if (petSnapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primaryTeal)),
                      );
                    }
                    if (petSnapshot.hasError) {
                      return Center(child: Text('error_loading_pets'.tr()));
                    }
                    if (!petSnapshot.hasData || petSnapshot.data!.docs.isEmpty) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('no_pets_added'.tr(), style: const TextStyle(fontSize: 14, color: AppColors.textGrey)),
                          const SizedBox(height: 20),
                          _EmptyStateCard(),
                        ],
                      );
                    }
                    final pets = petSnapshot.data!.docs
                        .map((doc) => Pet.fromMap(doc.data() as Map<String, dynamic>, doc.id))
                        .toList();
                    final petIds = pets.map((pet) => pet.id!).toList();
                    SelectedPetService.ensureValidSelection(petIds);
                    final activePetIndex = SelectedPetService.activeIndex(petIds);
                    final pet = pets[activePetIndex];
                    final petId = pet.id ?? '';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${pet.name} · ${pet.type}', style: const TextStyle(fontSize: 14, color: AppColors.textGrey)),
                        const SizedBox(height: 20),
                        _HealthContent(
                          petId: petId,
                          pet: pet,
                          onShowMedicationForm: () => _showMedicationForm(petId: petId),
                          onEditMedication: (medication) => _showMedicationForm(medication: medication, petId: petId),
                          onConfirmDeleteMedication: (medicationId) => _confirmDeleteMedication(medicationId),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthContent extends StatelessWidget {
  final String petId;
  final Pet pet;
  final Function() onShowMedicationForm;
  final Function(Medication) onEditMedication;
  final Function(String) onConfirmDeleteMedication;

  const _HealthContent({
    required this.petId,
    required this.pet,
    required this.onShowMedicationForm,
    required this.onEditMedication,
    required this.onConfirmDeleteMedication,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CollarData?>(
      stream: petId.isNotEmpty ? CollarDataService.getLatestCollarDataForPet(petId) : Stream.value(null),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('CollarData stream error: ${snapshot.error}');
          return _InfoCard(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.error_outline_rounded, size: 40, color: AppColors.alertRed.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    const Text(
                      'Error loading collar data',
                      style: TextStyle(fontSize: 14, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      style: const TextStyle(fontSize: 12, color: AppColors.alertRed),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final collarData = snapshot.data;
        final hasCollarData = collarData != null;
        final hasCollarId = pet.collarId.isNotEmpty;

        // Show connect collar prompt if no collar is connected or no data
        if (!hasCollarId || !hasCollarData) {
          return _ConnectCollarPrompt(
            hasCollarId: hasCollarId,
            petName: pet.name,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Collar freshness and battery
            CollarStatusBar(reading: collarData),
            const SizedBox(height: 12),

            // What the pet is doing right now (resting, active, needs attention...)
            PetStateCard(reading: collarData, pet: pet),
            const SizedBox(height: 16),

            // Vital signs and weight
            SectionHeader(icon: Icons.monitor_heart_rounded, title: 'vital_signs'.tr()),
            Row(
              children: [
                Expanded(
                  child: _VitalCard(
                    icon: Icons.favorite_rounded,
                    label: 'heart_rate'.tr(),
                    value: collarData.heartRate?.toString() ?? '--',
                    unit: 'bpm'.tr(),
                    color: AppColors.alertRed,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _VitalCard(
                    icon: Icons.thermostat_rounded,
                    label: 'temperature'.tr(),
                    value: collarData.temperature?.toStringAsFixed(1) ?? '--',
                    unit: 'celsius'.tr(),
                    color: AppColors.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _VitalCard(
                    icon: Icons.directions_run_rounded,
                    label: 'activity'.tr(),
                    value: collarData.steps?.toString() ?? '--',
                    unit: 'steps'.tr(),
                    color: AppColors.primaryTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _VitalCard(
                    icon: Icons.monitor_weight_rounded,
                    label: 'weight'.tr(),
                    value: pet.weight.toStringAsFixed(1),
                    unit: 'kg',
                    color: const Color(0xFF6366F1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Collar off the pet: readings are room air, so no alerts or check-ins
            if (CollarWear.isOffBody(collarData) && !CollarStatusBar.isStale(collarData))
              OffBodyBanner(petName: pet.name, temperature: collarData.temperature!),

            // Health alerts section (history comes from the server's daily summaries)
            StreamBuilder<List<DailySummary>>(
              stream: DailySummaryService.streamForPet(petId, days: 7),
              builder: (context, summarySnapshot) {
                // No alerts from an old reading (collar offline) or from room air (collar off the pet)
                final offline = CollarStatusBar.isStale(collarData);
                final offBody = CollarWear.isOffBody(collarData) || offline;
                final alerts = offBody ? <HealthAlert>[] : HealthIntelligenceService.generateHealthAlerts(
                  collarData,
                  pet,
                  const [],
                  summaries: summarySnapshot.data ?? const [],
                );

                // Ask the owner for context when the latest reading spikes
                final baseline = BaselineCalibrationService.calibrateFromSummaries(
                    pet, summarySnapshot.data ?? const []);
                final spike = offBody ? null : SpikeCheck.reasonFor(collarData, pet,
                    hrBaseline: baseline.usedFallback ? null : baseline.hrBaseline);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (spike != null)
                      SpikeCheckInCard(reading: collarData, petId: petId, petName: pet.name, reason: spike),
                    SectionHeader(
                      icon: Icons.notifications_rounded,
                      title: 'health_alerts'.tr(),
                      trailing: TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AlertHistoryScreen()),
                        ),
                        icon: const Icon(Icons.history_rounded, size: 16, color: AppColors.primaryTeal),
                        label: Text('alert_history'.tr(), style: const TextStyle(color: AppColors.primaryTeal, fontSize: 13)),
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero),
                      ),
                    ),
                    if (alerts.isEmpty)
                      _NoAlertsRow(offline: offBody)
                    else
                      ...alerts.map((alert) => _HealthAlertCard(alert: alert)),
                    const SizedBox(height: 12),
                    if (!offBody)
                      WhyStatusCard(reading: collarData, pet: pet, summaries: summarySnapshot.data ?? const []),
                  ],
                );
              },
            ),

            ActivityGoalCard(pet: pet),
            HeatRiskCard(pet: pet, latitude: collarData.latitude, longitude: collarData.longitude),

            // Trends, journal, vet report and AI insights (folds away)
            if (petId.isNotEmpty)
              CollapsibleSection(
                storageKey: 'health_tools',
                icon: Icons.apps_rounded,
                title: 'health_tools'.tr(),
                child: _HealthTools(pet: pet, petId: petId),
              ),

            // Emergency mode: lost or seriously unwell pet
            if (petId.isNotEmpty)
              EmergencyCard(petId: petId, pet: pet, latestReading: collarData),
            const SizedBox(height: 16),

            // Medications section (folds away)
            CollapsibleSection(
              storageKey: 'health_medications',
              icon: Icons.medication_rounded,
              title: 'medications'.tr(),
              badge: TextButton.icon(
                onPressed: petId.isEmpty ? null : onShowMedicationForm,
                icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.primaryTeal),
                label: Text('add'.tr(), style: const TextStyle(color: AppColors.primaryTeal, fontSize: 13)),
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero),
              ),
              child: petId.isEmpty ?
              _InfoCard(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 40, color: AppColors.amber.withValues(alpha: 0.5)),
                        const SizedBox(height: 12),
                        Text(
                          'pet_id_missing'.tr(),
                          style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            :
              StreamBuilder<QuerySnapshot>(
                stream: MedicationService.getMedicationsForPetStream(petId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(color: AppColors.primaryTeal),
                      ),
                    );
                  }
                  
                  if (snapshot.hasError) {
                    return _InfoCard(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.error_outline_rounded, size: 40, color: AppColors.alertRed.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              Text(
                                'error_loading_medications'.tr(),
                                style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${snapshot.error}',
                                style: const TextStyle(fontSize: 12, color: AppColors.alertRed),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return _InfoCard(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.medication_rounded, size: 40, color: AppColors.textGrey.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              Text(
                                'no_medications'.tr(),
                                style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  
                  final medications = snapshot.data!.docs
                      .map((doc) => Medication.fromMap(doc.data() as Map<String, dynamic>, doc.id))
                      .toList();
                  
                  return Column(
                    children: medications.map((med) => _MedicationCard(
                      medication: med,
                      onEdit: () => onEditMedication(med),
                      onDelete: () => onConfirmDeleteMedication(med.id!),
                      onToggle: () => MedicationService.toggleMedicationStatus(med.id!, !med.isActive),
                    )).toList(),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HealthAlertCard extends StatelessWidget {
  final HealthAlert alert;

  const _HealthAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    Color alertColor;
    IconData alertIcon;

    switch (alert.type) {
      case HealthAlertType.highHeartRate:
        alertColor = AppColors.alertRed;
        alertIcon = Icons.favorite_rounded;
        break;
      case HealthAlertType.stressWarning:
        alertColor = Colors.orange;
        alertIcon = Icons.psychology_rounded;
        break;
      case HealthAlertType.lowActivity:
        alertColor = AppColors.amber;
        alertIcon = Icons.directions_walk_rounded;
        break;
      case HealthAlertType.highTemperature:
        alertColor = AppColors.alertRed;
        alertIcon = Icons.thermostat_rounded;
        break;
      case HealthAlertType.dehydrationRisk:
        alertColor = Colors.blue;
        alertIcon = Icons.water_drop_rounded;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alertColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: alertColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: alertColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(alertIcon, color: alertColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: alertColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  alert.recommendation,
                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Icon(Icons.watch_rounded, size: 48, color: AppColors.textGrey.withValues(alpha: 0.5)),
          const SizedBox(height: 16),
          Text(
            'no_health_data'.tr(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slateDark),
          ),
          const SizedBox(height: 8),
          Text(
            'connect_smartwatch_health_desc'.tr(),
            style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => HomeScreen.tabRequest.value = 3,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text('add_pet'.tr()),
          ),
        ],
      ),
    );
  }
}

class _VitalCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;

  const _VitalCard({required this.icon, required this.label, required this.value, required this.unit, required this.color});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $value $unit',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: value,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.slateDark)),
                      TextSpan(
                          text: ' $unit',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textGrey)),
                    ])),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoAlertsRow extends StatelessWidget {
  final bool offline;
  const _NoAlertsRow({this.offline = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Icon(offline ? Icons.notifications_paused_rounded : Icons.check_circle_rounded,
              color: offline ? AppColors.textGrey : AppColors.primaryTeal, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text((offline ? 'no_alerts_offline' : 'no_alerts_now').tr(),
                style: const TextStyle(fontSize: 13, color: AppColors.slateDark)),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final Widget child;
  const _InfoCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }
}

class _MedicationCard extends StatelessWidget {
  final Medication medication;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;

  const _MedicationCard({
    required this.medication,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final active = medication.isActive;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: active ? AppColors.lightTeal : AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.medication_rounded, color: active ? AppColors.primaryTeal : AppColors.textGrey, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medication.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: active ? AppColors.slateDark : AppColors.textGrey,
                  ),
                ),
                const SizedBox(height: 2),
                Text('${medication.dosage} · ${medication.frequency}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(medication.reminderTimes.isEmpty || !active ? Icons.alarm_off_rounded : Icons.alarm_rounded,
                      size: 14, color: active ? AppColors.primaryTeal : AppColors.textGrey),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      medication.reminderTimes.isEmpty
                          ? 'reminder_none_short'.tr()
                          : !active
                              ? 'reminder_paused'.tr()
                              : ([...medication.reminderTimes]..sort()).map(Medication.formatTime).join(' · '),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active ? AppColors.darkTeal : AppColors.textGrey),
                    ),
                  ),
                ]),
                if (medication.notes != null && medication.notes!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(medication.notes!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
                ],
              ],
            ),
          ),
          Switch(
            value: active,
            onChanged: (_) => onToggle(),
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.primaryTeal,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.textGrey, size: 20),
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit',
                child: Row(children: [
                  const Icon(Icons.edit_rounded, size: 18, color: AppColors.slateDark),
                  const SizedBox(width: 10),
                  Text('edit'.tr()),
                ]),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(children: [
                  const Icon(Icons.delete_rounded, size: 18, color: AppColors.alertRed),
                  const SizedBox(width: 10),
                  Text('delete'.tr(), style: const TextStyle(color: AppColors.alertRed)),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MedicationFormSheet extends StatefulWidget {
  final Medication? existingMedication;
  final String petId;
  final Future<void> Function(Medication) onSave;

  const _MedicationFormSheet({
    this.existingMedication,
    required this.petId,
    required this.onSave,
  });

  @override
  State<_MedicationFormSheet> createState() => _MedicationFormSheetState();
}

class _MedicationFormSheetState extends State<_MedicationFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _dosageCtrl;
  late TextEditingController _frequencyCtrl;
  late TextEditingController _notesCtrl;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = false;
  bool _submitted = false;
  List<int> _times = [];
  bool _weekly = false;

  final _frequencies = [for (final k in Medication.frequencyKeys) k.tr()];

  // Picking a frequency suggests reminder times, unless the owner already changed them.
  void _onFrequency(String? value) {
    final oldIndex = _frequencies.indexOf(_frequencyCtrl.text);
    final newIndex = value == null ? -1 : _frequencies.indexOf(value);
    final oldDefaults = oldIndex < 0 ? <int>[] : Medication.defaultTimesFor(Medication.frequencyKeys[oldIndex]);
    final untouched = _times.isEmpty || listEquals(_times, oldDefaults);
    setState(() {
      _frequencyCtrl.text = value ?? '';
      if (newIndex >= 0) {
        final key = Medication.frequencyKeys[newIndex];
        _weekly = key == 'weekly';
        if (untouched) _times = Medication.defaultTimesFor(key);
      }
    });
  }

  Future<void> _pickTime({int? index}) async {
    final current = index == null ? 8 * 60 : _times[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'reminder_pick_time'.tr(),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() {
      final list = [..._times];
      if (index == null) {
        list.add(minutes);
      } else {
        list[index] = minutes;
      }
      _times = list.toSet().toList()..sort();
    });
  }

  @override
  void initState() {
    super.initState();
    final m = widget.existingMedication;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _dosageCtrl = TextEditingController(text: m?.dosage ?? '');
    _frequencyCtrl = TextEditingController(text: m?.frequency ?? '');
    _notesCtrl = TextEditingController(text: m?.notes ?? '');
    _startDate = m?.startDate;
    _endDate = m?.endDate;
    _times = [...?m?.reminderTimes]..sort();
    _weekly = m?.weekly ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _frequencyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  // Saves the medication form to Firebase.
  bool get _endBeforeStart =>
      _startDate != null && _endDate != null && _endDate!.isBefore(_startDate!);

  Future<void> _save() async {
    setState(() => _submitted = true);
    final formOk = _formKey.currentState!.validate();
    if (!formOk || _startDate == null || _endBeforeStart) return;
    setState(() => _isLoading = true);
    
    final medication = Medication(
      id: widget.existingMedication?.id,
      petId: widget.petId,
      name: _nameCtrl.text.trim(),
      dosage: _dosageCtrl.text.trim(),
      frequency: _frequencyCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      startDate: _startDate ?? DateTime.now(),
      endDate: _endDate,
      reminderTimes: _times,
      isActive: widget.existingMedication?.isActive ?? true,
      weekly: _weekly,
    );
    
    try {
      final outcome = await saveWithTimeout(widget.onSave(medication));
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      if (outcome == SaveOutcome.savedOffline) {
        messenger.showSnackBar(SnackBar(content: Text('saved_offline'.tr())));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${'error_saving_medication'.tr()}: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingMedication != null;
    return Container(
      padding: EdgeInsets.only(
        top: 24, left: 24, right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isEdit ? 'edit_medication'.tr() : 'add_medication'.tr(),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.slateDark),
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'medication_name'.tr(),
                  hintText: 'medication_name_hint'.tr(),
                  prefixIcon: const Icon(Icons.medication_rounded, color: AppColors.textGrey),
                ),
                maxLength: 50,
                validator: (v) => Validators.text(v, min: 2, max: 50),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _dosageCtrl,
                decoration: InputDecoration(
                  labelText: 'dosage'.tr(),
                  hintText: 'dosage_hint'.tr(),
                  prefixIcon: const Icon(Icons.science_rounded, color: AppColors.textGrey),
                ),
                maxLength: 40,
                validator: (v) => Validators.text(v, min: 1, max: 40),
              ),
              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                initialValue: _frequencyCtrl.text.isEmpty ? null : _frequencyCtrl.text,
                decoration: InputDecoration(
                  labelText: 'frequency'.tr(),
                  prefixIcon: const Icon(Icons.schedule_rounded, color: AppColors.textGrey),
                ),
                items: _frequencies.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                onChanged: _onFrequency,
                validator: (v) => v == null || v.isEmpty ? 'v_required'.tr() : null,
              ),
              const SizedBox(height: 14),

              // Reminder times
              Row(children: [
                const Icon(Icons.alarm_rounded, color: AppColors.textGrey, size: 20),
                const SizedBox(width: 8),
                Text('reminder_times'.tr(),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
              ]),
              const SizedBox(height: 4),
              Text(
                _times.isEmpty
                    ? 'reminder_times_none'.tr()
                    : (_weekly ? 'reminder_times_hint_weekly'.tr() : 'reminder_times_hint'.tr()),
                style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < _times.length; i++)
                    InputChip(
                      avatar: const Icon(Icons.alarm_rounded, size: 18, color: AppColors.primaryTeal),
                      label: Text(Medication.formatTime(_times[i]),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      tooltip: 'reminder_change_time'.tr(),
                      onPressed: () => _pickTime(index: i),
                      deleteButtonTooltipMessage: 'reminder_remove_time'.tr(),
                      onDeleted: () => setState(() => _times = [..._times]..removeAt(i)),
                    ),
                  if (_times.length < 6)
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 18, color: AppColors.darkTeal),
                      label: Text('reminder_add_time'.tr()),
                      onPressed: () => _pickTime(),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              InkWell(
                onTap: () => _selectStartDate(context),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'start_date'.tr(),
                    prefixIcon: const Icon(Icons.calendar_today_rounded, color: AppColors.textGrey),
                    errorText: _submitted && _startDate == null ? 'v_start_date_required'.tr() : null,
                  ),
                  child: Text(
                    _startDate != null ? '${_startDate!.year}-${_startDate!.month.toString().padLeft(2, '0')}-${_startDate!.day.toString().padLeft(2, '0')}' : 'select_start_date'.tr(),
                    style: TextStyle(color: _startDate != null ? AppColors.slateDark : AppColors.textGrey),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              InkWell(
                onTap: () => _selectEndDate(context),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'end_date_optional'.tr(),
                    prefixIcon: const Icon(Icons.event_rounded, color: AppColors.textGrey),
                    errorText: _endBeforeStart ? 'v_end_before_start'.tr() : null,
                  ),
                  child: Text(
                    _endDate != null ? '${_endDate!.year}-${_endDate!.month.toString().padLeft(2, '0')}-${_endDate!.day.toString().padLeft(2, '0')}' : 'no_end_date'.tr(),
                    style: TextStyle(color: _endDate != null ? AppColors.slateDark : AppColors.textGrey),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _notesCtrl,
                decoration: InputDecoration(
                  labelText: 'notes_optional'.tr(),
                  hintText: 'notes_hint'.tr(),
                  prefixIcon: const Icon(Icons.note_rounded, color: AppColors.textGrey),
                ),
                maxLines: 2,
                maxLength: 200,
                validator: (v) => Validators.text(v, max: 200, optional: true),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: _isLoading ? null : _save,
                child: _isLoading
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : Text(isEdit ? 'save_changes'.tr() : 'add_medication'.tr()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Opens a date picker for the medication start date.
  Future<void> _selectStartDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _startDate = picked);
    }
  }

  // Opens a date picker for the optional medication end date.
  Future<void> _selectEndDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: _startDate ?? DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _endDate = picked);
    }
  }
}

class _ConnectCollarPrompt extends StatelessWidget {
  final bool hasCollarId;
  final String petName;

  const _ConnectCollarPrompt({
    required this.hasCollarId,
    required this.petName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryTeal, AppColors.darkTeal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTeal.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bluetooth_rounded, size: 48, color: Colors.white),
          ),
          const SizedBox(height: 20),
          Text(
            hasCollarId ? 'waiting_for_collar_data'.tr() : 'connect_collar_title'.tr(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            hasCollarId
                ? 'waiting_for_collar_data_desc'.tr(namedArgs: {'petName': petName})
                : 'connect_collar_health_desc'.tr(namedArgs: {'petName': petName}),
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.9),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CollarConnectionScreen()));
              },
              icon: const Icon(Icons.bluetooth_rounded, size: 18),
              label: Text(hasCollarId ? 'reconnect_collar'.tr() : 'connect_collar'.tr()),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryTeal,
                minimumSize: const Size(double.infinity, 45),
              ),
            ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_rounded, size: 20, color: Colors.white.withValues(alpha: 0.9)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'collar_data_note'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthTools extends StatefulWidget {
  final Pet pet;
  final String petId;

  const _HealthTools({required this.pet, required this.petId});

  @override
  State<_HealthTools> createState() => _HealthToolsState();
}

class _HealthToolsState extends State<_HealthTools> {

  void _open(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  // Opens a preview of the report; share and print are on that screen
  Future<void> _share() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VetReportPreviewScreen(pet: widget.pet)));
  }


  @override
  Widget build(BuildContext context) {
    return ShortcutList(items: [
      ShortcutItem(
        icon: Icons.show_chart_rounded,
        label: 'view_health_trends'.tr(),
        subtitle: 'tool_trends_sub'.tr(),
        color: ShortcutColors.teal,
        onTap: () => _open(HealthTrendsScreen(petId: widget.petId)),
      ),
      ShortcutItem(
        icon: Icons.menu_book_rounded,
        label: 'health_journal'.tr(),
        subtitle: 'tool_journal_sub'.tr(),
        color: ShortcutColors.amber,
        onTap: () => _open(HealthJournalScreen(petId: widget.petId, petName: widget.pet.name)),
      ),
      ShortcutItem(
        icon: Icons.picture_as_pdf_rounded,
        label: 'vet_report'.tr(),
        subtitle: 'tool_report_sub'.tr(),
        color: ShortcutColors.rose,
        onTap: _share,
      ),
      ShortcutItem(
        icon: Icons.auto_awesome_rounded,
        label: 'view_ai_insights'.tr(),
        subtitle: 'tool_ai_sub'.tr(),
        color: ShortcutColors.indigo,
        onTap: () => _open(AIInsightsScreen(petId: widget.petId)),
      ),
    ]);
  }
}
