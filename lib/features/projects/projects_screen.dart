import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../shell/murex_top_bar.dart';
import '../../core/theme/app_theme.dart';

/// PLACEHOLDER — Phase 4 (spec §32). Not wired into the router.
/// Projects showcase (spec §20): idea / in progress / completed / paused.
/// Built in Phase 4 with the `projects` / `project_likes` tables.
class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      appBar: MurexTopBar(showBack: true, title: Text(l10n.myProjects)),
      // no roadmap promises on a screen the user opened looking for their
      // own work: it says what will be here and why it matters
      body: EmptyState(
        icon: Icons.folder_outlined,
        title: l10n.t('noProjectsYet'),
        subtitle: l10n.t('noProjectsYetDesc'),
      ),
    );
  }
}
