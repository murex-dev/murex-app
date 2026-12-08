import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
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

/// Explore (spec §17): search users + posts, plus suggested developers
/// and trending posts by default. All results are real backend rows.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchController = TextEditingController();
  Future<List<Map<String, dynamic>>>? _suggestedFuture;
  Future<List<Map<String, dynamic>>>? _trendingFuture;
  List<Map<String, dynamic>>? _searchUsers;
  List<Map<String, dynamic>>? _searchPosts;
  bool _searching = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _suggestedFuture = _loadSuggested();
    _trendingFuture = _loadTrending();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadSuggested() async {
    try {
      // profile_cards is the public face of every profile: it is the only
      // thing a private account exposes, so people can still find and follow
      final me = AuthService().currentUser?.id;
      final rows =
          await SupabaseService.client.from('profile_cards').select().limit(30);
      final all = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      if (me == null) return all.take(10).toList();
      // Suggestions leave out me and everyone I already follow, so following
      // someone actually changes the list instead of repeating it.
      final followed = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', me);
      final ids = (followed as List)
          .map((row) => (row as Map)['following_id'])
          .whereType<String>()
          .toSet();
      return all
          .where((p) => p['id'] != me && !ids.contains(p['id']))
          .take(10)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _loadTrending() async {
    try {
      final rows = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .order('created_at', ascending: false)
          .limit(10);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _query = '';
        _searchUsers = null;
        _searchPosts = null;
      });
      return;
    }
    setState(() {
      _query = q;
      _searching = true;
    });
    List<Map<String, dynamic>> users = [];
    List<Map<String, dynamic>> posts = [];
    try {
      final userRows = await SupabaseService.client
          .from('profile_cards')
          .select()
          .ilike('username', '%$q%')
          .limit(10);
      users = (userRows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      users = [];
    }
    try {
      final postRows = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .ilike('body', '%$q%')
          .limit(10);
      posts = (postRows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      posts = [];
    }
    if (!mounted) return;
    setState(() {
      _searchUsers = users;
      _searchPosts = posts;
      _searching = false;
    });
  }

  Widget _userTile(Map<String, dynamic> user) {
    final theme = Theme.of(context);
    final displayName = (user['display_name'] as String?)?.trim() ?? '';
    final username = (user['username'] as String?)?.trim() ?? '';
    final avatarUrl =
        (avatarPublicUrl(user['avatar_path'] as String?))?.trim() ?? '';
    final id = user['id']?.toString() ?? '';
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
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                )
              : null,
        ),
      ),
      title: Text(displayName.isNotEmpty ? displayName : username),
      subtitle: username.isNotEmpty ? Text('@$username') : null,
      onTap: () {
        if (id.isNotEmpty) context.push('/user/$id');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isSearching = _query.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
      children: [
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: l10n.t('searchHint'),
            prefixIcon: const Icon(Icons.search),
          ),
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
        ),
        const SizedBox(height: 16),
        if (_searching)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (isSearching) ...[
          Text(
            l10n.t('suggestedDevelopers'),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if ((_searchUsers ?? []).isEmpty && (_searchPosts ?? []).isEmpty)
            EmptyState(
              icon: Icons.search_off_outlined,
              title: l10n.t('noResultsFound'),
            )
          else ...[
            ...(_searchUsers ?? []).map(_userTile),
            if ((_searchPosts ?? []).isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                l10n.t('trendingPosts'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...(_searchPosts ?? []).map(
                (post) => PostCard(
                  post: post,
                  onTap: () {
                    final id = post['id']?.toString() ?? '';
                    if (id.isNotEmpty) context.push('/post/$id');
                  },
                ),
              ),
            ],
          ],
        ] else ...[
          Text(
            l10n.suggestedDevelopers,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _suggestedFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LoadingSkeleton();
              }
              final users = snapshot.data ?? [];
              if (users.isEmpty) {
                return EmptyState(
                  icon: Icons.person_search_outlined,
                  title: l10n.t('noResultsFound'),
                );
              }
              return Column(
                children: users.map(_userTile).toList(),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            l10n.trendingPosts,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _trendingFuture,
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
              return Column(
                children: posts
                    .map(
                      (post) => PostCard(
                        post: post,
                        onTap: () {
                          final id = post['id']?.toString() ?? '';
                          if (id.isNotEmpty) context.push('/post/$id');
                        },
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ],
    );
  }
}
