// Trend charts: busy data is averaged, and every chart can open full screen to zoom
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../screens/trend_detail_screen.dart';
import '../theme/app_theme.dart';

// One point on a chart (an average when it covers several readings)
class TrendPoint {
  final double x;
  final double y;
  final DateTime time;
  final DateTime? end;
  final int count;

  const TrendPoint(this.x, this.y, this.time, {this.end, this.count = 1});
}

// Dashed line, e.g. the pet's limit
class TrendRefLine {
  final double y;
  final String label;
  final Color color;

  const TrendRefLine(this.y, this.label, this.color);
}

// What the bottom axis means: minutes or days
class TrendAxis {
  final DateTime origin;
  final bool daily;
  final double minX;
  final double maxX;

  const TrendAxis.time(this.origin, this.minX, this.maxX) : daily = false;

  TrendAxis.days(this.origin, int days) : daily = true, minX = 0, maxX = (days - 1).toDouble();

  // Smallest zoom: 5 minutes or 2 days
  double get minSpan => daily ? 2 : 5;

  // Time at a point
  DateTime at(double x) =>
      daily ? origin.add(Duration(days: x.round())) : origin.add(Duration(seconds: (x * 60).round()));

  // Short label
  String label(double x) => daily ? DateFormat('d/M').format(at(x)) : DateFormat.Hm().format(at(x));

  // Long label
  String longLabel(double x) => daily ? DateFormat('EEE d MMM').format(at(x)) : DateFormat.Hm().format(at(x));

  // Space between labels so only a few show
  static double labelInterval(double span, {required bool daily}) {
    final steps = daily ? const [1, 2, 5, 7, 10, 14] : const [1, 2, 5, 10, 15, 30, 60, 120, 240];
    final most = daily ? 7 : 5;
    for (final s in steps) {
      if (span / s <= most) return s.toDouble();
    }
    return steps.last.toDouble();
  }
}

// Chart maths
class TrendMath {
  TrendMath._();

  // How much to group points so at most 40 show
  static double? bucketFor(List<TrendPoint> raw, double span, {int maxPoints = 40}) {
    if (raw.length <= maxPoints) return null;
    for (final b in const [1, 2, 5, 10, 15, 30, 60]) {
      if (span / b <= maxPoints) return b.toDouble();
    }
    return 60;
  }

  // Average points in the same time block
  static List<TrendPoint> average(List<TrendPoint> raw, double bucket) {
    final out = <TrendPoint>[];
    var i = 0;
    while (i < raw.length) {
      final key = (raw[i].x / bucket).floor();
      final group = <TrendPoint>[];
      while (i < raw.length && (raw[i].x / bucket).floor() == key) {
        group.add(raw[i]);
        i++;
      }
      double mean(double Function(TrendPoint p) f) => group.map(f).reduce((a, b) => a + b) / group.length;
      out.add(
        TrendPoint(
          mean((p) => p.x),
          mean((p) => p.y),
          group.first.time,
          end: group.last.end ?? group.last.time,
          count: group.fold(0, (n, p) => n + p.count),
        ),
      );
    }
    return out;
  }

  // Points on screen plus one each side
  static List<TrendPoint> visible(List<TrendPoint> points, double minX, double maxX) {
    final first = points.lastIndexWhere((p) => p.x < minX);
    final last = points.indexWhere((p) => p.x > maxX);
    final from = first < 0 ? 0 : first;
    final to = last < 0 ? points.length : last + 1;
    return from >= to ? const [] : points.sublist(from, to);
  }
}

// The chart
class TrendChart extends StatelessWidget {
  final List<TrendPoint> points;
  final List<TrendRefLine> lines;
  final TrendAxis axis;
  final double minX;
  final double maxX;
  final Color color;
  final String unit;
  final int decimals;
  final bool bars;
  final bool minYZero;

  const TrendChart({
    super.key,
    required this.points,
    required this.lines,
    required this.axis,
    required this.minX,
    required this.maxX,
    required this.color,
    required this.unit,
    this.decimals = 0,
    this.bars = false,
    this.minYZero = false,
  });

  // Show a value
  String _fmt(double v) => v.toStringAsFixed(decimals);

  // Points on screen
  List<TrendPoint> get _inView => points.where((p) => p.x >= minX && p.x <= maxX).toList();

  (double, double) _yRange() {
    final shown = _inView.isEmpty ? points : _inView;
    final values = [...shown.map((p) => p.y), ...lines.map((l) => l.y)];
    if (values.isEmpty) return (0, 1);
    var lo = values.reduce(min);
    var hi = values.reduce(max);
    final pad = max((hi - lo) * 0.15, decimals > 0 ? 0.5 : 5.0);
    lo = minYZero ? 0 : (lo - pad);
    hi = hi + pad;
    if (lo < 0) lo = 0;
    return (lo, hi);
  }

  // Space between side labels
  static double _yInterval(double lo, double hi) {
    final span = hi - lo;
    if (span <= 0) return 1;
    final raw = span / 4;
    final mag = pow(10, (log(raw) / ln10).floor()).toDouble();
    return [1, 2, 5, 10].map((m) => m * mag).firstWhere((s) => s >= raw, orElse: () => 10 * mag);
  }

  // Text when a point is tapped
  String _tooltip(TrendPoint p) {
    final value = '${_fmt(p.y)} $unit';
    if (axis.daily) return '${DateFormat('EEE d MMM').format(p.time)}\n$value';
    final from = DateFormat.Hm().format(p.time.toLocal());
    if (p.count <= 1 || p.end == null) return '$from\n$value';
    final to = DateFormat.Hm().format(p.end!.toLocal());
    return '$from – $to\n$value\n${'trends_avg_of'.tr(namedArgs: {'count': '${p.count}'})}';
  }

  // Skip labels that would overlap
  static bool _onStep(double v, double step) {
    final r = v / step;
    return (r - r.roundToDouble()).abs() < 0.001;
  }

  // Axis labels
  FlTitlesData _titles(double yInterval) {
    final xInterval = TrendAxis.labelInterval(maxX - minX, daily: axis.daily);
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        axisNameSize: 18,
        axisNameWidget: Text(unit, style: const TextStyle(fontSize: 10.5, color: AppColors.textGrey)),
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 40,
          interval: yInterval,
          getTitlesWidget: (v, meta) => _onStep(v, yInterval)
              ? Text(_fmt(v), style: const TextStyle(fontSize: 10, color: AppColors.textGrey))
              : const SizedBox.shrink(),
        ),
      ),
      bottomTitles: AxisTitles(
        axisNameSize: 18,
        axisNameWidget: Text(
          axis.daily ? 'trends_date'.tr() : 'trends_time'.tr(),
          style: const TextStyle(fontSize: 10.5, color: AppColors.textGrey),
        ),
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          interval: xInterval,
          getTitlesWidget: (v, meta) {
            if (!_onStep(v, xInterval)) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(axis.label(v), style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            );
          },
        ),
      ),
    );
  }

  // Dashed lines
  ExtraLinesData _extraLines() => ExtraLinesData(
    horizontalLines: [
      for (final l in lines) HorizontalLine(y: l.y, color: l.color, strokeWidth: 1.5, dashArray: [6, 4]),
    ],
  );

  // Grid lines
  FlGridData _grid(double lo, double hi) => FlGridData(
    drawVerticalLine: false,
    horizontalInterval: _yInterval(lo, hi),
    getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.divider, strokeWidth: 1),
  );

  static const _tipStyle = TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) => bars ? _bar() : _line();

  // Line chart
  Widget _line() {
    final (lo, hi) = _yRange();
    final shownCount = _inView.length;
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: lo,
        maxY: hi,
        clipData: const FlClipData.all(),
        gridData: _grid(lo, hi),
        borderData: FlBorderData(show: false),
        titlesData: _titles(_yInterval(lo, hi)),
        extraLinesData: _extraLines(),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipBgColor: AppColors.slateDark,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) =>
                spots.map((s) => LineTooltipItem(_tooltip(points[s.spotIndex]), _tipStyle)).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final p in points) FlSpot(p.x, p.y)],
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 2.5,
            dotData: FlDotData(
              show: shownCount <= 45,
              getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
                radius: shownCount <= 20 ? 3.5 : 2.5,
                color: color,
                strokeWidth: 1.5,
                strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.08)),
          ),
        ],
      ),
    );
  }

  // Bar chart
  Widget _bar() {
    final (lo, hi) = _yRange();
    final first = minX.round();
    final last = maxX.round();
    final shown = last - first + 1;
    final width = shown > 14 ? 6.0 : (shown > 7 ? 10.0 : 16.0);
    return BarChart(
      BarChartData(
        minY: lo,
        maxY: hi,
        alignment: BarChartAlignment.spaceBetween,
        gridData: _grid(lo, hi),
        borderData: FlBorderData(show: false),
        titlesData: _titles(_yInterval(lo, hi)),
        extraLinesData: _extraLines(),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            tooltipBgColor: AppColors.slateDark,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem: (group, gi, rod, ri) =>
                BarTooltipItem('${axis.longLabel(group.x.toDouble())}\n${_fmt(rod.toY)} $unit', _tipStyle),
          ),
        ),
        barGroups: [
          for (var d = first; d <= last; d++)
            BarChartGroupData(
              x: d,
              barRods: [
                BarChartRodData(
                  toY: points.where((p) => p.x.round() == d).fold(0.0, (a, p) => a + p.y),
                  color: color,
                  width: width,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// Average, lowest and highest
class TrendStatsRow extends StatelessWidget {
  final List<TrendPoint> points;
  final String Function(double) fmt;

  const TrendStatsRow({super.key, required this.points, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final ys = points.map((p) => p.y).toList();
    final avg = ys.reduce((a, b) => a + b) / ys.length;
    Widget stat(String label, double v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
          Text(
            fmt(v),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.slateDark),
          ),
        ],
      ),
    );
    return Row(
      children: [
        stat('trends_average'.tr(), avg),
        stat('trends_min'.tr(), ys.reduce(min)),
        stat('trends_max'.tr(), ys.reduce(max)),
      ],
    );
  }
}

// Key for the dashed lines
class TrendLegend extends StatelessWidget {
  final List<TrendRefLine> lines;
  final String Function(double) fmt;
  final String unit;

  const TrendLegend({super.key, required this.lines, required this.fmt, required this.unit});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    children: [
      for (final l in lines)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 16, height: 2, color: l.color),
            const SizedBox(width: 4),
            Text('${l.label}: ${fmt(l.y)} $unit', style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
          ],
        ),
    ],
  );
}

// Everything needed to draw one chart
class TrendSeries {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final String unit;
  final int decimals;
  final List<TrendPoint> points;
  final List<TrendRefLine> lines;
  final TrendAxis axis;
  final bool bars;
  final bool minYZero;

  const TrendSeries({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.unit,
    this.decimals = 0,
    required this.points,
    required this.lines,
    required this.axis,
    this.bars = false,
    this.minYZero = false,
  });

  // Show a value
  String fmt(double v) => v.toStringAsFixed(decimals);
}

// Chart card with a full-screen button
class TrendChartCard extends StatelessWidget {
  final TrendSeries series;

  const TrendChartCard({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final s = series;
    final raw = s.points;
    final bucket = s.axis.daily ? null : TrendMath.bucketFor(raw, s.axis.maxX - s.axis.minX);
    final shown = bucket == null ? raw : TrendMath.average(raw, bucket);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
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
              Icon(s.icon, color: s.color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slateDark),
                ),
              ),
              if (raw.isNotEmpty)
                Text(
                  '${s.fmt(raw.last.y)} ${s.unit}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: s.color),
                ),
            ],
          ),
          if (s.subtitle != null) ...[
            const SizedBox(height: 2),
            Text(s.subtitle!, style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
          ],
          const SizedBox(height: 10),
          if (raw.isEmpty)
            SizedBox(
              height: 80,
              child: Center(
                child: Text('trends_no_values'.tr(), style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
              ),
            )
          else ...[
            TrendStatsRow(points: raw, fmt: s.fmt),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: TrendChart(
                points: shown,
                lines: s.lines,
                axis: s.axis,
                minX: s.axis.minX,
                maxX: s.axis.maxX,
                color: s.color,
                unit: s.unit,
                decimals: s.decimals,
                bars: s.bars,
                minYZero: s.minYZero,
              ),
            ),
            if (s.lines.isNotEmpty) ...[
              const SizedBox(height: 6),
              TrendLegend(lines: s.lines, fmt: s.fmt, unit: s.unit),
            ],
            if (bucket != null) ...[
              const SizedBox(height: 6),
              Text(
                'trends_averaged_note'.tr(namedArgs: {'min': bucket.toStringAsFixed(0)}),
                style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => TrendDetailScreen(series: s))),
                icon: const Icon(Icons.zoom_in_rounded, size: 20),
                label: Text('trends_zoom_button'.tr()),
                style: TextButton.styleFrom(foregroundColor: AppColors.darkTeal),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
