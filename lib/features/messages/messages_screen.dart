import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/shimmer.dart';

/// Messages inbox (spec §18): my conversations, with the other member's
/// name and the latest message preview. Empty when there are none.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The shell owns the top bar, so the page carries its own name instead of
    // stacking a second header under the app's.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text(
            AppLocalizations.of(context).messages,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        const Expanded(child: MessagesList()),
      ],
    );
  }
}

/// The inbox itself, without a Scaffold, so the messages tab inside
/// notifications shows the same list instead of a second copy of it.
class MessagesList extends ConsumerStatefulWidget {
  const MessagesList({super.key});

  @override
  ConsumerState<MessagesList> createState() => MessagesListState();
}

class MessagesListState extends ConsumerState<MessagesList> {
  Future<List<Map<String, dynamic>>>? _conversationsFuture;
  final Map<String, String> _previews = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _conversationsFuture = _loadConversations();
    });
  }

  Future<List<Map<String, dynamic>>> _loadConversations() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('conversations')
          .select(
            '*, conversation_members(user_id, profiles!conversation_members_user_id_fkey(display_name, username, avatar_path))',
          )
          .order('created_at', ascending: false);
      final conversations = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .where((conv) {
        final members = conv['conversation_members'];
        if (members is! List) return false;
        return members.any(
          (m) => m is Map && m['user_id']?.toString() == userId,
        );
      }).toList();
      for (final conv in conversations) {
        final id = conv['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        try {
          final last = await SupabaseService.client
              .from('messages')
              .select('body')
              .eq('conversation_id', id)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();
          if (last != null && mounted) {
            setState(() {
              _previews[id] = (last['body'] as String?) ?? '';
            });
          }
        } catch (_) {
          // No preview — the row still shows the other member's name.
        }
      }
      return conversations;
    } catch (_) {
      return [];
    }
  }

  Map<String, dynamic> _otherMember(
    Map<String, dynamic> conversation,
    String myId,
  ) {
    final members = conversation['conversation_members'];
    if (members is List) {
      for (final member in members) {
        if (member is Map && member['user_id']?.toString() != myId) {
          final profile = member['profiles'];
          if (profile is Map) return Map<String, dynamic>.from(profile);
          return <String, dynamic>{};
        }
      }
    }
    return <String, dynamic>{};
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final myId = AuthService().currentUser?.id ?? '';

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _conversationsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton();
        }
        final conversations = snapshot.data ?? [];
        if (conversations.isEmpty) {
          return EmptyState(
            icon: Icons.chat_bubble_outline,
            title: l10n.t('noMessagesYet'),
            subtitle: l10n.t('noMessagesYetDesc'),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            itemCount: conversations.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final conv = conversations[index];
              final id = conv['id']?.toString() ?? '';
              final other = _otherMember(conv, myId);
              final displayName =
                  (other['display_name'] as String?)?.trim() ?? '';
              final username = (other['username'] as String?)?.trim() ?? '';
              final avatarUrl =
                  (avatarPublicUrl(other['avatar_path'] as String?))?.trim() ??
                      '';
              final preview = _previews[id] ?? '';
              return ListTile(
                leading: GradientRing(
                  size: 48,
                  thickness: 2,
                  child: CircleAvatar(
                    backgroundColor: theme.colorScheme.secondaryContainer,
                    backgroundImage: avatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(avatarUrl)
                        : null,
                    child: avatarUrl.isEmpty
                        ? Text(
                            displayName.isNotEmpty
                                ? displayName[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          )
                        : null,
                  ),
                ),
                title: Text(
                  displayName.isNotEmpty ? displayName : username,
                ),
                subtitle: preview.isNotEmpty
                    ? Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                onTap: () {
                  if (id.isNotEmpty) context.push('/conversation/$id');
                },
              );
            },
          ),
        );
      },
    );
  }
}
