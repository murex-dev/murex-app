import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Notifications (spec §19): in-app only, newest first, unread rows
/// marked with a blue dot, tap marks read, "Mark all as read" in the bar.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Future<List<Map<String, dynamic>>>? _notificationsFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _notificationsFuture = _loadNotifications();
    });
  }

  Future<List<Map<String, dynamic>>> _loadNotifications() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _markAllRead() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    try {
      await SupabaseService.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('backendNotReady')),
          ),
        );
      }
    }
  }

  Future<void> _markRead(String notificationId) async {
    try {
      await SupabaseService.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);
      _reload();
    } catch (_) {
      // Read state is best-effort; the list still shows.
    }
  }

  String _titleFor(AppLocalizations l10n, String kind) {
    switch (kind) {
      case 'new_follower':
        return l10n.t('notifNewFollower');
      case 'new_like':
        return l10n.t('notifNewLike');
      case 'new_comment':
        return l10n.t('notifNewComment');
      case 'new_reply':
        return l10n.t('notifNewReply');
      case 'circle_invitation':
        return l10n.t('notifCircleInvitation');
      case 'circle_activity':
        return l10n.t('notifCircleActivity');
      case 'new_message':
        return l10n.t('notifNewMessage');
      case 'story_interaction':
        return l10n.t('notifStoryInteraction');
      case 'achievement':
        return l10n.t('notifAchievement');
      case 'system':
        return l10n.t('notifSystem');
      default:
        return l10n.notifications;
    }
  }

  String _formatDate(dynamic raw) {
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw);
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notifications),
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: Text(l10n.t('markAllRead')),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _notificationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final notifications = snapshot.data ?? [];
          if (notifications.isEmpty) {
            return EmptyState(
              icon: Icons.notifications_outlined,
              title: l10n.t('noNotificationsYet'),
              subtitle: l10n.t('noNotificationsYetDesc'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                final isRead = notification['is_read'] == true;
                // the schema has no title/body columns: the wording comes
                // from the notification kind, so the app owns it
                final kind = (notification['kind'] as String?)?.trim() ?? '';
                final title = _titleFor(l10n, kind);
                final id = notification['id']?.toString() ?? '';
                return ListTile(
                  leading: isRead
                      ? const Icon(Icons.notifications_outlined)
                      : Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                  title: Text(
                    title.isNotEmpty ? title : l10n.notifications,
                    style: isRead
                        ? null
                        : theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatDate(notification['created_at']),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  onTap: () {
                    if (!isRead && id.isNotEmpty) _markRead(id);
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
