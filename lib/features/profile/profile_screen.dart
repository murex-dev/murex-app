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

/// My profile (spec §16): real profile row + my real posts, real
/// follower/following counts. Projects / Timeline / Achievements tabs
/// show honest empty states until their backends land.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<Map<String, dynamic>?>? _profileFuture;
  Future<List<Map<String, dynamic>>>? _postsFuture;
  Future<int>? _followersFuture;
  Future<int>? _followingFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final userId = AuthService().currentUser?.id;
    setState(() {
      _profileFuture = AuthService().fetchMyProfile();
      _postsFuture = _loadMyPosts(userId);
      _followersFuture = _countFollows('following_id', userId);
      _followingFuture = _countFollows('follower_id', userId);
    });
  }

  Future<List<Map<String, dynamic>>> _loadMyPosts(String? userId) async {
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .eq('author_id', userId)
          .order('created_at', ascending: false)
          .limit(AppConstants.feedPageSize);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> _countFollows(String column, String? userId) async {
    if (userId == null) return 0;
    try {
      final rows = await SupabaseService.client
          .from('follows')
          .select('id')
          .eq(column, userId);
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  Widget _stat(String label, Future<int> future, int fallback) {
    return FutureBuilder<int>(
      future: future,
      builder: (context, snapshot) {
        final value = snapshot.data ?? fallback;
        return Column(
          children: [
            Text(
              '$value',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profile),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settings,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, profileSnapshot) {
          if (profileSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final profile = profileSnapshot.data ?? <String, dynamic>{};
          final displayName =
              (profile['display_name'] as String?)?.trim() ?? '';
          final username = (profile['username'] as String?)?.trim() ?? '';
          final bio = (profile['bio'] as String?)?.trim() ?? '';
          final avatarUrl =
              (avatarPublicUrl(profile['avatar_path'] as String?))?.trim() ??
                  '';

          return DefaultTabController(
            length: 4,
            child: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GradientRing(
                                size: 82,
                                thickness: 2,
                                child: CircleAvatar(
                                  radius: 36,
                                  backgroundColor:
                                      theme.colorScheme.secondaryContainer,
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
                                            color: theme.colorScheme
                                                .onSecondaryContainer,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child:
                                    FutureBuilder<List<Map<String, dynamic>>>(
                                  future: _postsFuture,
                                  builder: (context, postsSnapshot) {
                                    final postsCount =
                                        postsSnapshot.data?.length ?? 0;
                                    return Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _stat(
                                          l10n.posts,
                                          Future.value(postsCount),
                                          postsCount,
                                        ),
                                        _stat(
                                          l10n.followers,
                                          _followersFuture ?? Future.value(0),
                                          0,
                                        ),
                                        _stat(
                                          l10n.t('followingCount'),
                                          _followingFuture ?? Future.value(0),
                                          0,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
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
                          if (bio.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(bio, style: theme.textTheme.bodyMedium),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () =>
                                  context.push('/complete-profile'),
                              child: Text(l10n.editProfile),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabBarHeader(
                      TabBar(
                        tabs: [
                          Tab(text: l10n.posts),
                          Tab(text: l10n.projects),
                          Tab(text: l10n.timeline),
                          Tab(text: l10n.achievements),
                        ],
                      ),
                    ),
                  ),
                ];
              },
              body: TabBarView(
                children: [
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _postsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const LoadingSkeleton();
                      }
                      final posts = snapshot.data ?? [];
                      if (posts.isEmpty) {
                        return EmptyState(
                          icon: Icons.article_outlined,
                          title: l10n.noPostsYet,
                          subtitle: l10n.noPostsYetDesc,
                        );
                      }
                      return ListView.separated(
                        itemCount: posts.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final post = posts[index];
                          final postId = post['id']?.toString() ?? '';
                          return PostCard(
                            post: post,
                            onTap: () {
                              if (postId.isNotEmpty) {
                                context.push('/post/$postId');
                              }
                            },
                          );
                        },
                      );
                    },
                  ),
                  EmptyState(
                    icon: Icons.folder_outlined,
                    title: l10n.t('noProjectsYet'),
                  ),
                  EmptyState(
                    icon: Icons.timeline_outlined,
                    title: l10n.t('noResultsYet'),
                  ),
                  EmptyState(
                    icon: Icons.emoji_events_outlined,
                    title: l10n.t('noAchievementsYet'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TabBarHeader extends SliverPersistentHeaderDelegate {
  _TabBarHeader(this.tabBar);

  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_TabBarHeader oldDelegate) => false;
}
