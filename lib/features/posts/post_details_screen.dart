import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/comment_row.dart';
import '../../core/theme/app_theme.dart';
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
  String? _replyToId;
  String _replyToName = '';
  final Set<String> _likedComments = {};
  Future<Map<String, dynamic>?>? _streakFuture;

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
      _streakFuture = _loadStreak();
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

  Future<Map<String, dynamic>?> _loadStreak() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return null;
    try {
      final row = await SupabaseService.client
          .from('streaks')
          .select()
          .eq('user_id', userId)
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
        if (_replyToId != null) 'parent_comment_id': _replyToId,
      });
      _commentController.clear();
      if (mounted) {
        setState(() {
          _replyToId = null;
          _replyToName = '';
          _commentsFuture = _loadComments();
        });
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

    return Scaffold(
      appBar: AppBar(),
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
                    return Container(
                      color: const Color(0xFFFBFCFE),
                      child: ListView(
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
                        FutureBuilder<Map<String, dynamic>?>(
                          future: _streakFuture,
                          builder: (context, streakSnapshot) {
                            final streak = streakSnapshot.data ?? const {};
                            return _CommentsHero(
                              count: comments.length,
                              current: (streak['current_streak'] as num?)
                                      ?.toInt() ??
                                  0,
                              best: (streak['best_streak'] as num?)?.toInt() ?? 0,
                              l10n: l10n,
                            );
                          },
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
                        else ...[
                          ..._buildThread(comments, l10n),
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 26),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 22,
                                  height: 2,
                                  color: const Color(0xFFD7DCEA),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.t('endOfComments'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6E7891),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 22,
                                  height: 2,
                                  color: const Color(0xFFD7DCEA),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFEEF1F8))),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_replyToId != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(Icons.reply_rounded,
                                  size: 14, color: AppColors.brandViolet),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.t('replyingTo').replaceAll(
                                      '%s',
                                      _replyToName.isEmpty
                                          ? l10n.comment
                                          : _replyToName),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.brandViolet,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(() {
                                  _replyToId = null;
                                  _replyToName = '';
                                }),
                                child: const Icon(Icons.close,
                                    size: 15, color: Color(0xFF8A93A8)),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          GradientRing(
                            size: 30,
                            thickness: 1.5,
                            spin: false,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: AppColors.lightTint,
                              child: const Icon(
                                Icons.person_outline,
                                size: 15,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.lightTint,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                    color: AppColors.lightTintBorder),
                              ),
                              child: TextField(
                                controller: _commentController,
                                focusNode: _commentFocus,
                                style: const TextStyle(fontSize: 13),
                                textInputAction: TextInputAction.send,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                  hintText: l10n.t('writeComment'),
                                  hintStyle: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF9AA3B7),
                                  ),
                                ),
                                onSubmitted: (_) => _sendComment(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _sending ? null : _sendComment,
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                gradient: AppColors.brandGradient,
                                shape: BoxShape.circle,
                              ),
                              child: _sending
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.send_rounded,
                                      size: 17, color: Colors.white),
                            ),
                          ),
                        ],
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

  String _nameOf(Map<String, dynamic> comment) {
    final profile = comment['profiles'];
    final map = profile is Map
        ? Map<String, dynamic>.from(profile)
        : <String, dynamic>{};
    return (map['display_name'] as String?)?.trim() ??
        (map['username'] as String?)?.trim() ??
        '';
  }

  String? _avatarOf(Map<String, dynamic> comment) {
    final profile = comment['profiles'];
    final map = profile is Map
        ? Map<String, dynamic>.from(profile)
        : <String, dynamic>{};
    return avatarPublicUrl(map['avatar_path'] as String?);
  }

  void _startReply(Map<String, dynamic> comment) {
    setState(() {
      _replyToId = comment['id']?.toString();
      _replyToName = _nameOf(comment);
    });
    _commentFocus.requestFocus();
  }

  Future<void> _toggleCommentLike(Map<String, dynamic> comment) async {
    final id = comment['id']?.toString();
    final userId = AuthService().currentUser?.id;
    if (id == null || userId == null) return;
    final liked = _likedComments.contains(id);
    setState(() {
      if (liked) {
        _likedComments.remove(id);
      } else {
        _likedComments.add(id);
      }
    });
    try {
      if (liked) {
        await SupabaseService.client
            .from('comment_likes')
            .delete()
            .eq('comment_id', id)
            .eq('user_id', userId);
      } else {
        await SupabaseService.client
            .from('comment_likes')
            .insert({'comment_id': id, 'user_id': userId});
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (liked) {
          _likedComments.add(id);
        } else {
          _likedComments.remove(id);
        }
      });
    }
  }

  /// Roots with their replies nested under them. A reply whose parent is not
  /// in this page's list is shown as a root so nothing disappears.
  List<Widget> _buildThread(
    List<Map<String, dynamic>> comments,
    AppLocalizations l10n,
  ) {
    final ids = comments.map((c) => c['id'].toString()).toSet();
    final roots = <Map<String, dynamic>>[];
    final replies = <String, List<Map<String, dynamic>>>{};
    for (final comment in comments) {
      final parent = comment['parent_comment_id']?.toString() ?? '';
      if (parent.isEmpty || !ids.contains(parent)) {
        roots.add(comment);
      } else {
        replies.putIfAbsent(parent, () => []).add(comment);
      }
    }
    final out = <Widget>[];
    for (final root in roots) {
      final rootId = root['id'].toString();
      final rootReplies = replies[rootId] ?? const <Map<String, dynamic>>[];
      out.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: CommentRow(
            name: _nameOf(root),
            avatarUrl: _avatarOf(root),
            body: (root['body'] as String?) ?? '',
            timeLabel: _formatDate(root['created_at']),
            onReply: () => _startReply(root),
            onLike: () => _toggleCommentLike(root),
            likeCount: (root['like_count'] as num?)?.toInt() ?? 0,
            liked: _likedComments.contains(rootId),
          ),
        ),
      );
      if (rootReplies.isNotEmpty) {
        out.add(
          Padding(
            padding: const EdgeInsetsDirectional.only(
                start: 62, end: 16, top: 2),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 10, 6),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: BorderDirectional(
                  start: BorderSide(color: AppColors.brandViolet, width: 3),
                ),
                borderRadius: BorderRadiusDirectional.horizontal(
                  start: Radius.zero,
                  end: Radius.circular(14),
                ),
              ),
              child: Column(
                children: [
                  for (final reply in rootReplies)
                    CommentRow(
                      name: _nameOf(reply),
                      avatarUrl: _avatarOf(reply),
                      body: (reply['body'] as String?) ?? '',
                      timeLabel: _formatDate(reply['created_at']),
                      replyToName: _nameOf(root),
                      isReply: true,
                      onReply: () => _startReply(reply),
                      onLike: () => _toggleCommentLike(reply),
                      likeCount: (reply['like_count'] as num?)?.toInt() ?? 0,
                      liked: _likedComments.contains(reply['id'].toString()),
                    ),
                ],
              ),
            ),
          ),
        );
      }
    }
    return out;
  }
}

/// The comments header carries the app's own idea: the day's streak and a
/// filled count pill, so this reads as MuRex and not a generic thread.
class _CommentsHero extends StatelessWidget {
  const _CommentsHero({
    required this.count,
    required this.current,
    required this.best,
    required this.l10n,
  });

  final int count;
  final int current;
  final int best;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandViolet.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$current',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  l10n.t('days'),
                  style: const TextStyle(color: Colors.white, fontSize: 9),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('commentsToday'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.t('streakBest').replaceAll('%s', '$best'),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.forum_rounded,
                    size: 14, color: AppColors.brandBlue),
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
