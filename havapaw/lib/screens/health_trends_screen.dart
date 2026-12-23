// Health trends: recent readings, and daily averages for 7 or 30 days
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../models/activity_goal.dart';
import '../models/collar_data.dart';
import '../models/collar_wear.dart';
import '../models/daily_summary.dart';
import '../models/pet.dart';
import '../services/baseline_calibration_service.dart';
import '../services/collar_data_service.dart';
import '../services/daily_summary_service.dart';
import '../services/health_intelligence_service.dart';
import '../services/pet_service.dart';
import '../theme/app_theme.dart';
import '../widgets/trend_chart.dart';

// Time range to show
enum TrendRange { recent, week, month }

// Health trends page
class HealthTrendsScreen extends StatefulWidget {
  final String petId;

  const HealthTrendsScreen({super.key, required this.petId});

  @override
  State<HealthTrendsScreen> createState() => _HealthTrendsScreenState();
}

// Shows the chosen time range
class _HealthTrendsScreenState extends State<HealthTrendsScreen> {
  TrendRange _range = TrendRange.recent;
  Pet? _pet;

  @override
  void initState() {
    super.initState();
    PetService.getPetById(widget.petId).then((p) {
      if (mounted) setState(() => _pet = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('health_trends'.tr()),
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.slateDark),
      ),
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<TrendRange>(
                segments: [
                  ButtonSegment(value: TrendRange.recent, label: Text('trends_range_recent'.tr())),
                  ButtonSegment(value: TrendRange.week, label: Text('trends_range_week'.tr())),
                  ButtonSegment(value: TrendRange.month, label: Text('trends_range_month'.tr())),
                ],
                selected: {_range},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _range = s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.primaryTeal,
                  selectedForegroundColor: Colors.white,
                ),
              ),
            ),
          ),
          Expanded(
            child: _range == TrendRange.recent
                ? _RecentTrends(petId: widget.petId, pet: _pet)
                : _DailyTrends(petId: widget.petId, pet: _pet, days: _range == TrendRange.week ? 7 : 30),
          ),
        ],
      ),
    );
  }
}

// Last 2 hours

// Readings from the last 2 hours
class _RecentTrends extends StatelessWidget {
  final String petId;
  final Pet? pet;

  const _RecentTrends({required this.petId, required this.pet});

  static const window = Duration(hours: 2);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CollarData>>(
      stream: CollarDataService.getCollarDataForPet(petId, limit: 300),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryTeal));
        }
        if (snapshot.hasError)
          return _Message(icon: Icons.error_outline_rounded, text: '${'error_loading_data'.tr()}\n(${snapshot.error})');

        final end = DateTime.now();
        final start = end.subtract(window);
        final readings = (snapshot.data ?? const <CollarData>[]).where((r) => r.timestamp.isAfter(start)).toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        final worn = readings.where((r) => !CollarWear.isOffBody(r)).toList();
        final hidden = readings.length - worn.length;

        if (readings.isEmpty) {
          return _Message(icon: Icons.sensors_off_rounded, text: 'trends_no_recent'.tr());
        }

        final hrLimit = pet == null ? null : HealthIntelligenceService.getIndividualizedHeartRateThreshold(pet!);
        final tempLimit = pet == null ? null : HealthIntelligenceService.getIndividualizedTemperatureThreshold(pet!);
        final name = pet?.name ?? '';

        final origin = DateTime(start.year, start.month, start.day);
        double minutes(DateTime t) => t.difference(origin).inSeconds / 60.0;
        final axis = TrendAxis.time(origin, minutes(start), minutes(end));
        List<TrendPoint> points(num? Function(CollarData r) value, List<CollarData> from) => [
          for (final r in from)
            if (value(r) != null) TrendPoint(minutes(r.timestamp.toLocal()), value(r)!.toDouble(), r.timestamp),
        ];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text('trends_recent_hint'.tr(), style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
            if (hidden > 0) ...[
              const SizedBox(height: 4),
              Text(
                'trends_offbody_hidden'.tr(namedArgs: {'count': '$hidden'}),
                style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
              ),
            ],
            const SizedBox(height: 12),
            TrendChartCard(
              series: TrendSeries(
                title: 'heart_rate_trend'.tr(),
                icon: Icons.favorite_rounded,
                color: AppColors.alertRed,
                unit: 'bpm',
                points: points((r) => r.heartRate, worn),
                lines: [
                  if (hrLimit != null)
                    TrendRefLine(hrLimit, 'trends_limit'.tr(namedArgs: {'pet': name}), AppColors.alertRed),
                ],
                axis: axis,
              ),
            ),
            TrendChartCard(
              series: TrendSeries(
                title: 'temperature_trend'.tr(),
                subtitle: 'trends_skin_temp_note'.tr(),
                icon: Icons.thermostat_rounded,
                color: AppColors.amber,
                unit: '°C',
                decimals: 1,
                points: points((r) => r.temperature, worn),
                lines: [
                  if (tempLimit != null)
                    TrendRefLine(tempLimit, 'trends_limit'.tr(namedArgs: {'pet': name}), AppColors.alertRed),
                ],
                axis: axis,
              ),
            ),
            TrendChartCard(
              series: TrendSeries(
                title: 'activity_trend'.tr(),
                subtitle: 'trends_steps_note'.tr(),
                icon: Icons.directions_run_rounded,
                color: AppColors.primaryTeal,
                unit: 'trends_steps_unit'.tr(),
                points: points((r) => r.steps, readings),
                lines: const [],
                axis: axis,
                minYZero: true,
              ),
            ),
          ],
        );
      },
    );
  }
}

// Last 7 or 30 days

// One value per day
class _DailyTrends extends StatelessWidget {
  final String petId;
  final Pet? pet;
  final int days;

  const _DailyTrends({required this.petId, required this.pet, required this.days});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DailySummary>>(
      stream: DailySummaryService.streamForPet(petId, days: 60),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryTeal));
        }
        if (snapshot.hasError)
          return _Message(icon: Icons.error_outline_rounded, text: '${'error_loading_data'.tr()}\n(${snapshot.error})');

        final today = DateTime.now();
        final first = DateTime(today.year, today.month, today.day).subtract(Duration(days: days - 1));
        final all = snapshot.data ?? const <DailySummary>[];
        final inRange = all.where((s) {
          final d = DateTime.tryParse(s.date);
          return d != null && !d.isBefore(first);
        }).toList();

        if (inRange.isEmpty) return _Message(icon: Icons.calendar_month_rounded, text: 'trends_no_daily'.tr());

        double x(DailySummary s) => DateTime.parse(s.date).difference(first).inDays.toDouble();
        final name = pet?.name ?? '';
        final baseline = pet == null ? null : BaselineCalibrationService.calibrateFromSummaries(pet!, all);
        final goal = pet == null ? null : ActivityGoal.goalMinutes(pet!);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(
              'trends_daily_hint'.tr(namedArgs: {'days': '$days'}),
              style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
            ),
            const SizedBox(height: 12),
            TrendChartCard(
              series: TrendSeries(
                title: 'trends_resting_hr'.tr(),
                subtitle: 'trends_resting_hr_note'.tr(),
                icon: Icons.favorite_rounded,
                color: AppColors.alertRed,
                unit: 'bpm',
                points: [
                  for (final s in inRange)
                    if (s.restingHeartRate != null) TrendPoint(x(s), s.restingHeartRate!, DateTime.parse(s.date)),
                ],
                lines: [
                  if (baseline != null && !baseline.usedFallback)
                    TrendRefLine(
                      baseline.hrBaseline,
                      'trends_baseline'.tr(namedArgs: {'pet': name}),
                      AppColors.primaryTeal,
                    ),
                ],
                axis: TrendAxis.days(first, days),
              ),
            ),
            TrendChartCard(
              series: TrendSeries(
                title: 'trends_active_minutes'.tr(),
                subtitle: 'trends_active_minutes_note'.tr(),
                icon: Icons.directions_run_rounded,
                color: AppColors.primaryTeal,
                unit: 'min',
                bars: true,
                minYZero: true,
                points: [for (final s in inRange) TrendPoint(x(s), s.activeMinutes.toDouble(), DateTime.parse(s.date))],
                lines: [
                  if (goal != null)
                    TrendRefLine(goal.toDouble(), 'trends_goal'.tr(namedArgs: {'min': '$goal'}), AppColors.darkTeal),
                ],
                axis: TrendAxis.days(first, days),
              ),
            ),
            _Message(icon: Icons.info_outline_rounded, text: 'trends_temp_daily_note'.tr(), compact: true),
          ],
        );
      },
    );
  }
}

// Short message with an icon
class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool compact;

  const _Message({required this.icon, required this.text, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.textGrey, size: compact ? 18 : 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.textGrey, height: 1.4)),
        ),
      ],
    );
    if (compact) return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: body);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: body,
      ),
    );
  }
}
