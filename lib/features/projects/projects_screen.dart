import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/local_projects_store.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../shell/murex_top_bar.dart';

/// A programmer's own work, and the way to add more of it.
///
/// The list reads the device store first, so a project saved a moment ago is
/// already here, and the tab always offers the next step instead of a dead
/// end.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final projects = ref.watch(localProjectsProvider);
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        title: Text(l10n.myProjects),
        actions: [
          if (projects.isNotEmpty)
            IconButton(
              onPressed: () => context.push('/projects/new'),
              tooltip: l10n.t('addProject'),
              icon: const Icon(Icons.add_rounded),
              color: Theme.of(context).colorScheme.primary,
            ),
        ],
      ),
      body: projects.isEmpty
          ? EmptyState(
              icon: Icons.folder_outlined,
              title: l10n.t('noProjectsYet'),
              subtitle: l10n.t('noProjectsYetDesc'),
              actionLabel: l10n.t('addProject'),
              onAction: () => context.push('/projects/new'),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              itemCount: projects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _ProjectCard(
                project: projects[index],
                onDelete: () => _confirmDelete(context, ref, projects[index]),
              ),
            ),
      floatingActionButton: projects.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/projects/new'),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(l10n.t('addProject')),
            ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Map<String, dynamic> project) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        // the title was drawn against the top edge and its first letter lost
        // its top stroke
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 6),
        contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
        title: Text(
          l10n.t('deleteProject'),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            height: 1.6,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        content: Text(l10n.t('deleteProjectConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.t('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(localProjectsProvider.notifier).remove('${project['id']}');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.t('projectDeleted')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onDelete});

  final Map<String, dynamic> project;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final name = '${project['name'] ?? ''}'.trim();
    final description = '${project['description'] ?? ''}'.trim();
    final link = '${project['link'] ?? ''}'.trim();
    final imagePath = '${project['image_path'] ?? ''}'.trim();
    final hasImage = imagePath.isNotEmpty && File(imagePath).existsSync();
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasImage)
            Image.file(File(imagePath),
                height: 150, fit: BoxFit.cover, width: double.infinity),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: ink),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: TextStyle(
                              fontSize: 12, height: 1.6, color: muted),
                        ),
                      ],
                      if (link.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            link,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(context).colorScheme.primary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  tooltip: AppLocalizations.of(context).t('delete'),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  color: muted,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
