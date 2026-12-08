import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';
import '../../shared/widgets/role_badge.dart';

/// Pulse: what the network is doing right now. Not a second feed: no posts,
/// no likes, only work in motion.
class PulseScreen extends StatefulWidget {
  const PulseScreen({super.key});

  @override
  State<PulseScreen> createState() => _PulseScreenState();
}

class _PulseScreenState extends State<PulseScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _working = const [];
  List<Map<String, dynamic>> _shipped = const [];
  List<Map<String, dynamic>> _leaders = const [];
  int _activeToday = 0;

  SupabaseClient? get _db {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = _db;
    if (db == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final today = DateTime.now();
      final startOfDay =
          DateTime(today.year, today.month, today.day).toIso8601String();

      final working = await db
          .from('profiles')
          .select('*')
          .not('current_learning', 'is', null)
          .order('updated_at', ascending: false)
          .limit(12);
      final shipped = await db
          .from('projects')
          .select('id, title, description, created_at, owner_id, '
              'profiles!projects_owner_id_fkey(username, display_name, avatar_path)')
          .gte('created_at', startOfDay)
          .order('created_at', ascending: false)
          .limit(8);
      final streaks = await db
          .from('streaks')
          .select('user_id, current_streak, '
              'profiles!streaks_user_id_fkey(username, display_name, avatar_path)')
          .gt('current_streak', 0)
          .order('current_streak', ascending: false)
          .limit(5);
      final active = await db
          .from('streak_activities')
          .select('user_id')
          .eq('activity_date',
              '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}');

      if (!mounted) return;
      setState(() {
        _working = (working as List).cast<Map<String, dynamic>>();
        _shipped = (shipped as List).cast<Map<String, dynamic>>();
        _leaders = (streaks as List).cast<Map<String, dynamic>>();
        _activeToday =
            (active as List).map((row) => row['user_id']).toSet().length;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FeaturePage(
      kicker: tr(context, 'النبض', 'Pulse'),
      title: tr(context, 'الشبكة دلوقتي', 'The network right now'),
      subtitle: tr(
        context,
        'مين شغال، مين شحن حاجة، ومين محافظ على الستريك. من غير بوستات ولا لايكات.',
        'Who is working, who shipped, who kept the streak. No posts, no likes.',
      ),
      slivers: _loading
          ? const [SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))]
          : [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: MiniStat(
                            value: '$_activeToday',
                            label: tr(context, 'شغالين النهاردة', 'active today'),
                            accent: true,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: cs.outlineVariant.withValues(alpha: 0.5),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(start: 18),
                            child: MiniStat(
                              value: '${_shipped.length}',
                              label: tr(context, 'شحنوا حاجة', 'shipped'),
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: cs.outlineVariant.withValues(alpha: 0.5),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(start: 18),
                            child: MiniStat(
                              value: '${_leaders.length}',
                              label: tr(context, 'ستريك شغال', 'on a streak'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_working.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHead(
                    tr(context, 'بيشتغلوا على إيه دلوقتي', 'Working on right now'),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 132,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: _working.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) => _WorkingCard(
                        person: _working[index],
                        onTap: () => context.push(
                          '/user/${_working[index]['id']}',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (_shipped.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHead(
                    tr(context, 'شحنوا النهاردة', 'Shipped today'),
                  ),
                ),
                SliverList.separated(
                  itemCount: _shipped.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _ShippedRow(project: _shipped[index]),
                  ),
                ),
              ],
              if (_leaders.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHead(
                    tr(context, 'أطول ستريكات', 'Longest streaks'),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < _leaders.length; i++) ...[
                            if (i > 0) const Hairline(indent: 56),
                            _LeaderRow(
                              rank: i + 1,
                              row: _leaders[i],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (_working.isEmpty && _shipped.isEmpty && _leaders.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, 'النبض فاضي دلوقتي',
                                'Nothing moving yet'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tr(
                              context,
                              'أول ما حد يكتب هو بيشتغل على إيه أو يشحن مشروع، هيظهر هنا.',
                              'As soon as someone says what they are building or '
                                  'ships a project, it shows up here.',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.6,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
    );
  }
}

class _WorkingCard extends StatelessWidget {
  const _WorkingCard({required this.person, required this.onTap});

  final Map<String, dynamic> person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (person['display_name'] as String?) ?? '';
    final username = (person['username'] as String?) ?? '';
    return SizedBox(
      width: 240,
      child: SurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(path: person['avatar_path'] as String?, name: name),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      Text(
                        '@$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            RoleBadge(
              accountType: person['account_type'] as String?,
              specialty: person['specialty'] as String?,
              compact: true,
            ),
            const Spacer(),
            Text(
              (person['current_learning'] as String?) ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShippedRow extends StatelessWidget {
  const _ShippedRow({required this.project});

  final Map<String, dynamic> project;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final owner = project['profiles'];
    final ownerName = owner is Map
        ? ((owner['display_name'] as String?) ?? (owner['username'] as String?) ?? '')
        : '';
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.rocket_launch_rounded,
              size: 18,
              color: cs.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (project['title'] as String?) ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  ownerName.isEmpty
                      ? tr(context, 'مشروع جديد', 'New project')
                      : '$ownerName · ${tr(context, 'شحنه النهاردة', 'shipped today')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurfaceVariant,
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

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({required this.rank, required this.row});

  final int rank;
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final profile = row['profiles'];
    final name = profile is Map
        ? ((profile['display_name'] as String?) ??
            (profile['username'] as String?) ??
            '')
        : '';
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 16, 10),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: rank == 1 ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
          ),
          _Avatar(
            path: profile is Map ? profile['avatar_path'] as String? : null,
            name: name,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
          ),
          Text(
            '${row['current_streak']}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: cs.onSurface,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.local_fire_department_rounded,
            size: 15,
            color: const Color(0xFFF97316).withValues(alpha: 0.9),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({this.path, required this.name, this.size = 34});

  final String? path;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    String? url;
    if (path != null && path!.isNotEmpty) {
      try {
        url = Supabase.instance.client.storage
            .from('avatars')
            .getPublicUrl(path!);
      } catch (_) {
        url = null;
      }
    }
    final initial = name.trim().isEmpty ? '?' : name.trim().substring(0, 1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2.6),
      child: Container(
        width: size,
        height: size,
        color: cs.surfaceContainerHighest,
        alignment: Alignment.center,
        child: url == null
            ? Text(
                initial,
                style: TextStyle(
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              )
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Text(
                  initial,
                  style: TextStyle(
                    fontSize: size * 0.42,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
      ),
    );
  }
}
