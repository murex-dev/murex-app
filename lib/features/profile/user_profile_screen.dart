import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/shimmer.dart';
import '../../shared/widgets/gradient_button.dart';

/// Another developer's profile (spec §16): real profile row + their
/// real posts, with a working Follow toggle and a Message button.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  Future<Map<String, dynamic>?>? _profileFuture;
  Future<List<Map<String, dynamic>>>? _postsFuture;
  bool _isFollowing = false;
  bool _followBusy = false;
  int? _followersCount;
  int? _followingCount;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _profileFuture = _loadProfile();
      _postsFuture = _loadPosts();
    });
    _loadFollowState();
    _loadCounts();
  }

  /// The two counters on the profile. They are re-read after a follow or an
  /// unfollow, so the number moves the moment the button does.
  Future<void> _loadCounts() async {
    try {
      final rows = await SupabaseService.client
          .from('follows')
          .select('follower_id, following_id')
          .or('following_id.eq.${widget.userId},follower_id.eq.${widget.userId}');
      if (!mounted) return;
      var followers = 0;
      var following = 0;
      for (final row in (rows as List)) {
        final map = Map<String, dynamic>.from(row as Map);
        if (map['following_id']?.toString() == widget.userId) followers++;
        if (map['follower_id']?.toString() == widget.userId) following++;
      }
      setState(() {
        _followersCount = followers;
        _followingCount = following;
      });
    } catch (_) {
      // counters stay empty rather than showing a wrong number
    }
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    try {
      final row = await SupabaseService.client
          .from('profiles')
          .select()
          .eq('id', widget.userId)
          .maybeSingle();
      if (row != null) return Map<String, dynamic>.from(row as Map);
      // a private profile has no readable row for a stranger: show its card
      // (name, username, photo) instead of an empty screen
      final card = await SupabaseService.client
          .from('profile_cards')
          .select()
          .eq('id', widget.userId)
          .maybeSingle();
      if (card == null) return null;
      return Map<String, dynamic>.from(card as Map);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _loadPosts() async {
    try {
      final rows = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .eq('author_id', widget.userId)
          .order('created_at', ascending: false)
          .limit(AppConstants.feedPageSize);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _loadFollowState() async {
    final me = AuthService().currentUser?.id;
    if (me == null) return;
    try {
      final row = await SupabaseService.client
          .from('follows')
          .select('id')
          .eq('follower_id', me)
          .eq('following_id', widget.userId)
          .maybeSingle();
      if (mounted) setState(() => _isFollowing = row != null);
    } catch (_) {
      // Follow state unknown — leave the button in "Follow".
    }
  }

  bool _messageBusy = false;

  /// A direct chat is a conversation row, so it has to be created (or
  /// reopened) before the chat screen can open. The server also decides
  /// whether this user is allowed to message the other one.
  Future<void> _openConversation() async {
    final me = AuthService().currentUser?.id;
    if (me == null) return;
    setState(() => _messageBusy = true);
    try {
      final id = await SupabaseService.client.rpc(
        'create_direct_conversation',
        params: {'p_other': widget.userId},
      );
      if (!mounted) return;
      final conversationId = id?.toString() ?? '';
      if (conversationId.isNotEmpty) {
        context.push('/conversation/$conversationId');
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
      if (mounted) setState(() => _messageBusy = false);
    }
  }

  Future<void> _toggleFollow() async {
    final me = AuthService().currentUser?.id;
    if (me == null || _followBusy) return;
    setState(() => _followBusy = true);
    final wasFollowing = _isFollowing;
    try {
      if (wasFollowing) {
        await SupabaseService.client
            .from('follows')
            .delete()
            .eq('follower_id', me)
            .eq('following_id', widget.userId);
      } else {
        await SupabaseService.client.from('follows').insert({
          'follower_id': me,
          'following_id': widget.userId,
        });
      }
      if (mounted) setState(() => _isFollowing = !wasFollowing);
      await _loadCounts();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('backendNotReady')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final profile = snapshot.data;
          if (profile == null) {
            return EmptyState(
              icon: Icons.person_off_outlined,
              title: l10n.t('noResultsFound'),
              actionLabel: l10n.retry,
              onAction: _reload,
            );
          }
          final displayName =
              (profile['display_name'] as String?)?.trim() ?? '';
          final username = (profile['username'] as String?)?.trim() ?? '';
          final bio = (profile['bio'] as String?)?.trim() ?? '';
          final avatarUrl =
              (avatarPublicUrl(profile['avatar_path'] as String?))?.trim() ??
                  '';

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _postsFuture,
            builder: (context, postsSnapshot) {
              final posts = postsSnapshot.data ?? [];
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      GradientRing(
                        size: 82,
                        thickness: 2,
                        child: CircleAvatar(
                          radius: 36,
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
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (displayName.isNotEmpty)
                              Text(
                                displayName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            if (username.isNotEmpty)
                              Text(
                                '@$username',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(bio, style: theme.textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _ProfileStat(
                        value: _followersCount,
                        label: l10n.followers,
                      ),
                      const SizedBox(width: 24),
                      _ProfileStat(
                        value: _followingCount,
                        label: l10n.t('followingCount'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: GradientButton(
                          onPressed: _followBusy ? null : _toggleFollow,
                          busy: _followBusy,
                          height: 44,
                          child: Text(
                            _isFollowing ? l10n.following : l10n.follow,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _messageBusy ? null : _openConversation,
                          child: Text(l10n.message),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.posts,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (postsSnapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (posts.isEmpty)
                    EmptyState(
                      icon: Icons.article_outlined,
                      title: l10n.noPostsYet,
                      subtitle: l10n.noPostsYetDesc,
                    )
                  else
                    ...posts.map(
                      (post) => PostCard(
                        post: post,
                        onTap: () {
                          final id = post['id']?.toString() ?? '';
                          if (id.isNotEmpty) context.push('/post/$id');
                        },
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// One number with its label under it (followers / following).
class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});

  final int? value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value == null ? '–' : '$value',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
