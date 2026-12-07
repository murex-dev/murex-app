import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Bilingual helper for the strings this screen needs that the shared
/// localizations file does not carry yet (that file lives in core/, which is
/// owned by the app scaffold, so new copy stays inside the feature).
String _t(BuildContext context, String ar, String en) =>
    AppLocalizations.of(context).isArabic ? ar : en;

/// Daily Pulse (spec §15): one question per day, options, one vote per user.
///
/// Reads `daily_pulses` / `daily_pulse_options` / `daily_pulse_votes` and the
/// `pulse_results` RPC (totals only — the votes table is readable by its owner
/// only, so who voted for what is never exposed).
class PulseScreen extends StatefulWidget {
  const PulseScreen({super.key});

  @override
  State<PulseScreen> createState() => _PulseScreenState();
}

class _PulseOption {
  const _PulseOption({
    required this.id,
    required this.label,
    required this.votes,
  });

  final String id;
  final String label;
  final int votes;
}

class _PulseData {
  const _PulseData({
    required this.id,
    required this.question,
    required this.options,
    required this.myOptionId,
  });

  final String id;
  final String question;
  final List<_PulseOption> options;
  final String? myOptionId;

  bool get hasVoted => myOptionId != null;
  int get totalVotes => options.fold<int>(0, (sum, o) => sum + o.votes);
}

class _PulseScreenState extends State<PulseScreen> {
  Future<_PulseData?>? _future;
  bool _voting = false;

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

  Future<_PulseData?> _load() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return null;

    final pulseRows = await SupabaseService.client
        .from('daily_pulses')
        .select()
        .eq('is_active', true)
        .order('pulse_date', ascending: false)
        .limit(1);

    final pulses = (pulseRows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    if (pulses.isEmpty) return null;

    final pulse = pulses.first;
    final pulseId = pulse['id'].toString();

    final resultRows = await SupabaseService.client
        .rpc('pulse_results', params: {'p_pulse': pulseId});

    final options = (resultRows as List).map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      final rawVotes = map['votes'];
      return _PulseOption(
        id: map['option_id'].toString(),
        label: (map['label'] ?? '').toString(),
        votes: rawVotes is int ? rawVotes : int.tryParse('$rawVotes') ?? 0,
      );
    }).toList();

    final mine = await SupabaseService.client
        .from('daily_pulse_votes')
        .select()
        .eq('pulse_id', pulseId)
        .eq('user_id', userId)
        .maybeSingle();

    return _PulseData(
      id: pulseId,
      question: (pulse['question'] ?? '').toString(),
      options: options,
      myOptionId: mine?['option_id']?.toString(),
    );
  }

  Future<void> _vote(String pulseId, String optionId) async {
    final userId = AuthService().currentUser?.id;
    if (userId == null || _voting) return;
    setState(() => _voting = true);
    try {
      await SupabaseService.client.from('daily_pulse_votes').insert({
        'pulse_id': pulseId,
        'user_id': userId,
        'option_id': optionId,
      });
      if (mounted) _reload();
    } catch (_) {
      if (mounted) {
        // A duplicate vote is rejected by the primary key, so reloading shows
        // the result the database already holds instead of a broken screen.
        _reload();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(context, 'لم يتم تسجيل التصويت', 'Your vote was not saved'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyPulse)),
      body: FutureBuilder<_PulseData?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return _MessageState(
              icon: Icons.cloud_off_outlined,
              title: _t(context, 'تعذر تحميل السؤال', 'Could not load the question'),
              subtitle: _t(
                context,
                'تأكد من الاتصال ثم أعد المحاولة',
                'Check your connection and try again',
              ),
              actionLabel: l10n.retry,
              onAction: _reload,
            );
          }

          final data = snapshot.data;
          if (data == null || data.options.isEmpty) {
            return _MessageState(
              icon: Icons.how_to_vote_outlined,
              title: _t(context, 'لا يوجد سؤال اليوم', 'No question today'),
              subtitle: _t(
                context,
                'سؤال واحد كل يوم، يعود غدًا',
                'One question a day. It comes back tomorrow.',
              ),
              actionLabel: l10n.retry,
              onAction: _reload,
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(context, 'سؤال اليوم', "Today's question"),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          data.question,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        ...data.options.map(
                          (option) => _OptionTile(
                            option: option,
                            totalVotes: data.totalVotes,
                            showResults: data.hasVoted,
                            isMine: data.myOptionId == option.id,
                            onTap: data.hasVoted || _voting
                                ? null
                                : () => _vote(data.id, option.id),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          data.hasVoted
                              ? _t(
                                  context,
                                  '${data.totalVotes} مشارك',
                                  '${data.totalVotes} participants',
                                )
                              : _t(
                                  context,
                                  'اختر إجابة واحدة، لا يمكن التغيير بعد التصويت',
                                  'Pick one answer. It cannot be changed once cast.',
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.totalVotes,
    required this.showResults,
    required this.isMine,
    required this.onTap,
  });

  final _PulseOption option;
  final int totalVotes;
  final bool showResults;
  final bool isMine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = totalVotes == 0 ? 0.0 : option.votes / totalVotes;
    final percent = (ratio * 100).round();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isMine
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: isMine ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isMine
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: isMine
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(option.label)),
                  if (showResults)
                    Text(
                      '$percent%',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              ),
              if (showResults) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: EmptyState(icon: icon, title: title, subtitle: subtitle),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: TextButton(onPressed: onAction, child: Text(actionLabel)),
        ),
      ],
    );
  }
}
