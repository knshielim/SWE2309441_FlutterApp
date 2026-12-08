// Health trends: recent readings over time, and daily averages over 7 or 30 days
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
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

enum TrendRange { recent, week, month }

class HealthTrendsScreen extends StatefulWidget {
  final String petId;

  const HealthTrendsScreen({super.key, required this.petId});

  @override
  State<HealthTrendsScreen> createState() => _HealthTrendsScreenState();
}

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

// ---------------- Last 2 hours: every reading ----------------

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
        if (snapshot.hasError) return _Message(icon: Icons.error_outline_rounded, text: '${'error_loading_data'.tr()}\n(${snapshot.error})');

        final end = DateTime.now();
        final start = end.subtract(window);
        final readings = (snapshot.data ?? const <CollarData>[])
            .where((r) => r.timestamp.isAfter(start))
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        final worn = readings.where((r) => !CollarWear.isOffBody(r)).toList();
        final hidden = readings.length - worn.length;

        if (readings.isEmpty) {
          return _Message(icon: Icons.sensors_off_rounded, text: 'trends_no_recent'.tr());
        }

        final hrLimit = pet == null ? null : HealthIntelligenceService.getIndividualizedHeartRateThreshold(pet!);
        final tempLimit = pet == null ? null : HealthIntelligenceService.getIndividualizedTemperatureThreshold(pet!);
        final name = pet?.name ?? '';

        List<_Point> points(num? Function(CollarData r) value, List<CollarData> from) => [
              for (final r in from)
                if (value(r) != null) _Point(r.timestamp.difference(start).inSeconds / 60.0, value(r)!.toDouble(), r.timestamp),
            ];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text('trends_recent_hint'.tr(), style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
            if (hidden > 0) ...[
              const SizedBox(height: 4),
              Text('trends_offbody_hidden'.tr(namedArgs: {'count': '$hidden'}),
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
            ],
            const SizedBox(height: 12),
            _ChartCard(
              title: 'heart_rate_trend'.tr(),
              icon: Icons.favorite_rounded,
              color: AppColors.alertRed,
              unit: 'bpm',
              points: points((r) => r.heartRate, worn),
              lines: [
                if (hrLimit != null) _RefLine(hrLimit, 'trends_limit'.tr(namedArgs: {'pet': name}), AppColors.alertRed),
              ],
              timeAxis: _TimeAxis(start, window),
            ),
            _ChartCard(
              title: 'temperature_trend'.tr(),
              subtitle: 'trends_skin_temp_note'.tr(),
              icon: Icons.thermostat_rounded,
              color: AppColors.amber,
              unit: '°C',
              decimals: 1,
              points: points((r) => r.temperature, worn),
              lines: [
                if (tempLimit != null) _RefLine(tempLimit, 'trends_limit'.tr(namedArgs: {'pet': name}), AppColors.alertRed),
              ],
              timeAxis: _TimeAxis(start, window),
            ),
            _ChartCard(
              title: 'activity_trend'.tr(),
              subtitle: 'trends_steps_note'.tr(),
              icon: Icons.directions_run_rounded,
              color: AppColors.primaryTeal,
              unit: 'trends_steps_unit'.tr(),
              points: points((r) => r.steps, readings),
              lines: const [],
              timeAxis: _TimeAxis(start, window),
              minYZero: true,
            ),
          ],
        );
      },
    );
  }
}

// ---------------- 7 / 30 days: one value per day ----------------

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
        if (snapshot.hasError) return _Message(icon: Icons.error_outline_rounded, text: '${'error_loading_data'.tr()}\n(${snapshot.error})');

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
            Text('trends_daily_hint'.tr(namedArgs: {'days': '$days'}),
                style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
            const SizedBox(height: 12),
            _ChartCard(
              title: 'trends_resting_hr'.tr(),
              subtitle: 'trends_resting_hr_note'.tr(),
              icon: Icons.favorite_rounded,
              color: AppColors.alertRed,
              unit: 'bpm',
              points: [
                for (final s in inRange)
                  if (s.restingHeartRate != null) _Point(x(s), s.restingHeartRate!, DateTime.parse(s.date)),
              ],
              lines: [
                if (baseline != null && !baseline.usedFallback)
                  _RefLine(baseline.hrBaseline, 'trends_baseline'.tr(namedArgs: {'pet': name}), AppColors.primaryTeal),
              ],
              dayAxis: _DayAxis(first, days),
            ),
            _ChartCard(
              title: 'trends_active_minutes'.tr(),
              subtitle: 'trends_active_minutes_note'.tr(),
              icon: Icons.directions_run_rounded,
              color: AppColors.primaryTeal,
              unit: 'min',
              bars: true,
              minYZero: true,
              points: [for (final s in inRange) _Point(x(s), s.activeMinutes.toDouble(), DateTime.parse(s.date))],
              lines: [
                if (goal != null) _RefLine(goal.toDouble(), 'trends_goal'.tr(namedArgs: {'min': '$goal'}), AppColors.darkTeal),
              ],
              dayAxis: _DayAxis(first, days),
            ),
            _Message(icon: Icons.info_outline_rounded, text: 'trends_temp_daily_note'.tr(), compact: true),
          ],
        );
      },
    );
  }
}

// ---------------- Shared chart card ----------------

class _Point {
  final double x;
  final double y;
  final DateTime time;

  _Point(this.x, this.y, this.time);
}

class _RefLine {
  final double y;
  final String label;
  final Color color;

  _RefLine(this.y, this.label, this.color);
}

class _TimeAxis {
  final DateTime start;
  final Duration window;

  _TimeAxis(this.start, this.window);
}

class _DayAxis {
  final DateTime first;
  final int days;

  _DayAxis(this.first, this.days);
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final String unit;
  final int decimals;
  final List<_Point> points;
  final List<_RefLine> lines;
  final _TimeAxis? timeAxis;
  final _DayAxis? dayAxis;
  final bool bars;
  final bool minYZero;

  const _ChartCard({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.unit,
    this.decimals = 0,
    required this.points,
    required this.lines,
    this.timeAxis,
    this.dayAxis,
    this.bars = false,
    this.minYZero = false,
  });

  String _fmt(double v) => v.toStringAsFixed(decimals);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
              ),
              if (points.isNotEmpty)
                Text('${_fmt(points.last.y)} $unit',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
          ],
          const SizedBox(height: 10),
          if (points.isEmpty)
            SizedBox(
              height: 80,
              child: Center(
                child: Text('trends_no_values'.tr(), style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
              ),
            )
          else ...[
            _StatsRow(points: points, unit: unit, fmt: _fmt, color: color),
            const SizedBox(height: 12),
            SizedBox(height: 200, child: bars ? _bar() : _line()),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                children: [
                  for (final l in lines)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 16, height: 2, color: l.color),
                      const SizedBox(width: 4),
                      Text('${l.label}: ${_fmt(l.y)} $unit',
                          style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
                    ]),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  (double, double) _yRange() {
    final values = [...points.map((p) => p.y), ...lines.map((l) => l.y)];
    var lo = values.reduce(min);
    var hi = values.reduce(max);
    final pad = max((hi - lo) * 0.15, decimals > 0 ? 0.5 : 5.0);
    lo = minYZero ? 0 : (lo - pad);
    hi = hi + pad;
    if (lo < 0) lo = 0;
    return (lo, hi);
  }

  double _xMax() => timeAxis != null ? timeAxis!.window.inMinutes.toDouble() : (dayAxis!.days - 1).toDouble();

  String _xLabel(double x) {
    if (timeAxis != null) {
      return DateFormat.Hm().format(timeAxis!.start.add(Duration(minutes: x.round())));
    }
    return DateFormat('d/M').format(dayAxis!.first.add(Duration(days: x.round())));
  }

  double _xInterval() {
    if (timeAxis != null) return 30;
    return dayAxis!.days <= 7 ? 1 : 5;
  }

  String _tooltipTime(DateTime t) =>
      timeAxis != null ? DateFormat.Hm().format(t.toLocal()) : DateFormat('EEE d MMM').format(t);

  FlTitlesData _titles(double yInterval) => FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          axisNameSize: 18,
          axisNameWidget: Text(unit, style: const TextStyle(fontSize: 10.5, color: AppColors.textGrey)),
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            interval: yInterval,
            getTitlesWidget: (v, meta) => Text(_fmt(v), style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
          ),
        ),
        bottomTitles: AxisTitles(
          axisNameSize: 18,
          axisNameWidget: Text(timeAxis != null ? 'trends_time'.tr() : 'trends_date'.tr(),
              style: const TextStyle(fontSize: 10.5, color: AppColors.textGrey)),
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: _xInterval(),
            getTitlesWidget: (v, meta) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_xLabel(v), style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            ),
          ),
        ),
      );

  ExtraLinesData _extraLines() => ExtraLinesData(horizontalLines: [
        for (final l in lines) HorizontalLine(y: l.y, color: l.color, strokeWidth: 1.5, dashArray: [6, 4]),
      ]);

  double _yInterval(double lo, double hi) {
    final span = hi - lo;
    if (span <= 0) return 1;
    final raw = span / 4;
    final mag = pow(10, (log(raw) / ln10).floor()).toDouble();
    final step = [1, 2, 5, 10].map((m) => m * mag).firstWhere((s) => s >= raw, orElse: () => 10 * mag);
    return step;
  }

  Widget _line() {
    final (lo, hi) = _yRange();
    return LineChart(LineChartData(
      minX: 0,
      maxX: _xMax(),
      minY: lo,
      maxY: hi,
      clipData: const FlClipData.all(),
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: _yInterval(lo, hi),
        getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.divider, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: _titles(_yInterval(lo, hi)),
      extraLinesData: _extraLines(),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          tooltipBgColor: AppColors.slateDark,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (spots) => spots.map((s) {
            final p = points[s.spotIndex];
            return LineTooltipItem('${_tooltipTime(p.time)}\n${_fmt(p.y)} $unit',
                const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600));
          }).toList(),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [for (final p in points) FlSpot(p.x, p.y)],
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2.5,
          dotData: FlDotData(show: points.length <= 40),
          belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.08)),
        ),
      ],
    ));
  }

  Widget _bar() {
    final (lo, hi) = _yRange();
    final width = dayAxis != null && dayAxis!.days > 7 ? 6.0 : 16.0;
    return BarChart(BarChartData(
      minY: lo,
      maxY: hi,
      alignment: BarChartAlignment.spaceBetween,
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: _yInterval(lo, hi),
        getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.divider, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: _titles(_yInterval(lo, hi)),
      extraLinesData: _extraLines(),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          tooltipBgColor: AppColors.slateDark,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItem: (group, gi, rod, ri) {
            final day = dayAxis!.first.add(Duration(days: group.x));
            return BarTooltipItem('${_tooltipTime(day)}\n${_fmt(rod.toY)} $unit',
                const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600));
          },
        ),
      ),
      barGroups: [
        for (var d = 0; d < dayAxis!.days; d++)
          BarChartGroupData(x: d, barRods: [
            BarChartRodData(
              toY: points.where((p) => p.x.round() == d).fold(0.0, (a, p) => a + p.y),
              color: color,
              width: width,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ]),
      ],
    ));
  }
}

class _StatsRow extends StatelessWidget {
  final List<_Point> points;
  final String unit;
  final String Function(double) fmt;
  final Color color;

  const _StatsRow({required this.points, required this.unit, required this.fmt, required this.color});

  @override
  Widget build(BuildContext context) {
    final ys = points.map((p) => p.y).toList();
    final avg = ys.reduce((a, b) => a + b) / ys.length;
    Widget stat(String label, double v) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
              Text(fmt(v), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
            ],
          ),
        );
    return Row(children: [
      stat('trends_average'.tr(), avg),
      stat('trends_min'.tr(), ys.reduce(min)),
      stat('trends_max'.tr(), ys.reduce(max)),
    ]);
  }
}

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
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.textGrey, height: 1.4))),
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
