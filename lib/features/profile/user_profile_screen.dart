import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/feature_page.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/post_card.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../core/errors/failure_text.dart';
import '../shell/murex_top_bar.dart';
import '../../core/data/local_projects_store.dart';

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
  bool _isBlocked = false;
  bool _blockBusy = false;
  late Future<List<Map<String, dynamic>>> _projectsFuture;

  Future<List<Map<String, dynamic>>> _loadProjects() async {
    // my own profile shows the projects saved on this device as well as the
    // ones the database already has, so a project added a moment ago is here
    final local = <Map<String, dynamic>>[];
    try {
      if (AuthService().currentUser?.id == widget.userId) {
        local.addAll(ref.read(localProjectsProvider));
      }
    } catch (_) {
      // no store, no local rows: the database copy is enough
    }
    try {
      final rows = await SupabaseService.client
          .from('projects')
          .select('id, name, description, technologies, status')
          .eq('owner_id', widget.userId)
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(6);
      final remote = (rows as List).cast<Map<String, dynamic>>();
      return [...local, ...remote];
    } catch (_) {
      return local;
    }
  }

  int? _followersCount;
  int? _followingCount;

  @override
  void initState() {
    super.initState();
    _projectsFuture = _loadProjects();
    _loadBlocked();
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
          .filter('deleted_at', 'is', null)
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failureText(context, e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _messageBusy = false);
    }
  }

  /// Blocking is a row in `blocks`, and the policies already hide the rest:
  /// this only has to write the row and say so.
  Future<void> _loadBlocked() async {
    final me = AuthService().currentUser?.id;
    if (me == null) return;
    try {
      final row = await SupabaseService.client
          .from('blocks')
          .select('blocked_id')
          .eq('blocker_id', me)
          .eq('blocked_id', widget.userId)
          .maybeSingle();
      if (!mounted) return;
      setState(() => _isBlocked = row != null);
    } catch (_) {
      // a profile that cannot be read is already handled by the page itself
    }
  }

  Future<void> _toggleBlock() async {
    final me = AuthService().currentUser?.id;
    if (me == null) return;
    setState(() => _blockBusy = true);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    try {
      if (_isBlocked) {
        await SupabaseService.client
            .from('blocks')
            .delete()
            .eq('blocker_id', me)
            .eq('blocked_id', widget.userId);
      } else {
        await SupabaseService.client
            .from('blocks')
            .insert({'blocker_id': me, 'blocked_id': widget.userId});
      }
      if (!mounted) return;
      setState(() => _isBlocked = !_isBlocked);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBlocked
                ? (ar ? 'اتحظر' : 'Blocked')
                : (ar ? 'اتشال الحظر' : 'Unblocked'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ar ? 'مقدرتش أحظره' : 'Could not block'),
        ),
      );
    } finally {
      if (mounted) setState(() => _blockBusy = false);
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failureText(context, e)),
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
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final profile = snapshot.data;
          if (profile == null) {
            // a person's page that cannot be read is not a search that found
            // nothing: it says so, and it keeps a way back out of the screen
            return Column(
              children: [
                MurexTopBar(
                  title: Text(l10n.t('accountProfile')),
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                Expanded(
                  child: EmptyState(
                    icon: Icons.person_off_outlined,
                    title: l10n.t('profileUnavailable'),
                    subtitle: l10n.t('profileUnavailableHint'),
                    actionLabel: l10n.retry,
                    onAction: _reload,
                  ),
                ),
              ],
            );
          }
          final displayName =
              (profile['display_name'] as String?)?.trim() ?? '';
          final username = (profile['username'] as String?)?.trim() ?? '';
          final bio = (profile['bio'] as String?)?.trim() ?? '';
          final city = (profile['city'] as String?)?.trim() ?? '';
          final years = profile['years_experience'] as int?;
          final openToWork = profile['open_to_work'] == true;
          final skills =
              (profile['skills'] as List?)?.cast<String>() ?? const [];
          final avatarUrl =
              (avatarPublicUrl(profile['avatar_path'] as String?))?.trim() ??
                  '';

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _projectsFuture,
            builder: (context, projectsSnapshot) {
              final works = projectsSnapshot.data ?? const [];
              return FutureBuilder<List<Map<String, dynamic>>>(
                future: _postsFuture,
                builder: (context, postsSnapshot) {
                  final posts = postsSnapshot.data ?? [];
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: _Cover(
                          profile: profile,
                          displayName: displayName,
                          avatarUrl: avatarUrl,
                          onBack: () => context.pop(),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            20,
                            0,
                            20,
                            0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            displayName,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              color: cs.onSurface,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (profile['verification_status'] ==
                                            'approved')
                                          Icon(
                                            Icons.verified_rounded,
                                            size: 18,
                                            color: cs.primary,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '@$username',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        RoleBadge(
                                          accountType: profile['account_type']
                                              as String?,
                                          specialty:
                                              profile['specialty'] as String?,
                                          years: years,
                                          verified:
                                              (profile['verification_status']
                                                      as String?) ==
                                                  'verified',
                                        ),
                                        if (openToWork)
                                          const ChipPill(
                                            label: 'متاح للشغل',
                                            icon: Icons.work_outline_rounded,
                                            tone: PillTone.success,
                                          ),
                                        if (city.isNotEmpty)
                                          ChipPill(
                                            label: city,
                                            icon: Icons.place_outlined,
                                            tone: PillTone.muted,
                                          ),
                                      ],
                                    ),
                                    if (bio.isNotEmpty) ...[
                                      const SizedBox(height: 14),
                                      Text(
                                        bio,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          height: 1.65,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                    if (skills.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          for (final skill in skills.take(6))
                                            ChipPill(
                                              label: skill,
                                              tone: PillTone.neutral,
                                            ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _ProfileStat(
                                            value: _followersCount,
                                            label: l10n.followers,
                                          ),
                                        ),
                                        Expanded(
                                          child: _ProfileStat(
                                            value: _followingCount,
                                            label: l10n.t('followingCount'),
                                          ),
                                        ),
                                        Expanded(
                                          child: _ProfileStat(
                                            value: posts.length,
                                            label: l10n.posts,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: GradientButton(
                                            onPressed: _followBusy
                                                ? null
                                                : _toggleFollow,
                                            busy: _followBusy,
                                            height: 44,
                                            child: Text(
                                              _isFollowing
                                                  ? l10n.following
                                                  : l10n.follow,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: SizedBox(
                                            height: 44,
                                            child: OutlinedButton(
                                              onPressed: _messageBusy
                                                  ? null
                                                  : _openConversation,
                                              style: OutlinedButton.styleFrom(
                                                shape: const StadiumBorder(),
                                              ),
                                              child: Text(l10n.message),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          width: 44,
                                          height: 44,
                                          child: OutlinedButton(
                                            onPressed: _blockBusy
                                                ? null
                                                : _toggleBlock,
                                            style: OutlinedButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              shape: const StadiumBorder(),
                                            ),
                                            child: Icon(
                                              _isBlocked
                                                  ? Icons
                                                      .person_add_alt_1_rounded
                                                  : Icons.block_rounded,
                                              size: 18,
                                              color: const Color(0xFFDC2626),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (works.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: SectionHead(
                            tr(context, 'الأعمال', 'Works'),
                            top: 4,
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 1.25,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) =>
                                  _WorkCard(project: works[index]),
                              childCount: works.length,
                            ),
                          ),
                        ),
                      ],
                      SliverToBoxAdapter(
                        child: SectionHead(l10n.posts, top: 24),
                      ),
                      if (postsSnapshot.connectionState ==
                          ConnectionState.waiting)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        )
                      else if (posts.isEmpty)
                        SliverToBoxAdapter(
                          child: EmptyState(
                            icon: Icons.article_outlined,
                            title: l10n.noPostsYet,
                            subtitle: l10n.noPostsYetDesc,
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList.separated(
                            itemCount: posts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) => PostCard(
                              post: posts[index],
                              onTap: () {
                                final id = posts[index]['id']?.toString() ?? '';
                                if (id.isNotEmpty) context.push('/post/$id');
                              },
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 40)),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.profile,
    required this.displayName,
    required this.avatarUrl,
    required this.onBack,
  });

  final Map<String, dynamic> profile;
  final String displayName;
  final String avatarUrl;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final coverUrl =
        (avatarPublicUrl(profile['cover_path'] as String?))?.trim() ?? '';
    // The avatar straddles the cover, so this block has to own the height the
    // avatar hangs into. Left to overflow a 172 box, the next sliver painted
    // over it and the circle came out cut at the blue edge.
    return SizedBox(
      height: 214,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: Container(
              height: 172,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [
                    cs.primary.withValues(alpha: 0.85),
                    cs.primary.withValues(alpha: 0.45),
                  ],
                ),
              ),
              child: coverUrl.isEmpty
                  ? null
                  : Image.network(
                      coverUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
            ),
          ),
          PositionedDirectional(
            bottom: 0,
            start: 20,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: cs.surface,
                shape: BoxShape.circle,
              ),
              child: CircleAvatar(
                radius: 34,
                backgroundColor: cs.surfaceContainerHighest,
                backgroundImage: avatarUrl.isNotEmpty
                    ? CachedNetworkImageProvider(avatarUrl)
                    : null,
                child: avatarUrl.isEmpty
                    ? Text(
                        displayName.isNotEmpty
                            ? displayName.substring(0, 1)
                            : '?',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurfaceVariant,
                        ),
                      )
                    : null,
              ),
            ),
          ),
          PositionedDirectional(
            top: 8,
            start: 8,
            child: SafeArea(
              child: IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.85),
                  foregroundColor: cs.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkCard extends StatelessWidget {
  const _WorkCard({required this.project});

  final Map<String, dynamic> project;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final technologies =
        (project['technologies'] as List?)?.cast<String>() ?? const [];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.folder_outlined,
                  size: 14,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            (project['name'] as String?) ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          if (technologies.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              technologies.take(2).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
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
