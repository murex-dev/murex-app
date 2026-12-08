import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';

/// Challenges: what is open, what he joined, how far along, what finishing gives.
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _open = const [];
  Map<String, Map<String, dynamic>> _mine = const {};
  final Set<String> _busy = <String>{};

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
      final challenges = await db
          .from('challenges')
          .select('*')
          .eq('is_active', true)
          .order('created_at', ascending: false);
      final mine = uid == null
          ? <dynamic>[]
          : await db
              .from('challenge_participants')
              .select('challenge_id, status, progress, completed_at')
              .eq('user_id', uid);
      if (!mounted) return;
      setState(() {
        _open = (challenges as List).cast<Map<String, dynamic>>();
        final mineRows = mine.cast<Map<String, dynamic>>();
        _mine = {
          for (final row in mineRows) row['challenge_id'] as String: row,
        };
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _join(String challengeId) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return;
    setState(() => _busy.add(challengeId));
    try {
      await db.from('challenge_participants').insert({
        'challenge_id': challengeId,
        'user_id': uid,
        'status': 'joined',
      });
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'مقدرتش أنضم', 'Could not join'))),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(challengeId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final joined = _open
        .where((challenge) => _mine.containsKey(challenge['id']))
        .toList();
    final rest = _open
        .where((challenge) => !_mine.containsKey(challenge['id']))
        .toList();

    return FeaturePage(
      onBack: () => context.pop(),
      kicker: tr(context, 'التحديات', 'Challenges'),
      title: tr(context, 'تحدي واحد كل مرة', 'One challenge at a time'),
      subtitle: tr(
        context,
        'مهام محددة بمدة. اللي بيخلصها بيدخل سجله، وبياخد شارة، والستريك بيكمل.',
        'Fixed tasks with a deadline. Finishing one lands on your record, earns '
            'a badge, and keeps the streak.',
      ),
      slivers: _loading
          ? const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              if (joined.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHead(tr(context, 'شغال عليه', 'In progress')),
                ),
                SliverList.separated(
                  itemCount: joined.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _ChallengeCard(
                      challenge: joined[index],
                      participation: _mine[joined[index]['id']],
                      busy: _busy.contains(joined[index]['id']),
                      onJoin: () => _join(joined[index]['id'] as String),
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: SectionHead(tr(context, 'مفتوح', 'Open')),
              ),
              if (rest.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      child: Text(
                        tr(
                          context,
                          'مفيش تحديات مفتوحة دلوقتي. اللي بيتفتح بيتكتب هنا مع مدته وشرطه.',
                          'No open challenges right now. New ones show up here '
                              'with their length and their rule.',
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
                SliverList.separated(
                  itemCount: rest.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _ChallengeCard(
                      challenge: rest[index],
                      participation: null,
                      busy: _busy.contains(rest[index]['id']),
                      onJoin: () => _join(rest[index]['id'] as String),
                    ),
                  ),
                ),
            ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.participation,
    required this.busy,
    required this.onJoin,
  });

  final Map<String, dynamic> challenge;
  final Map<String, dynamic>? participation;
  final bool busy;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final title = (challenge['title'] as String?) ?? '';
    final description = (challenge['description'] as String?) ?? '';
    final days = (challenge['duration_days'] as int?) ?? 7;
    final progress = (participation?['progress'] as int?) ?? 0;
    final status = (participation?['status'] as String?) ?? '';
    final done = status == 'completed';

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
              ChipPill(
                label: days == 1
                    ? tr(context, 'يوم واحد', '1 day')
                    : tr(context, '$days يوم', '$days days'),
                icon: Icons.timer_outlined,
                tone: PillTone.muted,
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (participation == null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      context,
                      'بتاخد شارة «$title» في سجلك، وستريك اليوم بيكمل',
                      'Earns the “$title” badge on your record and keeps today’s '
                          'streak',
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: busy ? null : onJoin,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: busy
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(cs.onPrimary),
                            ),
                          )
                        : Text(
                            tr(context, 'انضم', 'Join'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: cs.onPrimary,
                            ),
                          ),
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress / 100,
                      minHeight: 5,
                      backgroundColor: cs.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$progress%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ChipPill(
                  label: done
                      ? tr(context, 'خلصته', 'Finished')
                      : tr(context, 'شغال عليه', 'In progress'),
                  icon: done
                      ? Icons.check_circle_rounded
                      : Icons.play_circle_outline_rounded,
                  tone: done ? PillTone.success : PillTone.accent,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
