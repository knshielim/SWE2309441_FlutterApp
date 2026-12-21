// A short guided tour of the app, shown once after the first sign-in and
// available again from Profile. Testers found the many functions hard to
// find at first, so each page says where things are and what they are for.
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

class AppTourScreen extends StatefulWidget {
  const AppTourScreen({super.key});

  static const seenKey = 'app_tour_seen';

  /// Opens the tour if this phone has not seen it yet.
  static Future<void> showIfFirstTime(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(seenKey) ?? false) return;
      await prefs.setBool(seenKey, true);
    } catch (_) {
      return;
    }
    if (!context.mounted) return;
    await Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const AppTourScreen()));
  }

  @override
  State<AppTourScreen> createState() => _AppTourScreenState();
}

class _TourPage {
  final IconData icon;
  final Color color;
  final String key; // tour_<key>_title, tour_<key>_body, tour_<key>_points

  const _TourPage(this.icon, this.color, this.key);
}

class _AppTourScreenState extends State<AppTourScreen> {
  static const _pages = [
    _TourPage(Icons.pets_rounded, AppColors.primaryTeal, 'welcome'),
    _TourPage(Icons.home_rounded, Color(0xFF3B82F6), 'home'),
    _TourPage(Icons.favorite_rounded, AppColors.alertRed, 'health'),
    _TourPage(Icons.map_rounded, Color(0xFF16A34A), 'map'),
    _TourPage(Icons.smart_toy_rounded, Color(0xFF6366F1), 'vet'),
    _TourPage(Icons.person_rounded, Color(0xFFD97706), 'profile'),
  ];

  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _pages.length - 1) {
      Navigator.pop(context);
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(last ? '' : 'tour_skip'.tr()),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => _TourPageView(page: _pages[i]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primaryTeal : AppColors.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Row(
                children: [
                  if (_index > 0)
                    TextButton(
                      onPressed: () => _controller.previousPage(
                          duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                      child: Text('tour_back'.tr()),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _next,
                    child: Text(last ? 'tour_done'.tr() : 'tour_next'.tr()),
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

class _TourPageView extends StatelessWidget {
  final _TourPage page;

  const _TourPageView({required this.page});

  @override
  Widget build(BuildContext context) {
    final points = 'tour_${page.key}_points'.tr().split('\n').where((p) => p.trim().isNotEmpty).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: page.color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(page.icon, size: 48, color: page.color),
          ),
          const SizedBox(height: 24),
          Text(
            'tour_${page.key}_title'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.slateDark),
          ),
          const SizedBox(height: 10),
          Text(
            'tour_${page.key}_body'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.textGrey, height: 1.45),
          ),
          const SizedBox(height: 20),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_rounded, size: 20, color: page.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(p, style: const TextStyle(fontSize: 14.5, color: AppColors.slateDark, height: 1.4)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
