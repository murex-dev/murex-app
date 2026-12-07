import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// PLACEHOLDER — Phase 4 (spec §32). Not wired into the router.
/// Developer Timeline: chronological journey events (spec §14).
/// Built in Phase 4 with the `timeline_events` table.
class TimelineScreen extends StatelessWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myTimeline)),
      body: EmptyState(
        icon: Icons.timeline_outlined,
        title: l10n.myTimeline,
        subtitle: l10n.t('comingPhase4'),
      ),
    );
  }
}
