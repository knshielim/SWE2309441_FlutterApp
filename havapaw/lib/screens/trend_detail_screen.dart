// Full-screen chart. Zoom in to see every reading and tap a point for its value
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/trend_chart.dart';

// Full-screen trend chart
class TrendDetailScreen extends StatefulWidget {
  final TrendSeries series;

  const TrendDetailScreen({super.key, required this.series});

  @override
  State<TrendDetailScreen> createState() => _TrendDetailScreenState();
}

// Handles zooming the chart
class _TrendDetailScreenState extends State<TrendDetailScreen> {
  late RangeValues _view;

  // Chart limits
  TrendAxis get _axis => widget.series.axis;
  // Full width of the chart
  double get _full => _axis.maxX - _axis.minX;

  @override
  void initState() {
    super.initState();
    _view = RangeValues(_axis.minX, _axis.maxX);
  }

  // Zoom to a width, keeping the middle
  void _setSpan(double span) {
    span = span.clamp(min(_axis.minSpan, _full), _full);
    final centre = (_view.start + _view.end) / 2;
    var start = centre - span / 2;
    var end = centre + span / 2;
    if (start < _axis.minX) {
      end += _axis.minX - start;
      start = _axis.minX;
    }
    if (end > _axis.maxX) {
      start -= end - _axis.maxX;
      end = _axis.maxX;
    }
    setState(() => _view = RangeValues(max(start, _axis.minX), end));
  }

  // Move or resize the zoom with the slider
  void _onSlider(RangeValues v) {
    if (v.end - v.start < min(_axis.minSpan, _full)) return;
    setState(() => _view = v);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final span = _view.end - _view.start;
    final inView = s.points.where((p) => p.x >= _view.start && p.x <= _view.end).toList();
    final bucket = _axis.daily ? null : TrendMath.bucketFor(inView, span, maxPoints: 60);
    final all = bucket == null ? s.points : TrendMath.average(s.points, bucket);
    final shown = TrendMath.visible(all, _view.start, _view.end);
    final zoomedIn = span < _full - 0.001;
    final canZoomIn = span > min(_axis.minSpan, _full) + 0.001;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(s.title),
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.slateDark),
        actions: [
          if (zoomedIn)
            TextButton(
              onPressed: () => setState(() => _view = RangeValues(_axis.minX, _axis.maxX)),
              child: Text('trends_reset_zoom'.tr()),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('trends_zoom_hint'.tr(), style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
              const SizedBox(height: 10),
              if (inView.isNotEmpty) TrendStatsRow(points: inView, fmt: s.fmt),
              const SizedBox(height: 6),
              Text(
                'trends_showing'.tr(
                  namedArgs: {'from': _axis.longLabel(_view.start), 'to': _axis.longLabel(_view.end)},
                ),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s.color),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: inView.isEmpty
                    ? Center(
                        child: Text(
                          'trends_no_values'.tr(),
                          style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
                        ),
                      )
                    : TrendChart(
                        points: shown,
                        lines: s.lines,
                        axis: _axis,
                        minX: _view.start,
                        maxX: _view.end,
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
              const SizedBox(height: 4),
              Text(
                bucket == null
                    ? (_axis.daily ? '' : 'trends_every_reading'.tr())
                    : 'trends_averaged_zoom'.tr(namedArgs: {'min': bucket.toStringAsFixed(0)}),
                style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
              ),
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'trends_zoom_out'.tr(),
                    onPressed: zoomedIn ? () => _setSpan(span * 2) : null,
                    icon: const Icon(Icons.zoom_out_rounded),
                  ),
                  Expanded(
                    child: RangeSlider(
                      values: _view,
                      min: _axis.minX,
                      max: _axis.maxX,
                      divisions: _axis.daily && _full > 0 ? _full.round() : null,
                      activeColor: s.color,
                      labels: RangeLabels(_axis.longLabel(_view.start), _axis.longLabel(_view.end)),
                      onChanged: _full > 0 ? _onSlider : null,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'trends_zoom_in'.tr(),
                    onPressed: canZoomIn ? () => _setSpan(span / 2) : null,
                    icon: const Icon(Icons.zoom_in_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
