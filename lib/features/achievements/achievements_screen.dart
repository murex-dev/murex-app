import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';

/// Achievements: what he earned, and exactly how each locked one is earned.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _all = const [];
  Set<String> _earned = const {};

  SupabaseClient? get _db {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _uid {
    try {
      return _db?.auth.currentUser?.id;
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
    final uid = _uid;
    if (db == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final all = await db
          .from('achievements')
          .select('id, code, title, description, icon_path')
          .order('created_at', ascending: true);
      final mine = uid == null
          ? <dynamic>[]
          : await db
              .from('user_achievements')
              .select('achievement_id, awarded_at')
              .eq('user_id', uid);
      if (!mounted) return;
      setState(() {
        _all = (all as List).cast<Map<String, dynamic>>();
        final mineRows = mine.cast<Map<String, dynamic>>();
        _earned = {
          for (final row in mineRows) row['achievement_id'] as String,
        };
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final earned = _all.where((a) => _earned.contains(a['id'])).toList();
    final locked = _all.where((a) => !_earned.contains(a['id'])).toList();

    return FeaturePage(
      onBack: () => context.pop(),
      kicker: tr(context, 'الإنجازات', 'Achievements'),
      title: tr(context, 'اللي خدته واللي فاضل', 'Earned, and what is left'),
      subtitle: tr(
        context,
        'كل شارة ليها سبب واضح. مفيش شارة بتتاخد بالحظ.',
        'Every badge has a stated reason. None of them are luck.',
      ),
      slivers: _loading
          ? const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SurfaceCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: MiniStat(
                            value: '${earned.length}',
                            label: tr(context, 'شارة خدتها', 'earned'),
                            accent: true,
                          ),
                        ),
                        Expanded(
                          child: MiniStat(
                            value: '${locked.length}',
                            label: tr(context, 'فاضلة', 'locked'),
                          ),
                        ),
                        Expanded(
                          child: MiniStat(
                            value: _all.isEmpty
                                ? '0'
                                : '${(earned.length / _all.length * 100).round()}%',
                            label: tr(context, 'من المجموع', 'of all'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (earned.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHead(tr(context, 'خدتها', 'Earned')),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 94 +
                          (MediaQuery.textScalerOf(context)
                                      .scale(1.0)
                                      .clamp(1.0, 2.0) -
                                  1.0) *
                              45,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _BadgeTile(
                        achievement: earned[index],
                        earned: true,
                      ),
                      childCount: earned.length,
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: SectionHead(tr(context, 'فاضلة', 'Still locked')),
              ),
              if (locked.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      child: Text(
                        tr(
                          context,
                          'خدت كل الشارات الموجودة. اللي بيتضاف جديد هيظهر هنا.',
                          'You have every badge there is. New ones show up here.',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < locked.length; i++) ...[
                            if (i > 0) const Hairline(indent: 62),
                            _LockedRow(achievement: locked[i]),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
    );
  }
}

IconData _glyphFor(String? code) {
  switch (code) {
    case 'first_post':
      return Icons.edit_note_rounded;
    case 'week_streak':
      return Icons.local_fire_department_rounded;
    case 'first_project':
      return Icons.rocket_launch_rounded;
    case 'helper':
      return Icons.volunteer_activism_rounded;
    case 'hundred':
      return Icons.military_tech_rounded;
    case 'verified':
      return Icons.verified_rounded;
    default:
      return Icons.emoji_events_rounded;
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.achievement, required this.earned});

  final Map<String, dynamic> achievement;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: earned
            ? cs.primary.withValues(alpha: 0.08)
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: earned
            ? Border.all(color: cs.primary.withValues(alpha: 0.25))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: earned ? cs.primary : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _glyphFor(achievement['code'] as String?),
              size: 17,
              color: earned ? cs.onPrimary : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: Text(
              (achievement['title'] as String?) ?? '',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LockedRow extends StatelessWidget {
  const _LockedRow({required this.achievement});

  final Map<String, dynamic> achievement;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _glyphFor(achievement['code'] as String?),
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (achievement['title'] as String?) ?? '',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                if ((achievement['description'] as String?)
                        ?.trim()
                        .isNotEmpty ??
                    false) ...[
                  const SizedBox(height: 3),
                  Text(
                    achievement['description'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
