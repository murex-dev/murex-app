import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import 'suggested_people.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/role_label.dart';
import '../../core/utils/storage_urls.dart';

/// Explore (spec §17): search users + posts, plus suggested developers
/// and trending posts by default. All results are real backend rows.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchController = TextEditingController();
  final Set<String> _followedHere = {};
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

  /// Ranked on what the schema holds today: shared skills, shared circles,
  /// people who follow you, and recent activity. See suggested_people.dart.
  Future<List<Map<String, dynamic>>> _loadSuggested() async {
    try {
      return await loadSuggestedPeople();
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

  Future<void> _follow(String id) async {
    final me = AuthService().currentUser?.id;
    if (me == null || id.isEmpty) return;
    setState(() {
      _followedHere.add(id);
    });
    try {
      await SupabaseService.client
          .from('follows')
          .insert({'follower_id': me, 'following_id': id});
    } catch (_) {
      if (!mounted) return;
      setState(() => _followedHere.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('backendNotReady'))),
      );
    }
  }

  /// A person as a card: who they are, what they do, and why they are here.
  Widget _personCard(Map<String, dynamic> user) {
    final displayName = (user['display_name'] as String?)?.trim() ?? '';
    final username = (user['username'] as String?)?.trim() ?? '';
    final avatarUrl =
        (avatarPublicUrl(user['avatar_path'] as String?))?.trim() ?? '';
    final id = user['id']?.toString() ?? '';
    final reason = (user['reason'] as String?)?.trim() ?? '';
    final learning = (user['current_learning'] as String?)?.trim() ?? '';
    final rawSkills = user['skills'];
    final skills = rawSkills is List
        ? rawSkills
            .map((skill) => skill.toString().trim())
            .where((skill) => skill.isNotEmpty)
            .take(3)
            .toList()
        : <String>[];
    final followed = _followedHere.contains(id);
    final label = displayName.isNotEmpty ? displayName : username;
    final years = int.tryParse('${user['years_experience'] ?? ''}');
    final works = int.tryParse('${user['works_count'] ?? ''}') ?? 0;
    // the card says the years and the work in plain words, and the skills
    // appear once: in the reason when the reason is about skills, and only
    // as chips when it is not.
    final meta = <String>[
      if (years != null && years > 0)
        years == 1 ? 'سنة خبرة' : (years == 2 ? 'سنتين خبرة' : '$years سنين خبرة'),
      if (works > 0)
        works == 1 ? 'مشروع واحد' : (works == 2 ? 'مشروعين' : '$works مشاريع'),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarColorFor(id),
                  shape: BoxShape.circle,
                  image: avatarUrl.isNotEmpty
                      ? DecorationImage(
                          image: CachedNetworkImageProvider(avatarUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: avatarUrl.isEmpty
                    ? Text(
                        avatarInitialFor(label),
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white),
                      )
                    : null,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1B2130))),
                        ),
                        if (roleLabel(AppLocalizations.of(context), user) !=
                            null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: RoleBadge(
                              label: roleLabel(
                                  AppLocalizations.of(context), user)!,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (username.isNotEmpty)
                      Text('@$username',
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF8A93A8))),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: followed || id.isEmpty ? null : () => _follow(id),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: followed ? null : AppColors.brandGradient,
                    color: followed ? Colors.white : null,
                    borderRadius: BorderRadius.circular(20),
                    border: followed
                        ? Border.all(color: AppColors.lightTintBorder)
                        : null,
                  ),
                  child: Text(
                    followed ? 'متابَع' : 'متابعة',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: followed ? const Color(0xFF5B6478) : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              meta.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
            ),
          ],
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.auto_awesome,
                    size: 12, color: AppColors.brandViolet),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.brandViolet)),
                ),
              ],
            ),
          ] else if (skills.isNotEmpty || learning.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              skills.isNotEmpty ? skills.join(' · ') : 'بيتعلم $learning',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF5B6478)),
            ),
          ],
        ],
      ),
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
            ...(_searchUsers ?? []).map(_personCard),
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
                children: users.map(_personCard).toList(),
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
