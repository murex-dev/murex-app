import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../messages/messages_screen.dart';

/// The inbox: notifications and messages as two tabs of one screen, so the
/// app bar carries a single bell instead of a bell and a chat bubble.
///
/// Notifications (spec §19): in-app only, newest first, unread rows marked
/// with a dot, tap marks read, "Mark all as read" in the bar while the
/// notifications tab is the one in front.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _notificationsKey = GlobalKey<NotificationsListState>();

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notifications),
        actions: [
          AnimatedBuilder(
            animation: _tabs,
            builder: (context, _) => _tabs.index == 0
                ? TextButton(
                    onPressed: () =>
                        _notificationsKey.currentState?.markAllRead(),
                    child: Text(l10n.t('markAllRead')),
                  )
                : const SizedBox.shrink(),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: l10n.notifications),
            Tab(text: l10n.messages),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          NotificationsList(key: _notificationsKey),
          const MessagesList(),
        ],
      ),
    );
  }
}

class NotificationsList extends ConsumerStatefulWidget {
  const NotificationsList({super.key});

  @override
  ConsumerState<NotificationsList> createState() => NotificationsListState();
}

class NotificationsListState extends ConsumerState<NotificationsList> {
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

  Future<void> markAllRead() async {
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
          .update({'is_read': true}).eq('id', notificationId);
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

  /// Tapping a notification marks it read and opens the thing it is about.
  /// The schema stores `entity_type` + `entity_id`, so the app decides where
  /// each kind lands instead of leaving the row inert.
  void _open(Map<String, dynamic> notification, String id, bool isRead) {
    if (!isRead && id.isNotEmpty) _markRead(id);
    final kind = (notification['kind'] as String?)?.trim() ?? '';
    final entityType = (notification['entity_type'] as String?)?.trim() ?? '';
    final entityId = notification['entity_id']?.toString() ?? '';
    final actorId = notification['actor_id']?.toString() ?? '';

    String? path;
    if (entityId.isNotEmpty) {
      switch (entityType) {
        case 'post':
          path = '/post/$entityId';
          break;
        case 'conversation':
          path = '/conversation/$entityId';
          break;
        case 'story':
          path = '/stories/view/$entityId';
          break;
        case 'circle':
          path = '/circles';
          break;
        case 'project':
          path = '/profile';
          break;
      }
    }
    path ??= switch (kind) {
      'new_follower' => actorId.isEmpty ? null : '/user/$actorId',
      'achievement' => '/profile',
      _ => null,
    };
    if (path != null && mounted) context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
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
                  leading: _NotificationIcon(kind: kind, isRead: isRead),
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
                  onTap: () => _open(notification, id, isRead),
                );
              },
            ),
          );
        },
      );
  }
}

/// A coloured tile per notification kind, with a small unread dot on the
/// corner. Colour is the cheapest way to tell a like from a follow at a glance.
class _NotificationIcon extends StatelessWidget {
  const _NotificationIcon({required this.kind, required this.isRead});

  final String kind;
  final bool isRead;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    IconData icon;
    Color color;
    Color tint;
    switch (kind) {
      case 'like':
        icon = Icons.favorite_rounded;
        color = const Color(0xFFEC4899);
        tint = isDark ? AppColors.darkRoseTint : AppColors.lightRoseTint;
        break;
      case 'comment':
        icon = Icons.chat_bubble_rounded;
        color = AppColors.brandBlue;
        tint = isDark ? const Color(0xFF152036) : const Color(0xFFEFF6FF);
        break;
      case 'follow':
        icon = Icons.person_add_alt_1_rounded;
        color = AppColors.brandViolet;
        tint = isDark ? const Color(0xFF1E1733) : const Color(0xFFF5F3FF);
        break;
      default:
        icon = Icons.notifications_rounded;
        color = AppColors.brandIndigo;
        tint = isDark ? AppColors.darkChipTint : AppColors.lightChipTint;
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20, color: color),
        ),
        if (!isRead)
          PositionedDirectional(
            top: -3,
            end: -3,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: AppColors.brandBlue,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
