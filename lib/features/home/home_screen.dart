import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show CountOption;

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/state/feed_refresh.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../shared/widgets/shimmer.dart';
import '../../shared/widgets/stories_bar.dart';

/// Home is the network, not a feed. From the top: the streak you are keeping
/// alive, the developers and designers around you, the pulse of the network,
/// and only then the latest posts.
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

  int _streak = 0;
  int _bestStreak = 0;
  Set<String> _streakDays = {};
  bool _streakLoaded = false;

  List<Map<String, dynamic>> _people = [];
  Map<String, int> _pulse = const {'people': 0, 'posts': 0, 'comments': 0};

  @override
  void initState() {
    super.initState();
    _reload();
    _loadStories();
    _loadFollowing();
    _loadStreak();
    _loadPeople();
    _loadPulse();
    feedRefresh.addListener(_reload);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showConfirmation());
  }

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
        .select(
            '*, profiles!posts_author_id_fkey(display_name, username, avatar_path), '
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
          .select(
              '*, profiles!stories_author_id_fkey(display_name, username, avatar_path)')
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _stories = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      });
    } catch (_) {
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
    } catch (_) {}
  }

  Future<void> _loadStreak() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    try {
      final row = await SupabaseService.client
          .from('streaks')
          .select('current_streak, best_streak')
          .eq('user_id', userId)
          .maybeSingle();
      final now = DateTime.now();
      final first = DateTime(now.year, now.month, 1);
      final rows = await SupabaseService.client
          .from('streak_activities')
          .select('activity_date')
          .eq('user_id', userId)
          .gte('activity_date', first.toIso8601String().split('T').first);
      if (!mounted) return;
      setState(() {
        _streak = (row?['current_streak'] as int?) ?? 0;
        _bestStreak = (row?['best_streak'] as int?) ?? 0;
        _streakDays = (rows as List)
            .map((r) => (r as Map)['activity_date']?.toString() ?? '')
            .where((d) => d.isNotEmpty)
            .toSet();
        _streakLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _streakLoaded = true);
    }
  }

  Future<void> _loadPeople() async {
    final userId = AuthService().currentUser?.id;
    try {
      final rows = await SupabaseService.client
          .from('profiles')
          .select('id, display_name, username, avatar_path, bio, skills, current_learning')
          .neq('id', userId ?? '00000000-0000-0000-0000-000000000000')
          .limit(10);
      if (!mounted) return;
      setState(() {
        _people = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      });
    } catch (_) {
      if (mounted) setState(() => _people = []);
    }
  }

  Future<void> _loadPulse() async {
    Future<int> count(String table) async {
      try {
        final res = await SupabaseService.client
            .from(table)
            .select('id')
            .count(CountOption.exact);
        return res.count;
      } catch (_) {
        return 0;
      }
    }

    final people = await count('profiles');
    final posts = await count('posts');
    final comments = await count('comments');
    if (!mounted) return;
    setState(() {
      _pulse = {'people': people, 'posts': posts, 'comments': comments};
    });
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
      _toast(AppLocalizations.of(context).t('backendNotReady'));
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
      _toast(AppLocalizations.of(context).t('backendNotReady'));
    }
  }

  /// Soft-deletes a post the user owns: `deleted_at` is what the schema uses,
  /// so nothing is ever really removed from the database.
  Future<void> _deletePost(Map<String, dynamic> post) async {
    final postId = post['id']?.toString();
    final userId = AuthService().currentUser?.id;
    if (postId == null || userId == null) return;
    try {
      await SupabaseService.client
          .from('posts')
          .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', postId)
          .eq('author_id', userId);
      if (!mounted) return;
      _reload();
      _toast(AppLocalizations.of(context).t('postDeleted'));
    } catch (_) {
      _toast(AppLocalizations.of(context).t('backendNotReady'));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openPostActions(Map<String, dynamic> post, bool isOwn) {
    final l10n = AppLocalizations.of(context);
    final postId = post['id']?.toString() ?? '';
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
                _toast(l10n.t('linkCopied'));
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
                  await _deletePost(post);
                },
              ),
          ],
        ),
      ),
    );
  }

  int _count(Map<String, dynamic> row, String key) {
    final value = row[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _postsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_rounded,
              title: l10n.feedErrorTitle,
              subtitle: l10n.feedErrorDesc,
            );
          }
          final posts = snapshot.data ?? [];
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _loadStories();
              await _loadStreak();
              await _loadPeople();
              await _loadPulse();
            },
            child: ListView(
              // clear the bottom navigation
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                StoriesBar(
                  stories: _stories,
                  onAddStory: () => context.push('/stories/create'),
                  onViewStory: (id) => context.push('/stories/view/$id'),
                ),
                _StreakCard(
                  streak: _streak,
                  best: _bestStreak,
                  days: _streakDays,
                  loaded: _streakLoaded,
                  onLog: () => context.push('/create'),
                ),
                _SectionHeader(
                  title: l10n.t('peopleNearby'),
                  onSeeAll: () => context.push('/explore'),
                ),
                _PeopleRow(people: _people),
                _SectionHeader(title: l10n.t('networkPulse')),
                _PulseRow(pulse: _pulse),
                _SectionHeader(
                  title: l10n.t('latestPosts'),
                  onSeeAll: () => context.push('/explore'),
                ),
                if (posts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      icon: Icons.forum_outlined,
                      title: l10n.noPostsYet,
                      subtitle: l10n.noPostsYetDesc,
                    ),
                  ),
                for (final post in posts.take(3)) _buildPost(post),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPost(Map<String, dynamic> post) {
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
      isOwnPost: isOwn,
      showFollow: !isOwn && authorId.isNotEmpty,
      isFollowing: _followingIds.contains(authorId),
      onFollow: () => _toggleFollow(post),
      onMore: () => _openPostActions(post, isOwn),
      onAuthorTap:
          authorId.isEmpty ? null : () => context.push('/user/$authorId'),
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
  }
}

/// The streak is part of the idea, so it gets real estate: the number, the
/// best streak, the month so far, and the one action that keeps it alive.
class _StreakCard extends StatelessWidget {
  const _StreakCard({
    required this.streak,
    required this.best,
    required this.days,
    required this.loaded,
    required this.onLog,
  });

  final int streak;
  final int best;
  final Set<String> days;
  final bool loaded;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lightTintBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandViolet.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      loaded ? '$streak' : '·',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      l10n.t('days'),
                      style: const TextStyle(color: Colors.white, fontSize: 10),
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
                      l10n.t('streakTitle'),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      best > 0
                          ? l10n.t('streakBest').replaceAll('%s', '$best')
                          : l10n.t('streakHint'),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF5B6478)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onLog,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l10n.t('logToday'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Two weeks of the month, with the day number inside each cell so the
          // strip carries weight instead of reading as a thin line.
          Row(
            children: [
              for (var i = 13; i >= 0; i--)
                Expanded(
                  child: _StreakDayCell(
                    date: now.subtract(Duration(days: i)),
                    active: days.contains(_dayKey(
                        now.subtract(Duration(days: i)))),
                    isToday: i == 0,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 6),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const Spacer(),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: Text(AppLocalizations.of(context).t('seeAll')),
            ),
        ],
      ),
    );
  }
}

class _PeopleRow extends StatelessWidget {
  const _PeopleRow({required this.people});

  final List<Map<String, dynamic>> people;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Container(
          height: 96,
          decoration: BoxDecoration(
            color: const Color(0xFFF7F9FF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lightTintBorder),
          ),
          alignment: Alignment.center,
          child: Text(
            AppLocalizations.of(context).t('peopleEmpty'),
            style: const TextStyle(fontSize: 12, color: Color(0xFF5B6478)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 152,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: people.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final person = people[index];
          final id = person['id']?.toString() ?? '';
          final name =
              (person['display_name'] as String?)?.trim().isNotEmpty == true
                  ? (person['display_name'] as String).trim()
                  : (person['username'] as String?)?.trim() ?? '';
          final bio = (person['bio'] as String?)?.trim() ?? '';
          final rawSkills = person['skills'];
          final peopleSkills = rawSkills is List
              ? rawSkills
                  .map((skill) => skill.toString().trim())
                  .where((skill) => skill.isNotEmpty)
                  .take(2)
                  .join(' · ')
              : '';
          final learning = (person['current_learning'] as String?)?.trim() ?? '';
          final avatar = avatarPublicUrl(person['avatar_path'] as String?);
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: id.isEmpty ? null : () => context.push('/user/$id'),
              child: Container(
                width: 140,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.lightTintBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GradientRing(
                      size: 44,
                      thickness: 2,
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: avatarColorFor(id),
                        backgroundImage: avatar != null && avatar.isNotEmpty
                            ? CachedNetworkImageProvider(avatar)
                            : null,
                        child: avatar == null || avatar.isEmpty
                            ? Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        () {
                          // what the person actually does beats a bare "member"
                          if (peopleSkills.isNotEmpty) return peopleSkills;
                          if (learning.isNotEmpty) return learning;
                          if (bio.isNotEmpty) return bio;
                          return AppLocalizations.of(context).t('member');
                        }(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF5B6478)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PulseRow extends StatelessWidget {
  const _PulseRow({required this.pulse});

  final Map<String, int> pulse;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figures = [
      ('${pulse['people'] ?? 0}', l10n.t('activeDevs')),
      ('${pulse['posts'] ?? 0}', l10n.t('postsCount')),
      ('${pulse['comments'] ?? 0}', l10n.t('answersCount')),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              AppColors.brandViolet.withValues(alpha: 0.08),
              AppColors.brandBlue.withValues(alpha: 0.06),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: AppColors.brandViolet.withValues(alpha: 0.14)),
        ),
        // One strip that reads as a sentence about today, with the figures at
        // display size instead of three separate pale boxes.
        child: Row(
          children: [
            for (var i = 0; i < figures.length; i++) ...[
              if (i > 0)
                Container(
                  width: 1,
                  height: 30,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: AppColors.brandViolet.withValues(alpha: 0.12),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      figures[i].$1,
                      style: const TextStyle(
                        fontSize: 24,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B2130),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      figures[i].$2,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF5B6478)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _dayKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

const _weekdayShort = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

class _StreakDayCell extends StatelessWidget {
  const _StreakDayCell({
    required this.date,
    required this.active,
    required this.isToday,
  });

  final DateTime date;
  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Column(
        children: [
          Text(
            _weekdayShort[date.weekday % 7],
            style: const TextStyle(
              fontSize: 9,
              color: Color(0xFF8A93A8),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: active ? AppColors.brandGradient : null,
              color: active ? null : const Color(0xFFEFF2FC),
              borderRadius: BorderRadius.circular(9),
              border: isToday && !active
                  ? Border.all(color: AppColors.brandViolet, width: 1.2)
                  : null,
            ),
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFF5B6478),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
