import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// PLACEHOLDER — Phase 4 (spec §32). Not wired into the router.
/// Challenges (spec §21): joinable, time-boxed, server-verified.
/// Built in Phase 4 with the `challenges` / `challenge_participants` tables.
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('startChallenge'))),
      body: EmptyState(
        icon: Icons.emoji_events_outlined,
        title: l10n.t('startChallenge'),
        subtitle: l10n.t('comingPhase4'),
      ),
    );
  }
}
