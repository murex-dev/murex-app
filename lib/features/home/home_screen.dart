import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_router.dart';
import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/state/feed_refresh.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../shared/widgets/stories_bar.dart';

/// Home feed (spec §10): stories strip on top, then real posts from
/// Supabase, newest first. No fake data — empty/error states are honest.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Future<List<Map<String, dynamic>>>? _postsFuture;
  List<Map<String, dynamic>> _stories = [];
  final Set<String> _likedIds = {};
  final Set<String> _followingIds = {};

  @override
  void initState() {
    super.initState();
    _reload();
    _loadStories();
    _loadFollowing();
    feedRefresh.addListener(_reload);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showConfirmation());
  }

  /// An email-confirmation link opened the app: say so once, clearly.
  void _showConfirmation() {
    if (!mounted) return;
    final notifier = ref.read(routerNotifierProvider);
    if (!notifier.emailJustConfirmed) return;
    notifier.acknowledgeEmailConfirmed();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).t('emailConfirmedNow')),
      ),
    );
  }

  @override
  void dispose() {
    feedRefresh.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    setState(() {
      _postsFuture = _loadPosts();
    });
  }

  Future<List<Map<String, dynamic>>> _loadPosts() async {
    final rows = await SupabaseService.client
        .from('posts')
        .select('*, profiles!posts_author_id_fkey(display_name, username, avatar_path), '
            'post_likes(profiles!post_likes_user_id_fkey(display_name, username, avatar_path))')
        .order('created_at', ascending: false)
        .limit(AppConstants.feedPageSize);
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  Future<void> _loadStories() async {
    try {
      final rows = await SupabaseService.client
          .from('stories')
          .select('*, profiles!stories_author_id_fkey(display_name, username, avatar_path)')
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _stories = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      });
    } catch (_) {
      // Stories failing must not break the feed.
      if (mounted) setState(() => _stories = []);
    }
  }

  Future<void> _loadFollowing() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    try {
      final rows = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId);
      if (!mounted) return;
      setState(() {
        _followingIds
          ..clear()
          ..addAll((rows as List)
              .map((r) => (r as Map)['following_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty));
      });
    } catch (_) {
      // Follow state failing must not break the feed.
    }
  }

  Future<void> _toggleFollow(Map<String, dynamic> post) async {
    final authorId = post['author_id']?.toString();
    final userId = AuthService().currentUser?.id;
    if (authorId == null || userId == null || authorId == userId) return;
    final following = _followingIds.contains(authorId);
    setState(() {
      if (following) {
        _followingIds.remove(authorId);
      } else {
        _followingIds.add(authorId);
      }
    });
    try {
      if (following) {
        await SupabaseService.client
            .from('follows')
            .delete()
            .eq('follower_id', userId)
            .eq('following_id', authorId);
      } else {
        await SupabaseService.client.from('follows').insert({
          'follower_id': userId,
          'following_id': authorId,
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (following) {
          _followingIds.add(authorId);
        } else {
          _followingIds.remove(authorId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('backendNotReady')),
        ),
      );
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final postId = post['id']?.toString();
    final userId = AuthService().currentUser?.id;
    if (postId == null || userId == null) return;
    final liked = _likedIds.contains(postId);
    setState(() {
      if (liked) {
        _likedIds.remove(postId);
      } else {
        _likedIds.add(postId);
      }
    });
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
      setState(() {
        if (liked) {
          _likedIds.add(postId);
        } else {
          _likedIds.remove(postId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('backendNotReady')),
        ),
      );
    }
  }

  int _count(Map<String, dynamic> post, String key) {
    final value = post[key];
    if (value is int) return value;
    if (value is List) return value.length;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _postsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton();
        }
        if (snapshot.hasError) {
          return EmptyState(
            icon: Icons.cloud_off_outlined,
            title: l10n.feedErrorTitle,
            subtitle: l10n.feedErrorDesc,
            actionLabel: l10n.retry,
            onAction: _reload,
          );
        }
        final posts = snapshot.data ?? [];
        if (posts.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _loadStories();
            },
            child: ListView(
              children: [
                StoriesBar(
                  stories: _stories,
                  onAddStory: () => context.push('/stories/create'),
                  onViewStory: (id) => context.push('/stories/view/$id'),
                ),
                EmptyState(
                  icon: Icons.article_outlined,
                  title: l10n.noPostsYet,
                  subtitle: l10n.noPostsYetDesc,
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _loadStories();
          },
          child: ListView.separated(
            itemCount: posts.length + 1,
            separatorBuilder: (context, index) => const SizedBox.shrink(),
            itemBuilder: (context, index) {
              if (index == 0) {
                return StoriesBar(
                  stories: _stories,
                  onAddStory: () => context.push('/stories/create'),
                  onViewStory: (id) => context.push('/stories/view/$id'),
                );
              }
              final post = posts[index - 1];
              final postId = post['id']?.toString() ?? '';
              final liked = _likedIds.contains(postId);
              final authorId = post['author_id']?.toString() ?? '';
              final myId = AuthService().currentUser?.id ?? '';
              final isOwn = authorId.isNotEmpty && authorId == myId;
              final likers = <Map<String, dynamic>>[];
              final rawLikes = post['post_likes'];
              if (rawLikes is List) {
                for (final row in rawLikes) {
                  if (row is Map && row['profiles'] is Map) {
                    likers.add(Map<String, dynamic>.from(row['profiles'] as Map));
                  }
                }
              }
              return PostCard(
                post: post,
                isLiked: liked,
                likedBy: likers,
                showFollow: !isOwn && authorId.isNotEmpty,
                isFollowing: _followingIds.contains(authorId),
                onFollow: () => _toggleFollow(post),
                likeCount: _count(post, 'like_count') + (liked ? 1 : 0),
                commentCount: _count(post, 'comment_count'),
                onTap: () {
                  if (postId.isNotEmpty) context.push('/post/$postId');
                },
                onLike: () => _toggleLike(post),
                onComment: () {
                  if (postId.isNotEmpty) context.push('/post/$postId');
                },
              );
            },
          ),
        );
      },
    );
  }
}
