import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/feature_page.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../shell/murex_top_bar.dart';
import '../../core/theme/app_theme.dart';

/// Notifications, newest first inside a group, and the ones that can be
/// answered are answered in the row itself instead of sending the reader
/// somewhere else first. Chat is its own tab in the bar, not a tab here.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _notificationsKey = GlobalKey<NotificationsListState>();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        },
        title: Text(l10n.notifications),
        actions: [
          // the label was long enough to squeeze the screen's own name into
          // "الإشعار..."; the action keeps its meaning in the tooltip
          IconButton(
            onPressed: () => _notificationsKey.currentState?.markAllRead(),
            tooltip: l10n.t('markAllRead'),
            icon: const Icon(Icons.done_all_rounded),
            iconSize: 20,
            visualDensity: VisualDensity.compact,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
      body: NotificationsList(key: _notificationsKey),
    );
  }
}

class NotificationsList extends ConsumerStatefulWidget {
  const NotificationsList({super.key});

  @override
  ConsumerState<NotificationsList> createState() => NotificationsListState();
}

class NotificationsListState extends ConsumerState<NotificationsList> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];
  final Set<String> _followingBack = <String>{};

  SupabaseClient? get _db {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _uid {
    try {
      return _db?.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _loading = true);
    _load();
  }

  Future<void> _load() async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final rows = await db
          .from('notifications')
          .select('*, actor:profiles!notifications_actor_id_fkey'
              '(username, display_name, avatar_path)')
          .eq('user_id', uid)
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(60);
      if (!mounted) return;
      setState(() {
        _rows = (rows as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> markAllRead() async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return;
    try {
      await db
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final row in _rows) {...row, 'is_read': true},
        ];
      });
    } catch (_) {
      // Nothing to undo: the rows stay unread and the dot stays.
    }
  }

  Future<void> _markRead(Map<String, dynamic> row) async {
    if (row['is_read'] == true) return;
    final db = _db;
    if (db == null) return;
    try {
      await db
          .from('notifications')
          .update({'is_read': true})
          .eq('id', row['id'] as String);
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final r in _rows)
            if (r['id'] == row['id']) {...r, 'is_read': true} else r,
        ];
      });
    } catch (_) {
      // Leave it unread rather than pretend it was read.
    }
  }

  Future<void> _followBack(String actorId) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return;
    setState(() => _followingBack.add(actorId));
    try {
      await db.from('follows').insert({
        'follower_id': uid,
        'following_id': actorId,
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'مقدرتش أتابعه', 'Could not follow')),
        ),
      );
    } finally {
      if (mounted) setState(() => _followingBack.remove(actorId));
    }
  }

  /// A notification opens the thing it is about, not a section that looks
  /// roughly like it. A follow has no entity, so the person is the
  /// destination; a reply carries the comment, so the comment is asked which
  /// post it sits on before the screen moves.
  Future<void> _open(Map<String, dynamic> row) async {
    _markRead(row);
    final entity = row['entity_id'] as String?;
    final type = row['entity_type'] as String?;
    final kind = row['kind'] as String?;
    final actor = row['actor_id'] as String?;

    if (kind == 'new_follower' && (actor ?? '').isNotEmpty) {
      context.push('/user/$actor');
      return;
    }
    if (entity == null) return;

    switch (type) {
      case 'post':
        context.push('/post/$entity');
      case 'comment':
        final postId = await _postOfComment(entity);
        if (!mounted) return;
        if (postId != null && postId.isNotEmpty) {
          context.push('/post/$postId');
        } else if ((actor ?? '').isNotEmpty) {
          context.push('/user/$actor');
        }
      case 'conversation':
        context.push('/conversation/$entity');
      case 'story':
        context.push('/provider');
      case 'project':
        if ((actor ?? '').isNotEmpty) context.push('/user/$actor');
      case 'circle':
        context.push('/client');
      case 'challenge':
        context.push('/challenges');
      default:
        break;
    }
  }

  /// The post a comment hangs on, or null when it hangs on a project.
  Future<String?> _postOfComment(String commentId) async {
    final db = _db;
    if (db == null) return null;
    try {
      final row = await db
          .from('comments')
          .select('post_id')
          .eq('id', commentId)
          .maybeSingle();
      return row?['post_id']?.toString();
    } catch (_) {
      return null;
    }
  }

  static const _groups = <String, (String, String)>{
    'follow': ('متابعات', 'Follows'),
    'engagement': ('تفاعل', 'Engagement'),
    'circles': ('الدواير', 'Circles'),
    'messages': ('رسائل', 'Messages'),
    'rewards': ('إنجازات', 'Rewards'),
    'system': ('من MuRex', 'From MuRex'),
  };

  String _groupOf(String? kind) {
    switch (kind) {
      case 'new_follower':
        return 'follow';
      case 'new_like':
      case 'new_comment':
      case 'new_reply':
      case 'story_interaction':
        return 'engagement';
      case 'circle_invitation':
      case 'circle_activity':
        return 'circles';
      case 'new_message':
        return 'messages';
      case 'achievement':
        return 'rewards';
      default:
        return 'system';
    }
  }

  static const _icons = <String, IconData>{
    'new_follower': Icons.person_add_alt_rounded,
    'new_like': Icons.favorite_rounded,
    'new_comment': Icons.mode_comment_rounded,
    'new_reply': Icons.reply_rounded,
    'circle_invitation': Icons.group_add_rounded,
    'circle_activity': Icons.groups_rounded,
    'new_message': Icons.chat_bubble_rounded,
    'story_interaction': Icons.auto_awesome_rounded,
    'achievement': Icons.emoji_events_rounded,
    'system': Icons.info_outline_rounded,
  };

  static const _actions = <String, (String, String)>{
    'new_follower': ('بدأ يتابعك', 'started following you'),
    'new_like': ('عمل لايك على شغلك', 'liked your work'),
    'new_comment': ('علّق على بوستك', 'commented on your post'),
    'new_reply': ('رد عليك', 'replied to you'),
    'circle_invitation': ('دعاك لدائرة', 'invited you to a circle'),
    'circle_activity': ('نشر في دائرة انت فيها', 'posted in your circle'),
    'new_message': ('بعتلك رسالة', 'sent you a message'),
    'story_interaction': ('شاف الستوري بتاعتك', 'viewed your story'),
    'achievement': ('شارة جديدة في سجلك', 'a new badge on your record'),
    'system': ('من فريق MuRex', 'from the MuRex team'),
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_loading) return const LoadingSkeleton();
    if (_rows.isEmpty) {
      return EmptyState(
        icon: Icons.notifications_none_rounded,
        title: AppLocalizations.of(context).t('noNotifications'),
        subtitle: AppLocalizations.of(context).t('noNotificationsDesc'),
      );
    }

    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in _rows) {
      grouped.putIfAbsent(_groupOf(row['kind'] as String?), () => []).add(row);
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        for (final entry in _groups.entries)
          if (grouped.containsKey(entry.key)) ...[
            SectionHead(
              tr(context, entry.value.$1, entry.value.$2),
              trailing: Text(
                '${grouped[entry.key]!.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < grouped[entry.key]!.length; i++) ...[
                      if (i > 0) const Hairline(indent: 60),
                      _NotificationRow(
                        row: grouped[entry.key]![i],
                        icon: _icons[(grouped[entry.key]![i]['kind'] as String?) ??
                                'system'] ??
                            Icons.info_outline_rounded,
                        action: _actions[
                                (grouped[entry.key]![i]['kind'] as String?) ??
                                    'system'] ??
                            _actions['system']!,
                        onTap: () => _open(grouped[entry.key]![i]),
                        onFollowBack: () => _followBack(
                          (grouped[entry.key]![i]['actor_id'] as String?) ?? '',
                        ),
                        followingBusy: _followingBack.contains(
                          grouped[entry.key]![i]['actor_id'],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.row,
    required this.icon,
    required this.action,
    required this.onTap,
    required this.onFollowBack,
    required this.followingBusy,
  });

  final Map<String, dynamic> row;
  final IconData icon;
  final (String, String) action;
  final VoidCallback onTap;
  final VoidCallback onFollowBack;
  final bool followingBusy;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final actor = row['actor'];
    final name = actor is Map
        ? ((actor['display_name'] as String?) ??
            (actor['username'] as String?) ??
            '')
        : '';
    final unread = row['is_read'] != true;
    final kind = row['kind'] as String?;
    final createdAt = DateTime.tryParse((row['created_at'] as String?) ?? '');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: unread
                    ? cs.primary.withValues(alpha: 0.12)
                    : cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 16,
                color: unread ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: cs.onSurface,
                        fontFamily: DefaultTextStyle.of(context)
                            .style
                            .fontFamily,
                      ),
                      children: [
                        if (name.isNotEmpty)
                          TextSpan(
                            text: name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        if (name.isNotEmpty) const TextSpan(text: ' '),
                        TextSpan(text: tr(context, action.$1, action.$2)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (createdAt != null)
                        Text(
                          _relative(context, createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      if (unread) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: cs.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (kind == 'new_follower')
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: _MiniAction(
                  label: tr(context, 'متابعة', 'Follow'),
                  busy: followingBusy,
                  onTap: onFollowBack,
                ),
              )
            else if (kind == 'new_message')
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: _MiniAction(
                  label: tr(context, 'رد', 'Reply'),
                  busy: false,
                  onTap: onTap,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _relative(BuildContext context, DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return tr(context, 'دلوقتي', 'now');
    if (diff.inMinutes < 60) {
      return tr(context, 'من ${diff.inMinutes} دقيقة',
          '${diff.inMinutes}m ago');
    }
    if (diff.inHours < 24) {
      return tr(context, 'من ${diff.inHours} ساعة', '${diff.inHours}h ago');
    }
    if (diff.inDays < 7) {
      return tr(context, 'من ${diff.inDays} يوم', '${diff.inDays}d ago');
    }
    final weeks = diff.inDays ~/ 7;
    return tr(context, 'من $weeks أسابيع', '${weeks}w ago');
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.label,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: busy
            ? SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                ),
              )
            : Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
      ),
    );
  }
}
