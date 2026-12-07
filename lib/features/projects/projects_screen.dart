import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// PLACEHOLDER — Phase 4 (spec §32). Not wired into the router.
/// Projects showcase (spec §20): idea / in progress / completed / paused.
/// Built in Phase 4 with the `projects` / `project_likes` tables.
class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myProjects)),
      body: EmptyState(
        icon: Icons.folder_outlined,
        title: l10n.myProjects,
        subtitle: l10n.t('comingPhase4'),
      ),
    );
  }
}
