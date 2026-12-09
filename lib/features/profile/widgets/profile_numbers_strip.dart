import 'package:flutter/material.dart';

import '../../../core/data/profile_metrics.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';

/// The numbers a profile proves itself with, per role.
///
/// The two sides of the market do not carry the same numbers and do not share
/// a layout with the labels swapped: a programmer is rated and shows the work
/// they finished, an owner shows what they published, who they worked with,
/// how much of it they saw through, and the rating they were given back.
///
/// No tile shows a zero. Where there is no history the tile shows "لسه" and
/// the one thing that fills it, and a rating that does not exist yet shows
/// "جديد" instead of a score.
class ProfileNumbersStrip extends StatelessWidget {
  const ProfileNumbersStrip({
    super.key,
    required this.isOwner,
    required this.metrics,
  });

  final bool isOwner;
  final ProfileMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final notYet = l10n.t('notYet');
    final tiles = <(IconData, String, String, Color, String)>[];
    if (isOwner) {
      tiles.add((
        Icons.work_outline_rounded,
        metrics.projectsPosted > 0 ? '${metrics.projectsPosted}' : notYet,
        l10n.t('projectsPostedLabel'),
        AppColors.brandViolet,
        l10n.t('projectsPostedHint'),
      ));
      tiles.add((
        Icons.groups_rounded,
        metrics.programmersWorkedWith > 0
            ? '${metrics.programmersWorkedWith}'
            : notYet,
        l10n.t('programmersWorkedLabel'),
        AppColors.brandBlue,
        l10n.t('programmersWorkedHint'),
      ));
      tiles.add((
        Icons.check_circle_outline_rounded,
        metrics.completionPercent == null
            ? notYet
            : '${metrics.completionPercent}%',
        l10n.t('completionLabel'),
        AppColors.lightSuccess,
        l10n.t('completionHint'),
      ));
      tiles.add((
        Icons.star_rounded,
        metrics.hasRating
            ? metrics.rating!.toStringAsFixed(1)
            : l10n.t('ratingNew'),
        l10n.t('ratingLabel'),
        const Color(0xFFF59E0B),
        metrics.hasRating
            ? '${metrics.ratingCount} ${l10n.t('ratingWord')}'
            : l10n.t('ratingHint'),
      ));
    } else {
      tiles.add((
        Icons.star_rounded,
        metrics.hasRating
            ? metrics.rating!.toStringAsFixed(1)
            : l10n.t('ratingNew'),
        l10n.t('ratingLabel'),
        const Color(0xFFF59E0B),
        metrics.hasRating
            ? '${metrics.ratingCount} ${l10n.t('ratingWord')}'
            : l10n.t('ratingHint'),
      ));
      tiles.add((
        Icons.task_alt_rounded,
        metrics.completedProjects > 0
            ? '${metrics.completedProjects}'
            : notYet,
        l10n.t('completedWorks'),
        AppColors.brandViolet,
        l10n.t('completedWorksHint'),
      ));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Row(
        children: [
          for (var k = 0; k < tiles.length; k++) ...[
            if (k > 0) const SizedBox(width: 8),
            Expanded(child: _NumberTile(tile: tiles[k])),
          ],
        ],
      ),
    );
  }
}

class _NumberTile extends StatelessWidget {
  const _NumberTile({required this.tile});

  final (IconData, String, String, Color, String) tile;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tile.$1, size: 15, color: tile.$4),
          const SizedBox(height: 4),
          Text(
            tile.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color:
                  isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130),
            ),
          ),
          Text(
            tile.$3,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
            ),
          ),
          const SizedBox(height: 2),
          // what fills this number, shown under it while it is still empty
          Text(
            tile.$5,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 8.5,
              height: 1.35,
              color:
                  isDark ? const Color(0xFF7C86A0) : const Color(0xFF8A93A8),
            ),
          ),
        ],
      ),
    );
  }
}
