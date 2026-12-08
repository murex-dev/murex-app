import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Bilingual copy that does not live in the shared localizations file yet.
String _t(BuildContext context, String ar, String en) =>
    AppLocalizations.of(context).isArabic ? ar : en;

/// Challenges (spec §21): simple, shareable challenges with the user's own
/// state and progress.
///
/// Reads `challenges` (active only) and `challenge_participants`. Joining
/// inserts the user's own row; progress is the only column the client may
/// update (the column grant in the database allows nothing else); marking a
/// challenge completed goes through the `complete_challenge` RPC so the badge
/// is awarded by the server, never by the app.
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _Challenge {
  const _Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.requirements,
    required this.durationDays,
  });

  final String id;
  final String title;
  final String description;
  final String requirements;
  final int durationDays;
}

class _Participation {
  const _Participation({
    required this.status,
    required this.progress,
  });

  final String status;
  final int progress;

  bool get isCompleted => status == 'completed';
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  Future<List<_Challenge>>? _future;
  Map<String, _Participation> _mine = <String, _Participation>{};
  final Set<String> _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<List<_Challenge>> _load() async {
    final userId = AuthService().currentUser?.id;
    final rows = await SupabaseService.client
        .from('challenges')
        .select()
        .eq('is_active', true)
        .order('created_at', ascending: false);

    final challenges = (rows as List).map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      final rawDuration = map['duration_days'];
      return _Challenge(
        id: map['id'].toString(),
        title: (map['title'] ?? '').toString(),
        description: (map['description'] ?? '').toString(),
        requirements: (map['requirements'] ?? '').toString(),
        durationDays:
            rawDuration is int ? rawDuration : int.tryParse('$rawDuration') ?? 0,
      );
    }).toList();

    if (userId != null) {
      final mineRows = await SupabaseService.client
          .from('challenge_participants')
          .select()
          .eq('user_id', userId);
      _mine = <String, _Participation>{};
      for (final row in (mineRows as List)) {
        final map = Map<String, dynamic>.from(row as Map);
        _mine[map['challenge_id'].toString()] = _Participation(
          status: (map['status'] ?? 'joined').toString(),
          progress: _asInt(map['progress']),
        );
      }
    }
    return challenges;
  }

  static int _asInt(dynamic raw) =>
      raw is int ? raw : int.tryParse('$raw') ?? 0;

  Future<void> _run(String challengeId, Future<void> Function() action) async {
    if (_busy.contains(challengeId)) return;
    setState(() => _busy.add(challengeId));
    try {
      await action();
      if (mounted) _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(context, 'تعذر تنفيذ الطلب', 'The request did not go through'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(challengeId));
    }
  }

  Future<void> _join(String challengeId) async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    await _run(challengeId, () async {
      await SupabaseService.client.from('challenge_participants').insert({
        'challenge_id': challengeId,
        'user_id': userId,
      });
    });
  }

  Future<void> _leave(String challengeId) async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    await _run(challengeId, () async {
      await SupabaseService.client
          .from('challenge_participants')
          .delete()
          .eq('challenge_id', challengeId)
          .eq('user_id', userId);
    });
  }

  Future<void> _setProgress(String challengeId, int progress) async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    await _run(challengeId, () async {
      await SupabaseService.client
          .from('challenge_participants')
          .update({'progress': progress})
          .eq('challenge_id', challengeId)
          .eq('user_id', userId);
    });
  }

  Future<void> _complete(String challengeId) async {
    await _run(challengeId, () async {
      await SupabaseService.client
          .rpc('complete_challenge', params: {'p_challenge': challengeId});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_t(context, 'التحديات', 'Challenges'))),
      body: FutureBuilder<List<_Challenge>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: _t(context, 'تعذر تحميل التحديات', 'Could not load challenges'),
              subtitle: AppLocalizations.of(context).retry,
            );
          }
          final challenges = snapshot.data ?? const <_Challenge>[];
          if (challenges.isEmpty) {
            return EmptyState(
              icon: Icons.flag_outlined,
              title: _t(context, 'لا توجد تحديات حاليًا', 'No challenges right now'),
              subtitle: _t(
                context,
                'التحديات تُضاف من فريق MuRex وتظهر هنا فور نشرها.',
                'Challenges are published by the MuRex team and appear here.',
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: challenges.length,
              itemBuilder: (context, index) {
                final challenge = challenges[index];
                return _ChallengeCard(
                  challenge: challenge,
                  participation: _mine[challenge.id],
                  busy: _busy.contains(challenge.id),
                  onJoin: () => _join(challenge.id),
                  onLeave: () => _leave(challenge.id),
                  onProgress: (value) => _setProgress(challenge.id, value),
                  onComplete: () => _complete(challenge.id),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ChallengeCard extends StatefulWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.participation,
    required this.busy,
    required this.onJoin,
    required this.onLeave,
    required this.onProgress,
    required this.onComplete,
  });

  final _Challenge challenge;
  final _Participation? participation;
  final bool busy;
  final VoidCallback onJoin;
  final VoidCallback onLeave;
  final ValueChanged<int> onProgress;
  final VoidCallback onComplete;

  @override
  State<_ChallengeCard> createState() => _ChallengeCardState();
}

class _ChallengeCardState extends State<_ChallengeCard> {
  double? _draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final participation = widget.participation;
    final progress =
        _draft ?? (participation?.progress.toDouble() ?? 0.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.challenge.title,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (widget.challenge.durationDays > 0)
                  Chip(
                    label: Text(
                      _t(
                        context,
                        '${widget.challenge.durationDays} يوم',
                        '${widget.challenge.durationDays} days',
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (widget.challenge.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(widget.challenge.description),
            ],
            if (widget.challenge.requirements.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                widget.challenge.requirements,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (participation == null)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: widget.busy ? null : widget.onJoin,
                  child: Text(_t(context, 'انضم للتحدي', 'Join challenge')),
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _statusLabel(context, participation),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: participation.isCompleted
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text('${progress.round()}%'),
                ],
              ),
              if (!participation.isCompleted)
                Slider(
                  value: progress.clamp(0, 100),
                  max: 100,
                  divisions: 20,
                  label: '${progress.round()}%',
                  onChanged: widget.busy
                      ? null
                      : (value) => setState(() => _draft = value),
                  onChangeEnd: (value) {
                    setState(() => _draft = null);
                    widget.onProgress(value.round());
                  },
                ),
              Row(
                children: [
                  if (!participation.isCompleted)
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: widget.busy ? null : widget.onComplete,
                        child: Text(_t(context, 'أكملت التحدي', 'I finished it')),
                      ),
                    ),
                  if (!participation.isCompleted) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.busy ? null : widget.onLeave,
                      child: Text(_t(context, 'انسحاب', 'Leave')),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _statusLabel(BuildContext context, _Participation participation) {
    switch (participation.status) {
      case 'completed':
        return _t(context, 'مكتمل ✓', 'Completed ✓');
      case 'in_progress':
        return _t(context, 'قيد التنفيذ', 'In progress');
      case 'abandoned':
        return _t(context, 'منسحب', 'Left');
      default:
        return _t(context, 'منضم', 'Joined');
    }
  }
}
