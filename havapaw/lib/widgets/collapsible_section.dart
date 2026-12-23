import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

// Section that opens and closes when you tap its title (remembered on this phone)
class CollapsibleSection extends StatefulWidget {
  final String storageKey;
  final IconData icon;
  final String title;
  final Widget child;
  final bool initiallyExpanded;
  final Widget? badge; // e.g. a count
  final bool forceOpen; // open it even if it was closed last time

  const CollapsibleSection({
    super.key,
    required this.storageKey,
    required this.icon,
    required this.title,
    required this.child,
    this.initiallyExpanded = true,
    this.badge,
    this.forceOpen = false,
  });

  @override
  State<CollapsibleSection> createState() => _CollapsibleSectionState();
}

// Opens and closes the section
class _CollapsibleSectionState extends State<CollapsibleSection> {
  late bool _expanded = widget.forceOpen || widget.initiallyExpanded;

  // Where the open/closed choice is saved
  String get _prefsKey => 'section_open_${widget.storageKey}';

  @override
  void initState() {
    super.initState();
    if (widget.forceOpen) return;
    SharedPreferences.getInstance()
        .then((prefs) {
          final saved = prefs.getBool(_prefsKey);
          if (saved != null && mounted && saved != _expanded) {
            setState(() => _expanded = saved);
          }
        })
        .catchError((Object e) => debugPrint('CollapsibleSection: $e'));
  }

  // Open or close
  void _toggle() {
    setState(() => _expanded = !_expanded);
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool(_prefsKey, _expanded))
        .catchError((Object e) {
          debugPrint('CollapsibleSection: $e');
          return false;
        });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          label: widget.title,
          child: InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.lightTeal,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      widget.icon,
                      color: AppColors.primaryTeal,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.slateDark,
                      ),
                    ),
                  ),
                  if (widget.badge != null) ...[
                    widget.badge!,
                    const SizedBox(width: 8),
                  ],
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// Section title that does not close
class SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const SectionHeader({super.key, required this.icon, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.lightTeal,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primaryTeal, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slateDark),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
