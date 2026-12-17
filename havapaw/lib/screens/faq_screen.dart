import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Plain-language answers to the questions new owners ask most.
class FAQScreen extends StatelessWidget {
  const FAQScreen({super.key});

  // Each entry is (icon, translation number): faq_q{n} / faq_a{n}
  static const _items = <(IconData, int)>[
    (Icons.pets_rounded, 1),
    (Icons.flag_rounded, 2),
    (Icons.bedtime_rounded, 3),
    (Icons.cloud_off_rounded, 4),
    (Icons.link_off_rounded, 5),
    (Icons.map_rounded, 6),
    (Icons.notifications_rounded, 7),
    (Icons.emergency_rounded, 8),
    (Icons.chat_rounded, 9),
    (Icons.group_rounded, 10),
    (Icons.lock_rounded, 11),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('faq'.tr())),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'faq_intro'.tr(),
              style: const TextStyle(fontSize: 14, color: AppColors.textGrey, height: 1.4),
            ),
            const SizedBox(height: 16),
            for (final (icon, n) in _items) _FAQItem(icon: icon, question: 'faq_q$n'.tr(), answer: 'faq_a$n'.tr()),
          ],
        ),
      ),
    );
  }
}

class _FAQItem extends StatelessWidget {
  final IconData icon;
  final String question;
  final String answer;

  const _FAQItem({required this.icon, required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(62, 0, 16, 16),
          iconColor: AppColors.primaryTeal,
          collapsedIconColor: AppColors.textGrey,
          leading: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(color: AppColors.lightTeal, shape: BoxShape.circle),
            child: Icon(icon, color: AppColors.primaryTeal, size: 18),
          ),
          title: Text(
            question,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.slateDark),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(answer, style: const TextStyle(fontSize: 13.5, color: AppColors.slateDark, height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }
}
