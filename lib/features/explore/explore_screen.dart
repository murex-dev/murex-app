import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import 'suggested_people.dart';
import '../../core/localization/app_localizations.dart';
import '../auth/specialties.dart';
import '../../shared/widgets/app_logo.dart';
import '../../shared/widgets/fade_slide_in.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/post_card.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/role_label.dart';
import '../../core/utils/storage_urls.dart';
import '../../core/errors/failure_text.dart';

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
  Future<List<Map<String, dynamic>>>? _projectsFuture;
  String _skillFilter = '';
  List<Map<String, dynamic>>? _searchUsers;
  List<Map<String, dynamic>>? _searchPosts;
  bool _searching = false;
  String _query = '';

  /// 0 talents, 1 opportunities. The spec puts the two halves of the market
  /// side by side in explore instead of scattering them.
  int _tab = 0;
  Future<List<Map<String, dynamic>>>? _opportunitiesFuture;

  @override
  void initState() {
    super.initState();
    _suggestedFuture = _loadSuggested();
    _trendingFuture = _loadTrending();
    _projectsFuture = _loadProjects();
    _opportunitiesFuture = _loadOpportunities();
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
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(10);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// What business owners are asking for. The table arrives with the spec's
  /// migration set; until it is applied this stays empty rather than failing
  /// the whole screen.
  Future<List<Map<String, dynamic>>> _loadOpportunities() async {
    try {
      final rows = await SupabaseService.client
          .from('opportunities')
          .select(
              '*, profiles!opportunities_client_id_fkey(display_name, username, avatar_path, city)')
          .eq('status', 'open')
          .order('created_at', ascending: false)
          .limit(20);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Projects are public rows already; the section shows what people are
  /// building, which is the other half of the market the app is for.
  Future<List<Map<String, dynamic>>> _loadProjects() async {
    try {
      final rows = await SupabaseService.client
          .from('projects')
          .select(
              '*, profiles!projects_owner_id_fkey(display_name, username, avatar_path)')
          .eq('is_public', true)
          .order('created_at', ascending: false)
          .limit(8);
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
          .filter('deleted_at', 'is', null)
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
    } catch (e) {
      if (!mounted) return;
      setState(() => _followedHere.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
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
    final followed = _followedHere.contains(id);
    final label = displayName.isNotEmpty ? displayName : username;
    final years = int.tryParse('${user['years_experience'] ?? ''}');
    final works = int.tryParse('${user['works_count'] ?? ''}') ?? 0;
    // the card says the years and the work in plain words, and the skills
    // appear once: in the reason when the reason is about skills, and only
    // as chips when it is not.
    final meta = <String>[
      if (years != null && years > 0)
        years == 1
            ? 'سنة خبرة'
            : (years == 2 ? 'سنتين خبرة' : '$years سنين خبرة'),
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
              // quiet by default: the badge leads, not the button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: followed || id.isEmpty ? null : () => _follow(id),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: followed ? AppColors.lightChipTint : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: followed
                            ? AppColors.lightTintBorder
                            : const Color(0xFFDDE1EC),
                      ),
                    ),
                    child: Text(
                      followed ? 'متابَع' : 'متابعة',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: followed
                            ? const Color(0xFF5B6478)
                            : const Color(0xFF39404F),
                      ),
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
                    size: 12, color: AppColors.lightAccent),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.lightAccent)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _t(BuildContext context, String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  /// The skills that actually appear on the people this screen found, most
  /// common first: a filter built from the rows, never a fixed list that can
  /// promise a skill nobody has.
  List<String> _topSkills(List<Map<String, dynamic>> people) {
    final counts = <String, int>{};
    for (final person in people) {
      final skills = person['skills'];
      if (skills is! List) continue;
      for (final skill in skills) {
        final name = skill.toString().trim();
        if (name.isEmpty) continue;
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ranked.take(8).map((entry) => entry.key).toList();
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1B2130),
          ),
        ),
      );

  Widget _skillChips(List<String> skills) {
    if (skills.isEmpty) return const SizedBox.shrink();
    // Wrapped rather than scrolled sideways: a chip that runs past the edge
    // reads as a broken word, so every chip gets its whole width instead.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final skill in <String>['', ...skills])
          _FilterChip(
            label: skill.isEmpty ? _t(context, 'الكل', 'All') : skill,
            selected: _skillFilter == skill,
            onTap: () => setState(() => _skillFilter = skill),
          ),
      ],
    );
  }

  /// A project row: what it is, who is building it, and where it stands.
  Widget _projectCard(Map<String, dynamic> project) {
    final owner = project['profiles'] is Map
        ? Map<String, dynamic>.from(project['profiles'] as Map)
        : const <String, dynamic>{};
    final ownerId = project['owner_id']?.toString() ?? '';
    final name = (project['name'] as String?)?.trim() ?? '';
    final description = (project['description'] as String?)?.trim() ?? '';
    final status = project['status']?.toString() ?? 'idea';
    final technologies = project['technologies'] is List
        ? (project['technologies'] as List)
            .map((tech) => tech.toString().trim())
            .where((tech) => tech.isNotEmpty)
            .take(3)
            .toList()
        : const <String>[];
    final statusLabel = switch (status) {
      'in_progress' => _t(context, 'شغال عليه', 'In progress'),
      'completed' => _t(context, 'خلص', 'Done'),
      'paused' => _t(context, 'واقف', 'Paused'),
      _ => _t(context, 'فكرة', 'Idea'),
    };
    final ownerName =
        ((owner['display_name'] as String?)?.trim().isNotEmpty ?? false)
            ? (owner['display_name'] as String).trim()
            : (owner['username'] as String?)?.trim() ?? '';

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
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B2130),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lightChipTint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightAccent,
                  ),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF5B6478)),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (ownerName.isNotEmpty)
                Expanded(
                  child: InkWell(
                    onTap: ownerId.isEmpty
                        ? null
                        : () => context.push('/user/$ownerId'),
                    child: Text(
                      ownerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A93A8),
                      ),
                    ),
                  ),
                ),
              for (final tech in technologies)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6FB),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tech,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF5B6478),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }


  /// The other half of the market: what business owners are asking for.
  Widget _opportunitiesSection(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _opportunitiesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton();
        }
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.work_outline_rounded,
            title: _t(context, 'مفيش فرص منشورة لسه', 'No open opportunities yet'),
            subtitle: _t(
              context,
              'أصحاب الأعمال ينشروا احتياجهم هنا، وأصحاب الخبرات يقدموا عروضهم.',
              'Business owners post what they need here, and talent applies.',
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(_t(context, 'فرص مفتوحة', 'Open opportunities')),
            ...rows.map(_opportunityCard),
          ],
        );
      },
    );
  }

  /// One opportunity as it is stored: what is needed, the budget, the time.
  Widget _opportunityCard(Map<String, dynamic> row) {
    final title = (row['title'] as String?)?.trim() ?? '';
    final specialty = specialtyLabel(
      row['specialty'] as String?,
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    final currency = (row['currency'] as String?)?.trim() ?? 'EGP';
    final budgetMin = int.tryParse('${row['budget_min'] ?? ''}');
    final budgetMax = int.tryParse('${row['budget_max'] ?? ''}');
    final days = int.tryParse('${row['duration_days'] ?? ''}');
    final skills = row['required_skills'] is List
        ? (row['required_skills'] as List)
            .map((skill) => skill.toString())
            .where((skill) => skill.isNotEmpty)
            .toList()
        : const <String>[];
    final client = row['profiles'];
    final clientName = client is Map
        ? ((client['display_name'] ?? client['username'] ?? '').toString())
        : '';
    final city = client is Map ? (client['city']?.toString() ?? '') : '';
    final money = budgetMin != null && budgetMax != null
        ? '$budgetMin – $budgetMax $currency'
        : (budgetMax != null ? '$budgetMax $currency' : null);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1B2130),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (clientName.isNotEmpty) clientName,
              if (city.isNotEmpty) city,
              if (specialty.isNotEmpty) specialty,
            ].join(' · '),
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
          ),
          if (skills.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final skill in skills)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6FB),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      skill,
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFF5B6478)),
                    ),
                  ),
              ],
            ),
          ],
          if (money != null || days != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (money != null)
                  Text(
                    money,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                const Spacer(),
                if (days != null)
                  Text(
                    days == 1 ? 'يوم واحد' : '$days يوم',
                    style:
                        const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
                  ),
              ],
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
      // clearance for the floating bar and the create button above it
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 184),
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
        const SizedBox(height: 14),
        _ExploreTabs(
          index: _tab,
          onSelect: (index) => setState(() => _tab = index),
          talentLabel: _t(context, 'أصحاب الخبرات', 'Talent'),
          opportunityLabel: _t(context, 'فرص ومشاريع', 'Opportunities'),
        ),
        const SizedBox(height: 16),
        if (_tab == 1)
          _opportunitiesSection(context)
        else if (_searching)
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
        ] else
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _suggestedFuture,
            builder: (context, snapshot) {
              final people = snapshot.data ?? const <Map<String, dynamic>>[];
              final loading =
                  snapshot.connectionState == ConnectionState.waiting;
              final skills = _topSkills(people);
              final shown = _skillFilter.isEmpty
                  ? people
                  : people.where((person) {
                      final list = person['skills'];
                      return list is List &&
                          list.any((skill) =>
                              skill.toString().trim() == _skillFilter);
                    }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(
                      _t(context, 'مين يقدر يبني لك', 'Who can build it')),
                  _skillChips(skills),
                  const SizedBox(height: 10),
                  if (loading)
                    const LoadingSkeleton()
                  else if (shown.isEmpty)
                    SectionEmpty(
                      icon: Icons.person_search_outlined,
                      title: _t(context, 'مفيش حد بالمهارة دي لسه',
                          'Nobody with that skill yet'),
                      actionLabel: _t(context, 'شوف الكل', 'Show all'),
                      onAction: () => setState(() => _skillFilter = ''),
                    )
                  else
                    ...shown.asMap().entries.map((e) => FadeSlideIn(
                          index: e.key,
                          child: _personCard(e.value),
                        )),
                  const SizedBox(height: 18),
                  _sectionTitle(
                      _t(context, 'مشاريع شغالة', 'Projects in progress')),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _projectsFuture,
                    builder: (context, projectsSnapshot) {
                      if (projectsSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const LoadingSkeleton();
                      }
                      final projects = projectsSnapshot.data ??
                          const <Map<String, dynamic>>[];
                      if (projects.isEmpty) {
                        return SectionEmpty(
                          icon: Icons.work_outline_rounded,
                          title: _t(context, 'مفيش مشاريع معروضة لسه',
                              'No projects on show yet'),
                          actionLabel: _t(context, 'انشر مشروعك', 'Post one'),
                          onAction: () => context.push('/create'),
                        );
                      }
                      return Column(
                        children: projects.map(_projectCard).toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  _sectionTitle(_t(context, 'منشورات رائجة', 'Trending posts')),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _trendingFuture,
                    builder: (context, postsSnapshot) {
                      if (postsSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const LoadingSkeleton();
                      }
                      final posts = postsSnapshot.data ?? [];
                      if (posts.isEmpty) {
                        return SectionEmpty(
                          icon: Icons.article_outlined,
                          title: _t(context, 'لسه مفيش منشورات، كن أول واحد يشارك',
                              'No posts yet, be the first to share'),
                          actionLabel: _t(context, 'اكتب بوست', 'Write one'),
                          onAction: () => context.push('/create'),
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
              );
            },
          ),
        // the page ends on purpose: a short closing line, so a short screen
        // finishes instead of trailing off into bare background
        Container(
          margin: const EdgeInsets.only(top: 22),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lightTintBorder),
          ),
          child: Column(
            children: [
              const AppLogo(size: 26, tint: Color(0xFFB6BECD)),
              const SizedBox(height: 8),
              Text(
                _t(context, 'وصلت لآخر الصفحة، والباقي بيتكتب منك',
                    'That is everything for now'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B7385),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.push('/create'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                child: Text(_t(context, 'ابدأ من هنا', 'Start here')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One filter chip: the skills come from the rows on screen, so a chip always
/// has somebody behind it.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          // No alignment: a Container with one fills the width it is offered,
          // which inside a Wrap turned every chip into a full-width bar.
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.lightAccent : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.lightAccent : const Color(0xFFDDE1EC),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF39404F),
            ),
          ),
        ),
      ),
    );
  }
}


/// The two halves of the market, side by side at the top of explore.
class _ExploreTabs extends StatelessWidget {
  const _ExploreTabs({
    required this.index,
    required this.onSelect,
    required this.talentLabel,
    required this.opportunityLabel,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final String talentLabel;
  final String opportunityLabel;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, int value) {
      final selected = index == value;
      return Expanded(
        child: InkWell(
          onTap: () => onSelect(value),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? AppColors.lightAccent.withValues(alpha: 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? AppColors.lightAccent
                    : const Color(0xFF8A93A8),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          tab(talentLabel, 0),
          tab(opportunityLabel, 1),
        ],
      ),
    );
  }
}
