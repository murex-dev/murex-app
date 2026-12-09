import 'package:flutter/material.dart';

import '../../core/data/pilot_seed.dart';
import '../../core/theme/app_theme.dart';
import 'verified_badge.dart';

/// One person who does the work, as a client compares them: who they are,
/// what they do, and the three numbers that decide the order they appear in.
class TalentCard extends StatelessWidget {
  const TalentCard({
    super.key,
    required this.talent,
    required this.favourite,
    required this.onFavourite,
    this.onTap,
  });

  final PilotTalent talent;
  final bool favourite;
  final VoidCallback onFavourite;
  final VoidCallback? onTap;

  Color _ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFF2F4FA)
          : const Color(0xFF1B2130);

  Color _muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF9AA3B7)
          : const Color(0xFF5B6478);

  Color _card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF171C2C)
          : Colors.white;

  Color _line(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF2A3147)
          : AppColors.lightTintBorder;

  @override
  Widget build(BuildContext context) {
    final hasRating = talent.reviewsCount > 0 || talent.rating > 0;
    return Material(
      color: _card(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line(context)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(talent: talent),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            talent.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: _ink(context),
                            ),
                          ),
                        ),
                        if (talent.verified) ...[
                          const SizedBox(width: 5),
                          const VerifiedBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [talent.specialty, talent.city]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _muted(context),
                      ),
                    ),
                    if (talent.headline.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        talent.headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _muted(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Stat(
                          icon: Icons.star_rounded,
                          color: const Color(0xFFF59E0B),
                          text: hasRating
                              ? talent.rating.toStringAsFixed(1)
                              : 'لسه مفيش تقييم',
                        ),
                        _Stat(
                          icon: Icons.task_alt_rounded,
                          color: AppColors.brandViolet,
                          text: '${talent.completedWorks} شغل مكتمل',
                        ),
                        _Stat(
                          icon: Icons.local_fire_department_rounded,
                          color: const Color(0xFFF97316),
                          text: '${talent.streakDays} يوم متتابع',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onFavourite,
                tooltip: favourite ? 'شيل من المفضلة' : 'ضيف للمفضلة',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  favourite
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 20,
                  color: favourite ? AppColors.brandViolet : _muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.talent});

  final PilotTalent talent;

  @override
  Widget build(BuildContext context) {
    final initial = talent.name.isNotEmpty ? talent.name.characters.first : '?';
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEDF1FF), Color(0xFFE3E8FF)],
        ),
      ),
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: AppColors.brandViolet,
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF9AA3B7)
                : const Color(0xFF5B6478),
          ),
        ),
      ],
    );
  }
}

/// A small factual chip: a budget, a duration, a count. Each fact is its own
/// widget rather than one dot-joined string, so RTL bidi cannot reorder the
/// numbers inside it and change what a person reads.
class MetaChip extends StatelessWidget {
  const MetaChip({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF20263A) : AppColors.lightTint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon,
                size: 11,
                color:
                    isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478)),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            maxLines: 1,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
            ),
          ),
        ],
      ),
    );
  }
}
