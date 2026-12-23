import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../models/collar_data.dart';
import '../theme/app_theme.dart';

// Shows if the collar is live and its battery
class CollarStatusBar extends StatefulWidget {
  final CollarData reading;

  // No reading for 3 minutes means the collar is offline
  static const Duration staleAfter = Duration(minutes: 3);

  // Whether a reading is too old
  static bool isStale(CollarData reading, {DateTime? now}) =>
      (now ?? DateTime.now()).difference(reading.timestamp) > staleAfter;

  const CollarStatusBar({super.key, required this.reading});

  // Show a time as "x min ago"
  static String timeAgo(DateTime time, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(time);
    if (diff.inMinutes < 1) return 'just_now'.tr();
    if (diff.inHours < 1) return 'minutes_ago'.tr(args: [diff.inMinutes.toString()]);
    if (diff.inDays < 1) return 'hours_ago'.tr(args: [diff.inHours.toString()]);
    return 'days_ago'.tr(args: [diff.inDays.toString()]);
  }

  @override
  State<CollarStatusBar> createState() => _CollarStatusBarState();
}

// Updates the bar every 30 seconds
class _CollarStatusBarState extends State<CollarStatusBar> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Keep "x min ago" up to date
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reading = widget.reading;
    final isLive = DateTime.now().difference(reading.timestamp) <= CollarStatusBar.staleAfter;
    final battery = reading.batteryLevel;

    final chips = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Chip(
          icon: isLive ? Icons.sensors_rounded : Icons.sensors_off_rounded,
          label: isLive ? 'collar_live'.tr() : 'collar_no_recent_data'.tr(),
          color: isLive ? AppColors.primaryTeal : AppColors.amber,
        ),
        Text(
          'collar_updated_ago'.tr(args: [CollarStatusBar.timeAgo(reading.timestamp)]),
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        if (battery != null)
          _Chip(
            icon: battery < 15
                ? Icons.battery_alert_rounded
                : battery < 50
                    ? Icons.battery_3_bar_rounded
                    : Icons.battery_full_rounded,
            label: 'collar_battery_pct'.tr(args: [battery.toString()]),
            color: battery < 15 ? AppColors.alertRed : AppColors.slateDark,
          ),
      ],
    );
    if (isLive) return chips;

    // Offline: say so, since the numbers are old
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chips,
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.amber.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.amber.withValues(alpha: 0.5)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.power_settings_new_rounded, color: AppColors.amber, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('collar_offline_title'.tr(),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
                    const SizedBox(height: 2),
                    Text(
                      'collar_offline_body'.tr(namedArgs: {
                        'time': DateFormat('d MMM, HH:mm').format(reading.timestamp.toLocal()),
                      }),
                      style: const TextStyle(fontSize: 12, height: 1.35, color: AppColors.textGrey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Small label with an icon
class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Chip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

// Redraws its child every so often, so time-based text stays up to date
class RefreshEvery extends StatefulWidget {
  final Duration period;
  final WidgetBuilder builder;

  const RefreshEvery({super.key, this.period = const Duration(seconds: 30), required this.builder});

  @override
  State<RefreshEvery> createState() => _RefreshEveryState();
}

// Runs the timer
class _RefreshEveryState extends State<RefreshEvery> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.period, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
