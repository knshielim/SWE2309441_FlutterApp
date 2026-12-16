import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Accent colours for shortcuts, so each one is easy to tell apart at a glance.
class ShortcutColors {
  static const Color teal = AppColors.primaryTeal;
  static const Color indigo = Color(0xFF6366F1);
  static const Color blue = Color(0xFF3B82F6);
  static const Color amber = Color(0xFFD97706);
  static const Color rose = Color(0xFFE11D48);
  static const Color slate = Color(0xFF475569);
}

class ShortcutItem {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color color;
  final VoidCallback? onTap;
  final bool busy;

  const ShortcutItem({
    required this.icon,
    required this.label,
    required this.color,
    this.subtitle,
    this.onTap,
    this.busy = false,
  });
}

class _IconBadge extends StatelessWidget {
  final ShortcutItem item;
  final double size;
  const _IconBadge(this.item, {this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: item.busy
          ? SizedBox(
              width: size * 0.42,
              height: size * 0.42,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: item.color),
            )
          : Icon(item.icon, color: item.color, size: size * 0.5),
    );
  }
}

/// A single compact row of round shortcuts that scrolls sideways if it does not fit.
class ShortcutStrip extends StatelessWidget {
  final List<ShortcutItem> items;
  const ShortcutStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, i) {
          final item = items[i];
          return Semantics(
            button: true,
            label: item.label,
            child: InkWell(
              onTap: item.busy ? null : item.onTap,
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 72,
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    _IconBadge(item),
                    const SizedBox(height: 6),
                    Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slateDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A white card listing tools as rows: icon, title, one-line description and an arrow.
class ShortcutList extends StatelessWidget {
  final List<ShortcutItem> items;
  const ShortcutList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 68, color: AppColors.divider),
            _row(items[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(ShortcutItem item) {
    return Semantics(
      button: true,
      label: item.label,
      child: InkWell(
        onTap: item.busy ? null : item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              _IconBadge(item, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.label,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slateDark)),
                    if (item.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(item.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
            ],
          ),
        ),
      ),
    );
  }
}
