import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:havapaw/screens/trend_detail_screen.dart';
import 'package:havapaw/widgets/trend_chart.dart';

// Two hours of readings, one every 30 seconds, like the collar sends.
List<TrendPoint> _twoHours(DateTime origin, double startX) => [
  for (var i = 0; i < 240; i++)
    TrendPoint(
      startX + i * 0.5,
      80 + (i % 10).toDouble(),
      origin.add(Duration(seconds: ((startX + i * 0.5) * 60).round())),
    ),
];

void main() {
  final origin = DateTime(2026, 12, 6);
  const startX = 600.0; // 10:00

  group('TrendMath', () {
    test('no averaging when there are few points', () {
      final few = _twoHours(origin, startX).take(30).toList();
      expect(TrendMath.bucketFor(few, 15), isNull);
    });

    test('two hours of 30-second readings become 5-minute averages', () {
      final raw = _twoHours(origin, startX);
      final bucket = TrendMath.bucketFor(raw, 120);
      expect(bucket, 5);
      final avg = TrendMath.average(raw, bucket!);
      expect(avg.length, 24);
      expect(avg.first.count, 10);
      expect(avg.first.y, closeTo(84.5, 0.001));
      expect(avg.first.time, raw.first.time);
      expect(avg.first.end, raw[9].time);
      expect(avg.fold<int>(0, (n, p) => n + p.count), 240);
    });

    test('visible keeps one point either side of the window', () {
      final raw = _twoHours(origin, startX);
      final v = TrendMath.visible(raw, 610, 620);
      expect(v.first.x, lessThan(610));
      expect(v.last.x, greaterThan(620));
      expect(v.where((p) => p.x >= 610 && p.x <= 620).length, 21);
    });

    test('axis labels are spaced out', () {
      expect(TrendAxis.labelInterval(120, daily: false), 30);
      expect(TrendAxis.labelInterval(10, daily: false), 2);
      expect(TrendAxis.labelInterval(6, daily: true), 1);
      expect(TrendAxis.labelInterval(29, daily: true), 5);
    });

    test('time axis labels use clock time', () {
      final axis = TrendAxis.time(origin, startX, startX + 120);
      expect(axis.label(630), '10:30');
    });
  });

  testWidgets('card averages dense data and opens the zoom view', (tester) async {
    final series = TrendSeries(
      title: 'Heart rate',
      icon: Icons.favorite,
      color: Colors.red,
      unit: 'bpm',
      points: _twoHours(origin, startX),
      lines: const [],
      axis: TrendAxis.time(origin, startX, startX + 120),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [TrendChartCard(series: series)]),
        ),
      ),
    );
    expect(find.text('trends_averaged_note'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.zoom_in_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(TrendDetailScreen), findsOneWidget);

    // Zoom in three times: 120 -> 60 -> 30 -> 15 minutes, which shows every reading.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('trends_zoom_in'));
      await tester.pump();
    }
    expect(find.text('trends_averaged_zoom'), findsOneWidget);
    await tester.tap(find.byTooltip('trends_zoom_in'));
    await tester.pump();
    expect(find.text('trends_every_reading'), findsOneWidget);
    expect(find.text('trends_reset_zoom'), findsOneWidget);
  });
}
