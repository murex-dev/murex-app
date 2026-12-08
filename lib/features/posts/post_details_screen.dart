import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/shimmer.dart';

/// Post details: the post on top, its real comments below, and a
/// comment input that inserts into the `comments` table.
class PostDetailsScreen extends ConsumerStatefulWidget {
  const PostDetailsScreen({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<PostDetailsScreen> createState() => _PostDetailsScreenState();
}

class _PostDetailsScreenState extends ConsumerState<PostDetailsScreen> {
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  bool _liked = false;
  Future<Map<String, dynamic>?>? _postFuture;
  Future<List<Map<String, dynamic>>>? _commentsFuture;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _postFuture = _loadPost();
      _commentsFuture = _loadComments();
    });
  }

  Future<Map<String, dynamic>?> _loadPost() async {
    try {
      final row = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .eq('id', widget.postId)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row as Map);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _loadComments() async {
    try {
      final rows = await SupabaseService.client
          .from('comments')
          .select(
              '*, profiles!comments_author_id_fkey(display_name, username, avatar_path)')
          .eq('post_id', widget.postId)
          .order('created_at', ascending: true);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  String _formatDate(dynamic raw) {
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw);
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _sendComment() async {
    final body = _commentController.text.trim();
    final userId = AuthService().currentUser?.id;
    if (body.isEmpty || userId == null || _sending) return;
    setState(() => _sending = true);
    try {
      await SupabaseService.client.from('comments').insert({
        'post_id': widget.postId,
        'author_id': userId,
        'body': body,
      });
      _commentController.clear();
      if (mounted) {
        setState(() => _commentsFuture = _loadComments());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('backendNotReady')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final postId = post['id']?.toString();
    final userId = AuthService().currentUser?.id;
    if (postId == null || userId == null) return;
    final liked = _liked;
    setState(() => _liked = !liked);
    try {
      if (liked) {
        await SupabaseService.client
            .from('post_likes')
            .delete()
            .eq('post_id', postId)
            .eq('user_id', userId);
      } else {
        await SupabaseService.client.from('post_likes').insert({
          'post_id': postId,
          'user_id': userId,
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _liked = liked);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context).t('backendNotReady'))),
      );
    }
  }

  void _openActions(Map<String, dynamic> post) {
    final l10n = AppLocalizations.of(context);
    final postId = post['id']?.toString() ?? '';
    final isOwn =
        post['author_id']?.toString() == AuthService().currentUser?.id;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text(l10n.t('copyLink')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Clipboard.setData(ClipboardData(text: 'murex://post/$postId'));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.t('linkCopied'))),
                );
              },
            ),
            if (isOwn)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFDC2626)),
                title: Text(l10n.t('deletePost'),
                    style: const TextStyle(color: Color(0xFFDC2626))),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  try {
                    await SupabaseService.client.from('posts').update({
                      'deleted_at': DateTime.now().toUtc().toIso8601String()
                    }).eq('id', postId);
                    if (mounted) context.pop();
                  } catch (_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.t('backendNotReady'))));
                    }
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('post'))),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _postFuture,
        builder: (context, postSnapshot) {
          if (postSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final post = postSnapshot.data;
          if (post == null) {
            return EmptyState(
              icon: Icons.article_outlined,
              title: l10n.noPostsYet,
              subtitle: l10n.noPostsYetDesc,
              actionLabel: l10n.retry,
              onAction: _reload,
            );
          }
          return Column(
            children: [
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _commentsFuture,
                  builder: (context, commentsSnapshot) {
                    final comments = commentsSnapshot.data ?? [];
                    return ListView(
                      children: [
                        PostCard(
                          post: post,
                          isLiked: _liked,
                          likeCount:
                              ((post['like_count'] as num?)?.toInt() ?? 0) +
                                  (_liked ? 1 : 0),
                          commentCount:
                              (post['comment_count'] as num?)?.toInt() ?? 0,
                          onLike: () => _toggleLike(post),
                          onComment: () => _commentFocus.requestFocus(),
                          onAuthorTap: (post['author_id']?.toString() ?? '')
                                  .isEmpty
                              ? null
                              : () =>
                                  context.push('/user/${post['author_id']}'),
                          onMore: () => _openActions(post),
                        ),
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: Text(
                            l10n.comment,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (commentsSnapshot.connectionState ==
                            ConnectionState.waiting)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (comments.isEmpty)
                          EmptyState(
                            icon: Icons.chat_bubble_outline,
                            title: l10n.t('noCommentsYet'),
                          )
                        else
                          ...comments.map((comment) {
                            final profile = comment['profiles'];
                            final profileMap = profile is Map
                                ? Map<String, dynamic>.from(profile)
                                : <String, dynamic>{};
                            final name = (profileMap['display_name'] as String?)
                                    ?.trim() ??
                                (profileMap['username'] as String?)?.trim() ??
                                '';
                            final avatarUrl = (avatarPublicUrl(
                                        profileMap['avatar_path'] as String?))
                                    ?.trim() ??
                                '';
                            return ListTile(
                              leading: GradientRing(
                                size: 48,
                                thickness: 2,
                                child: CircleAvatar(
                                  backgroundColor:
                                      theme.colorScheme.secondaryContainer,
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? CachedNetworkImageProvider(avatarUrl)
                                      : null,
                                  child: avatarUrl.isEmpty
                                      ? Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : '?',
                                          style: TextStyle(
                                            color: theme.colorScheme
                                                .onSecondaryContainer,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              title: Text(
                                name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (comment['body'] as String?) ?? '',
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDate(comment['created_at']),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: theme.dividerColor),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          decoration: InputDecoration(
                            hintText: l10n.t('writeComment'),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendComment(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: _sending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send),
                        onPressed: _sending ? null : _sendComment,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
