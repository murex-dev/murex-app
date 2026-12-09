import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../auth/places.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';

/// My profile: cover behind the avatar, bio, streak, and four tabs
/// (posts, projects, achievements, about) reading real tables.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<Map<String, dynamic>?>? _profileFuture;
  Future<List<Map<String, dynamic>>>? _postsFuture;
  Future<List<Map<String, dynamic>>>? _projectsFuture;
  Future<List<Map<String, dynamic>>>? _achievementsFuture;
  Future<Map<String, dynamic>?>? _streakFuture;
  Future<Set<String>>? _streakDaysFuture;
  int _followers = 0;
  int _following = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final userId = AuthService().currentUser?.id;
    setState(() {
      _profileFuture = _loadProfile(userId);
      _postsFuture = _loadPosts(userId);
      _projectsFuture = _loadProjects(userId);
      _achievementsFuture = _loadAchievements(userId);
      _streakFuture = _loadStreak(userId);
      _streakDaysFuture = _loadStreakDays(userId);
    });
    _loadCounts(userId);
  }

  /// The cover is his own photo: pick one, put it in the `covers` bucket, and
  /// point the row at the path. A failure says so and leaves the old cover.
  Future<void> _pickCover() async {
    final uid = AuthService().currentUser?.id;
    if (uid == null) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked == null) return;
    try {
      final path = '$uid/cover.jpg';
      await SupabaseService.client.storage.from('covers').upload(
            path,
            File(picked.path),
            fileOptions: const FileOptions(upsert: true),
          );
      await SupabaseService.client
          .from('profiles')
          .update({'cover_path': path}).eq('id', uid);
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      final ar = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ar
                ? 'مقدرتش أحفظ صورة الغلاف'
                : 'Could not save the cover photo',
          ),
        ),
      );
    }
  }

  Future<void> _loadCounts(String? userId) async {
    if (userId == null) return;
    try {
      final followers = await SupabaseService.client
          .from('follows')
          .select('follower_id')
          .eq('following_id', userId)
          .count(CountOption.exact);
      final following = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId)
          .count(CountOption.exact);
      if (!mounted) return;
      setState(() {
        _followers = followers.count;
        _following = following.count;
      });
    } catch (_) {
      // Counts stay at zero rather than blocking the screen.
    }
  }

  Future<Map<String, dynamic>?> _loadProfile(String? userId) async {
    if (userId == null) return null;
    try {
      final row = await SupabaseService.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row as Map);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _loadPosts(String? userId) async {
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('posts')
          .select(
              '*, profiles!posts_author_id_fkey(display_name, username, avatar_path)')
          .filter('deleted_at', 'is', null)
          .eq('author_id', userId)
          .order('created_at', ascending: false)
          .limit(30);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .where((post) => post['deleted_at'] == null)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _loadProjects(String? userId) async {
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('projects')
          .select()
          .eq('owner_id', userId)
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _loadAchievements(String? userId) async {
    if (userId == null) return [];
    try {
      final rows = await SupabaseService.client
          .from('user_achievements')
          .select('awarded_at, achievements(title, description, icon_path)')
          .eq('user_id', userId)
          .order('awarded_at', ascending: false);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> _loadStreak(String? userId) async {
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

  Future<Set<String>> _loadStreakDays(String? userId) async {
    if (userId == null) return {};
    try {
      final since = DateTime.now()
          .subtract(const Duration(days: 27))
          .toIso8601String()
          .split('T')
          .first;
      final rows = await SupabaseService.client
          .from('streak_activities')
          .select('activity_date')
          .eq('user_id', userId)
          .gte('activity_date', since);
      return (rows as List)
          .map((row) => (row as Map)['activity_date']?.toString() ?? '')
          .where((d) => d.isNotEmpty)
          .toSet();
    } catch (_) {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton();
        }
        final profile = snapshot.data ?? <String, dynamic>{};
        return DefaultTabController(
          length: 4,
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(child: _header(profile, l10n)),
              SliverToBoxAdapter(child: _recordStrip(context)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarHeader(_tabBar(l10n)),
              ),
            ],
            body: TabBarView(
              children: [
                _postsTab(l10n),
                _projectsTab(l10n),
                _achievementsTab(l10n),
                _aboutTab(profile, l10n),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The five screens that carry the idea, reachable from the profile: the
  /// streak, the record, the challenges, the badges, and the network pulse.
  Widget _recordStrip(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const items = <(IconData, String, String)>[
      (Icons.local_fire_department_rounded, 'الستريك', '/streak'),
      (Icons.timeline_rounded, 'السجل', '/timeline'),
      (Icons.flag_rounded, 'التحديات', '/challenges'),
      (Icons.emoji_events_rounded, 'الإنجازات', '/achievements'),
    ];
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          return InkWell(
            onTap: () => context.push(item.$3),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 96,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(item.$1, size: 18, color: cs.primary),
                  Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  TabBar _tabBar(AppLocalizations l10n) {
    return TabBar(
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(
        color: AppColors.lightTint,
        borderRadius: BorderRadius.circular(12),
      ),
      labelColor: AppColors.brandBlue,
      unselectedLabelColor: const Color(0xFF8A93A8),
      labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
      unselectedLabelStyle:
          const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      tabs: [
        Tab(text: l10n.posts),
        Tab(text: l10n.projects),
        Tab(text: l10n.achievements),
        Tab(text: l10n.t('aboutTab')),
      ],
    );
  }

  Widget _header(Map<String, dynamic> profile, AppLocalizations l10n) {
    final displayName = (profile['display_name'] as String?)?.trim() ?? '';
    final username = (profile['username'] as String?)?.trim() ?? '';
    final bio = (profile['bio'] as String?)?.trim() ?? '';
    final country = countryLabel(profile['country'] as String?);
    final avatarUrl = avatarPublicUrl(profile['avatar_path'] as String?);
    final coverUrl = coverPublicUrl(profile['cover_path'] as String?);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: _pickCover,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration:
                    const BoxDecoration(gradient: AppColors.brandGradient),
                child: coverUrl == null
                    ? const SizedBox.shrink()
                    : CachedNetworkImage(
                        imageUrl: coverUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => const SizedBox.shrink(),
                        errorWidget: (context, url, error) =>
                            const SizedBox.shrink(),
                      ),
              ),
            ),
            PositionedDirectional(
              bottom: -42,
              start: 16,
              child: Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarColorFor(profile['id']?.toString()),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  image: (avatarUrl ?? '').isNotEmpty
                      ? DecorationImage(
                          image: CachedNetworkImageProvider(avatarUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: (avatarUrl ?? '').isEmpty
                    ? Text(
                        avatarInitialFor(displayName),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      )
                    : null,
              ),
            ),
            PositionedDirectional(
              top: 12,
              end: 12,
              child: Row(
                children: [
                  _CoverAction(
                    icon: Icons.settings_outlined,
                    onTap: () => context.push('/settings'),
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              top: 12,
              start: 12,
              child: _CoverAction(
                icon: Icons.photo_camera_outlined,
                onTap: _pickCover,
              ),
            ),
          ],
        ),
        const SizedBox(height: 50),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName.isEmpty ? l10n.t('you') : displayName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1B2130),
                          ),
                        ),
                        if (username.isNotEmpty)
                          Text(
                            '@$username',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8A93A8),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _PrimaryPill(
                    label: l10n.editProfile,
                    onTap: () => context.push('/edit-profile'),
                  ),
                ],
              ),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  bio,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: Color(0xFF39404F),
                  ),
                ),
              ],
              if (country.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 13, color: Color(0xFF8A93A8)),
                    const SizedBox(width: 4),
                    Text(
                      country,
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF8A93A8)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>?>(
                future: _streakFuture,
                builder: (context, streakSnapshot) {
                  final streak = streakSnapshot.data ?? const {};
                  final current =
                      (streak['current_streak'] as num?)?.toInt() ?? 0;
                  final best = (streak['best_streak'] as num?)?.toInt() ?? 0;
                  return Row(
                    children: [
                      _StreakChip(
                        icon: Icons.local_fire_department_rounded,
                        value: '$current',
                        label: l10n.t('currentStreak'),
                        filled: true,
                      ),
                      const SizedBox(width: 8),
                      _StreakChip(
                        icon: Icons.emoji_events_outlined,
                        value: '$best',
                        label: l10n.t('bestStreak'),
                        filled: false,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.lightTint,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.lightTintBorder),
                ),
                child: Row(
                  children: [
                    _statCell('${_postsFuture == null ? 0 : ''}',
                        l10n.posts, () async => (await _postsFuture)?.length),
                    _divider(),
                    _statCell('', l10n.followers, () async => _followers,
                        onTap: () => context.push(
                            '/connections/${AuthService().currentUser?.id ?? ''}/followers')),
                    _divider(),
                    _statCell('', l10n.t('followingCount'),
                        () async => _following,
                        onTap: () => context.push(
                            '/connections/${AuthService().currentUser?.id ?? ''}/following')),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCell(String _, String label, Future<int?> Function() value,
          {VoidCallback? onTap}) =>
      Expanded(
        child: FutureBuilder<int?>(
          future: value(),
          builder: (context, snapshot) {
            final count = snapshot.data ?? 0;
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: [
                  Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(
                        fontSize: 10.5, color: Color(0xFF8A93A8)),
                  ),
                ],
              ),
            );
          },
        ),
      );

  Widget _divider() => Container(
        width: 1,
        height: 26,
        color: AppColors.lightTintBorder,
      );

  Widget _postsTab(AppLocalizations l10n) {
    return FutureBuilder<List<Map<String, dynamic>>>(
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
          padding: const EdgeInsets.only(top: 6, bottom: 24),
          itemCount: posts.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final post = posts[index];
            final postId = post['id']?.toString() ?? '';
            return PostCard(
              post: post,
              onTap: () {
                if (postId.isNotEmpty) context.push('/post/$postId');
              },
            );
          },
        );
      },
    );
  }

  Widget _projectsTab(AppLocalizations l10n) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _projectsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton();
        }
        final projects = snapshot.data ?? [];
        if (projects.isEmpty) {
          return EmptyState(
            icon: Icons.folder_outlined,
            title: l10n.t('noProjectsYet'),
            subtitle: l10n.t('noProjectsYetDesc'),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.86,
          ),
          itemCount: projects.length,
          itemBuilder: (context, index) => _ProjectCard(project: projects[index]),
        );
      },
    );
  }

  Widget _achievementsTab(AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        FutureBuilder<Map<String, dynamic>?>(
          future: _streakFuture,
          builder: (context, streakSnapshot) {
            final streak = streakSnapshot.data ?? const {};
            return FutureBuilder<Set<String>>(
              future: _streakDaysFuture,
              builder: (context, daysSnapshot) {
                return _StreakPanel(
                  current: (streak['current_streak'] as num?)?.toInt() ?? 0,
                  best: (streak['best_streak'] as num?)?.toInt() ?? 0,
                  days: daysSnapshot.data ?? const {},
                  l10n: l10n,
                );
              },
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          l10n.t('badges'),
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _achievementsFuture,
          builder: (context, snapshot) {
            final achievements = snapshot.data ?? [];
            if (achievements.isEmpty) {
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 22),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.lightTint,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.lightTintBorder),
                ),
                child: Text(
                  l10n.t('noAchievementsYet'),
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF8A93A8)),
                ),
              );
            }
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final row in achievements) _Badge(row: row),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _aboutTab(Map<String, dynamic> profile, AppLocalizations l10n) {
    final bio = (profile['bio'] as String?)?.trim() ?? '';
    final skills = (profile['skills'] as List?)?.cast<String>() ?? const [];
    final learning = (profile['current_learning'] as String?)?.trim() ?? '';
    final github = (profile['github_url'] as String?)?.trim() ?? '';
    final portfolio = (profile['portfolio_url'] as String?)?.trim() ?? '';
    final country = countryLabel(profile['country'] as String?);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        if (bio.isNotEmpty) ...[
          Text(
            bio,
            style: const TextStyle(fontSize: 12.5, height: 1.6),
          ),
          const SizedBox(height: 14),
        ],
        Text(
          l10n.t('skillsLabel'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (skills.isEmpty)
          Text(
            l10n.t('noSkills'),
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final skill in skills)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.lightTint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.lightTintBorder),
                  ),
                  child: Text(
                    skill,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF39404F),
                    ),
                  ),
                ),
            ],
          ),
        if (learning.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            l10n.t('learningLabel'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lightTintBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.school_outlined,
                    size: 16, color: AppColors.brandBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    learning,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (github.isNotEmpty || portfolio.isNotEmpty || country.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            l10n.t('linksLabel'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          if (github.isNotEmpty)
            _linkRow(Icons.code, 'GitHub', github),
          if (portfolio.isNotEmpty)
            _linkRow(Icons.link, l10n.t('portfolio'), portfolio),
          if (country.isNotEmpty)
            _linkRow(Icons.place_outlined, l10n.t('country'), country),
        ],
      ],
    );
  }

  Widget _linkRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, size: 15, color: const Color(0xFF8A93A8)),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                  fontSize: 11.5, color: Color(0xFF8A93A8)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF39404F),
                ),
              ),
            ),
          ],
        ),
      );
}

class _PrimaryPill extends StatelessWidget {
  const _PrimaryPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: AppColors.brandGradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _CoverAction extends StatelessWidget {
  const _CoverAction({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: const BoxDecoration(
          color: Color(0x33000000),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.filled,
  });

  final IconData icon;
  final String value;
  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: filled ? null : Colors.white,
        gradient: filled ? AppColors.brandGradient : null,
        borderRadius: BorderRadius.circular(14),
        border: filled ? null : Border.all(color: AppColors.lightTintBorder),
      ),
      child: Row(
        children: [
          Icon(icon,
              size: 15, color: filled ? Colors.white : AppColors.lightAccent),
          const SizedBox(width: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: filled ? Colors.white : const Color(0xFF1B2130),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: filled ? Colors.white70 : const Color(0xFF8A93A8),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakPanel extends StatelessWidget {
  const _StreakPanel({
    required this.current,
    required this.best,
    required this.days,
    required this.l10n,
  });

  final int current;
  final int best;
  final Set<String> days;
  final AppLocalizations l10n;

  static const _weekday = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

  String _key(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lightTintBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.lightAccent.withValues(alpha: 0.05),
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
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$current',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      l10n.t('days'),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 9.5),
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
                          fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.t('streakBest').replaceAll('%s', '$best'),
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF5B6478)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 13; i >= 0; i--)
                Expanded(
                  child: Builder(builder: (context) {
                    final date = now.subtract(Duration(days: i));
                    final active = days.contains(_key(date));
                    return Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Column(
                        children: [
                          Text(
                            _weekday[date.weekday % 7],
                            style: const TextStyle(
                              fontSize: 8.5,
                              color: Color(0xFF8A93A8),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: active ? AppColors.brandGradient : null,
                              color: active ? null : const Color(0xFFEFF2FC),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${date.day}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? Colors.white
                                    : const Color(0xFF5B6478),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});

  final Map<String, dynamic> project;

  @override
  Widget build(BuildContext context) {
    final name = (project['name'] as String?)?.trim() ?? '';
    final status = (project['status'] as String?) ?? 'idea';
    final technologies =
        (project['technologies'] as List?)?.cast<String>() ?? const [];
    final cover = projectImagePublicUrl(project['cover_path'] as String?);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.7,
            child: cover == null
                ? Container(
                    decoration:
                        const BoxDecoration(gradient: AppColors.brandGradient),
                    alignment: Alignment.center,
                    child: Text(
                      name.isNotEmpty ? name.characters.first : '؟',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : CachedNetworkImage(imageUrl: cover, fit: BoxFit.cover),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  _statusLabel(status),
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.lightAccent),
                ),
                if (technologies.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final tech in technologies.take(2))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.lightTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tech,
                            style: const TextStyle(
                                fontSize: 9.5, color: Color(0xFF5B6478)),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'in_progress':
        return 'شغال عليه';
      case 'completed':
        return 'خلص';
      case 'paused':
        return 'متوقف';
      default:
        return 'فكرة';
    }
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final achievement = row['achievements'];
    final map = achievement is Map
        ? Map<String, dynamic>.from(achievement)
        : <String, dynamic>{};
    final title = (map['title'] as String?)?.trim() ?? '';
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              gradient: AppColors.brandGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.workspace_premium,
                size: 20, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.3),
          ),
        ],
      ),
    );
  }
}

class _TabBarHeader extends SliverPersistentHeaderDelegate {
  _TabBarHeader(this.tabBar);

  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height + 8;

  @override
  double get maxExtent => tabBar.preferredSize.height + 8;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: maxExtent,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_TabBarHeader oldDelegate) => false;
}
