import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// About page
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('about_title'.tr()),
        backgroundColor: AppColors.primaryTeal,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo
              Center(
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primaryTeal, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.darkTeal.withValues(alpha: 0.2),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // App name and version
              Center(
                child: Column(
                  children: [
                    const Text(
                      'HavaPaw',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slateDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'about_version'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Description
              Text(
                'about_title'.tr(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slateDark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'about_desc'.tr(),
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textGrey,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),

              // Features
              Text(
                'about_key_features'.tr(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slateDark,
                ),
              ),
              const SizedBox(height: 12),
              _FeatureItem(
                icon: Icons.pets,
                title: 'about_feat_pets'.tr(),
                description: 'about_feat_pets_desc'.tr(),
              ),
              const SizedBox(height: 12),
              _FeatureItem(
                icon: Icons.favorite_rounded,
                title: 'about_feat_health'.tr(),
                description: 'about_feat_health_desc'.tr(),
              ),
              const SizedBox(height: 12),
              _FeatureItem(
                icon: Icons.bluetooth_rounded,
                title: 'about_feat_collar'.tr(),
                description: 'about_feat_collar_desc'.tr(),
              ),
              const SizedBox(height: 12),
              _FeatureItem(
                icon: Icons.location_on_rounded,
                title: 'about_feat_location'.tr(),
                description: 'about_feat_location_desc'.tr(),
              ),
              const SizedBox(height: 24),

              // Contact
              Text(
                'about_contact'.tr(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slateDark,
                ),
              ),
              const SizedBox(height: 12),
              _ContactItem(
                icon: Icons.email_rounded,
                label: 'email'.tr(),
                value: 'support@havapaw.com',
              ),
              const SizedBox(height: 12),
              _ContactItem(
                icon: Icons.language_rounded,
                label: 'about_website'.tr(),
                value: 'www.havapaw.com',
              ),
              const SizedBox(height: 30),

              // Copyright
              Center(
                child: Text(
                  'about_copyright'.tr(),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// One feature row
class _FeatureItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.lightTeal,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primaryTeal, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slateDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textGrey,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// One contact row
class _ContactItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ContactItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryTeal, size: 20),
        const SizedBox(width: 12),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.slateDark,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textGrey,
          ),
        ),
      ],
    );
  }
}
