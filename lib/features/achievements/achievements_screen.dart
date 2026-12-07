import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// PLACEHOLDER — Phase 4 (spec §32). Not wired into the router.
/// Achievements / badges (spec §21): awarded server-side only, never faked.
/// Built in Phase 4 with the `achievements` / `user_achievements` tables.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.achievements)),
      body: EmptyState(
        icon: Icons.military_tech_outlined,
        title: l10n.achievements,
        subtitle: l10n.t('comingPhase4'),
      ),
    );
  }
}
