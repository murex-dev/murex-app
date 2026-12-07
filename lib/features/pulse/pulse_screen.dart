import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// PLACEHOLDER — Phase 3 (spec §32). Not wired into the router.
/// Daily Pulse: one question per day, one vote per user (spec §15).
/// Built in Phase 3 with the `daily_pulses` / `daily_pulse_options` /
/// `daily_pulse_votes` tables — never faked.
class PulseScreen extends StatelessWidget {
  const PulseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyPulse)),
      body: EmptyState(
        icon: Icons.how_to_vote_outlined,
        title: l10n.dailyPulse,
        subtitle: l10n.t('comingPhase3'),
      ),
    );
  }
}
