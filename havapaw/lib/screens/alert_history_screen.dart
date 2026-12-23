import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';
import '../services/alert_history_service.dart';
import '../widgets/collar_status_bar.dart';

// List of past alerts
class AlertHistoryScreen extends StatefulWidget {
  // Tab to open first
  final String? initialType;

  // Alert to scroll to and highlight
  final String? highlightAlertId;

  const AlertHistoryScreen({super.key, this.initialType, this.highlightAlertId});

  @override
  State<AlertHistoryScreen> createState() => _AlertHistoryScreenState();
}

// Shows past alerts in tabs
class _AlertHistoryScreenState extends State<AlertHistoryScreen> {
  late AlertCategory _category =
      widget.initialType == null ? AlertCategory.all : AlertCategory.forType(widget.initialType!);
  final GlobalKey _highlightKey = GlobalKey();
  bool _scrolled = false;
  late final Stream<List<AlertRecord>> _alerts = AlertHistoryService.streamAlerts();

  // Icon and title for each tab
  static (IconData, String) _tab(AlertCategory c) => switch (c) {
        AlertCategory.all => (Icons.notifications_rounded, 'alerts_tab_all'),
        AlertCategory.health => (Icons.favorite_rounded, 'alerts_tab_health'),
        AlertCategory.location => (Icons.location_on_rounded, 'alerts_tab_location'),
        AlertCategory.collar => (Icons.battery_alert_rounded, 'alerts_tab_collar'),
      };

  // Scroll to the highlighted alert
  void _scrollToHighlight() {
    if (_scrolled || widget.highlightAlertId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _highlightKey.currentContext;
      if (ctx == null) return;
      _scrolled = true;
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: 0.1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('alert_history'.tr()),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      backgroundColor: AppColors.background,
      body: StreamBuilder<List<AlertRecord>>(
        stream: _alerts,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryTeal));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('error_loading_data'.tr(), style: const TextStyle(color: AppColors.textGrey)),
              ),
            );
          }
          final all = snapshot.data ?? [];
          final alerts = all.where((a) => _category.includes(a.type)).toList();
          _scrollToHighlight();
          return Column(
            children: [
              // Tabs: All, Health, Location, Collar
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  children: [
                    for (final c in AlertCategory.values) ...[
                      ChoiceChip(
                        avatar: Icon(_tab(c).$1, size: 16,
                            color: _category == c ? Colors.white : AppColors.primaryTeal),
                        label: Text(
                            '${_tab(c).$2.tr()} (${all.where((a) => c.includes(a.type)).length})'),
                        selected: _category == c,
                        showCheckmark: false,
                        selectedColor: AppColors.primaryTeal,
                        backgroundColor: AppColors.cardWhite,
                        side: BorderSide(color: _category == c ? AppColors.primaryTeal : AppColors.divider),
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _category == c ? Colors.white : AppColors.slateDark,
                        ),
                        onSelected: (_) => setState(() => _category = c),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: alerts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.notifications_none_rounded,
                                  size: 56, color: AppColors.textGrey.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              Text(
                                'no_alerts_yet'.tr(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
                              ),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            for (final a in alerts) ...[
                              _AlertTile(
                                key: a.id == widget.highlightAlertId ? _highlightKey : null,
                                alert: a,
                                highlighted: a.id == widget.highlightAlertId,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// One alert in the list
class _AlertTile extends StatelessWidget {
  final AlertRecord alert;
  final bool highlighted; // the alert the user tapped

  const _AlertTile({super.key, required this.alert, this.highlighted = false});

  // Icon for an alert type
  static IconData _iconFor(String type) {
    switch (type) {
      case 'highHeartRate':
      case 'baselineDeviation':
        return Icons.favorite_rounded;
      case 'stressWarning':
        return Icons.psychology_rounded;
      case 'highTemperature':
        return Icons.thermostat_rounded;
      case 'geofenceExit':
        return Icons.location_off_rounded;
      case 'lowBattery':
        return Icons.battery_alert_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  // Colour for an alert type
  static Color _colorFor(String type) {
    switch (type) {
      case 'highHeartRate':
      case 'baselineDeviation':
      case 'geofenceExit':
        return AppColors.alertRed;
      case 'stressWarning':
      case 'highTemperature':
        return AppColors.amber;
      case 'lowBattery':
        return AppColors.slateDark;
      default:
        return AppColors.primaryTeal;
    }
  }

  // Show the date and time
  static String _formatDate(BuildContext context, DateTime t) {
    final l = MaterialLocalizations.of(context);
    return '${l.formatShortMonthDay(t)}, ${l.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
  }

  @override
  Widget build(BuildContext context) {
    final icon = _iconFor(alert.type);
    final color = _colorFor(alert.type);
    final created = alert.createdAt;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted ? color.withValues(alpha: 0.06) : AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: highlighted ? color : AppColors.divider, width: highlighted ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(alert.title,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
                    const SizedBox(height: 4),
                    Text(alert.body, style: const TextStyle(fontSize: 13, color: AppColors.slateDark, height: 1.4)),
                    if (created != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_formatDate(context, created)} · ${CollarStatusBar.timeAgo(created)}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text('was_alert_useful'.tr(),
                    style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
              ),
              _FeedbackButton(
                alert: alert,
                value: 'useful',
                icon: Icons.thumb_up_alt_rounded,
                tooltip: 'useful'.tr(),
              ),
              const SizedBox(width: 4),
              _FeedbackButton(
                alert: alert,
                value: 'not_useful',
                icon: Icons.thumb_down_alt_rounded,
                tooltip: 'not_useful'.tr(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Helpful / not helpful button
class _FeedbackButton extends StatelessWidget {
  final AlertRecord alert;
  final String value;
  final IconData icon;
  final String tooltip;

  const _FeedbackButton({required this.alert, required this.value, required this.icon, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    final selected = alert.feedback == value;
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      // Tap again to clear the rating
      onPressed: () => AlertHistoryService.setFeedback(alert.id, selected ? null : value),
      icon: Icon(icon, size: 20, color: selected ? AppColors.primaryTeal : AppColors.textGrey.withValues(alpha: 0.5)),
    );
  }
}
