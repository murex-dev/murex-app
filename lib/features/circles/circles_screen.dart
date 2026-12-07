import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Developer circles (spec §13): small groups, max 10 members in v1.
/// Lists real circles, creates new ones, and joins via a bottom sheet.
class CirclesScreen extends ConsumerStatefulWidget {
  const CirclesScreen({super.key});

  @override
  ConsumerState<CirclesScreen> createState() => _CirclesScreenState();
}

class _CirclesScreenState extends ConsumerState<CirclesScreen> {
  Future<List<Map<String, dynamic>>>? _circlesFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _circlesFuture = _loadCircles();
    });
  }

  Future<List<Map<String, dynamic>>> _loadCircles() async {
    try {
      final rows = await SupabaseService.client
          .from('circles')
          .select()
          .order('created_at', ascending: false);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> _memberCount(String circleId) async {
    try {
      final rows = await SupabaseService.client
          .from('circle_members')
          .select('id')
          .eq('circle_id', circleId);
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _showCreateDialog() async {
    final l10n = AppLocalizations.of(context);
    final nameController = TextEditingController();
    final descController = TextEditingController();
    var creating = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(l10n.t('createCircle')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: l10n.t('circleName'),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descController,
                    decoration: InputDecoration(
                      labelText: l10n.t('circleDescription'),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: creating
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          if (name.isEmpty) return;
                          final userId =
                              AuthService().currentUser?.id;
                          if (userId == null) return;
                          setDialogState(() => creating = true);
                          try {
                            await SupabaseService.client
                                .from('circles')
                                .insert({
                              'creator_id': userId,
                              'name': name,
                              'description': descController.text.trim(),
                              'max_members': 10,
                            });
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(true);
                            }
                          } catch (_) {
                            setDialogState(() => creating = false);
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    AppLocalizations.of(dialogContext)
                                        .t('backendNotReady'),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  child: Text(l10n.t('createCircle')),
                ),
              ],
            );
          },
        );
      },
    );
    nameController.dispose();
    descController.dispose();
    if (created == true) _reload();
  }

  Future<void> _showCircleSheet(Map<String, dynamic> circle) async {
    final l10n = AppLocalizations.of(context);
    final circleId = circle['id']?.toString() ?? '';
    final name = (circle['name'] as String?)?.trim() ?? '';
    final description = (circle['description'] as String?)?.trim() ?? '';
    final count = await _memberCount(circleId);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(description),
                ],
                const SizedBox(height: 8),
                Text(
                  '$count ${l10n.t('members')}',
                  style: Theme.of(sheetContext)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(
                        color: Theme.of(sheetContext)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final userId = AuthService().currentUser?.id;
                      if (userId == null) return;
                      try {
                        await SupabaseService.client
                            .from('circle_members')
                            .insert({
                          'circle_id': circleId,
                          'user_id': userId,
                        });
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.t('joinCircle')),
                            ),
                          );
                        }
                      } catch (_) {
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.t('backendNotReady')),
                            ),
                          );
                        }
                      }
                    },
                    child: Text(l10n.t('joinCircle')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.circles),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: l10n.t('createCircle'),
            onPressed: _showCreateDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        icon: const Icon(Icons.add),
        label: Text(l10n.t('createCircle')),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _circlesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final circles = snapshot.data ?? [];
          if (circles.isEmpty) {
            return EmptyState(
              icon: Icons.group_outlined,
              title: l10n.t('noCirclesYet'),
              subtitle: l10n.t('noCirclesYetDesc'),
              actionLabel: l10n.t('createCircle'),
              onAction: _showCreateDialog,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              itemCount: circles.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final circle = circles[index];
                final name = (circle['name'] as String?)?.trim() ?? '';
                final description =
                    (circle['description'] as String?)?.trim() ?? '';
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        Theme.of(context).colorScheme.secondaryContainer,
                    child: Icon(
                      Icons.group_outlined,
                      color: Theme.of(context)
                          .colorScheme
                          .onSecondaryContainer,
                    ),
                  ),
                  title: Text(name),
                  subtitle: description.isNotEmpty
                      ? Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  onTap: () => _showCircleSheet(circle),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
