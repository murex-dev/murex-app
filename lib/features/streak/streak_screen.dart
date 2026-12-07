import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Bilingual copy that does not live in the shared localizations file yet.
String _t(BuildContext context, String ar, String en) =>
    AppLocalizations.of(context).isArabic ? ar : en;

/// Daily streak (spec §12): current streak, best streak, last activity and a
/// short activity history.
///
/// Everything here is read-only on purpose. `streaks` and `streak_activities`
/// have no client write path: the database increments the streak from real
/// activity, once per local day, using the timezone stored on the row. Changing
/// the phone clock does nothing.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakData {
  const _StreakData({
    required this.current,
    required this.best,
    required this.lastActivity,
    required this.timezone,
    required this.activeDays,
  });

  final int current;
  final int best;
  final DateTime? lastActivity;
  final String timezone;
  final Set<String> activeDays;
}

String _dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class _StreakScreenState extends State<StreakScreen> {
  Future<_StreakData?>? _future;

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

  Future<_StreakData?> _load() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return null;

    final streakRow = await SupabaseService.client
        .from('streaks')
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    final since = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 35))
        .toIso8601String()
        .split('T')
        .first;
    final activityRows = await SupabaseService.client
        .from('streak_activities')
        .select('activity_date')
        .eq('user_id', userId)
        .gte('activity_date', since);

    final activeDays = <String>{
      for (final row in (activityRows as List))
        (Map<String, dynamic>.from(row as Map)['activity_date'] ?? '').toString(),
    };

    if (streakRow == null) {
      return _StreakData(
        current: 0,
        best: 0,
        lastActivity: null,
        timezone: '',
        activeDays: activeDays,
      );
    }

    final rawCurrent = streakRow['current_streak'];
    final rawBest = streakRow['best_streak'];
    return _StreakData(
      current: rawCurrent is int ? rawCurrent : int.tryParse('$rawCurrent') ?? 0,
      best: rawBest is int ? rawBest : int.tryParse('$rawBest') ?? 0,
      lastActivity: DateTime.tryParse('${streakRow['last_activity_date']}'),
      timezone: (streakRow['timezone'] ?? '').toString(),
      activeDays: activeDays,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.currentStreak)),
      body: FutureBuilder<_StreakData?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: _t(context, 'تعذر تحميل النشاط', 'Could not load your streak'),
              subtitle: l10n.retry,
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return EmptyState(
              icon: Icons.local_fire_department_outlined,
              title: _t(context, 'سجّل الدخول لعرض نشاطك', 'Sign in to see your streak'),
              subtitle: _t(
                context,
                'السلسلة مرتبطة بحسابك.',
                'Your streak belongs to your account.',
              ),
            );
          }

          final days = List<DateTime>.generate(
            28,
            (index) => DateTime.now().subtract(Duration(days: 27 - index)),
          );

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_fire_department,
                          size: 48,
                          color: data.current > 0
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${data.current}',
                                style: theme.textTheme.displaySmall,
                              ),
                              Text(
                                _t(
                                  context,
                                  data.current == 1
                                      ? 'يوم متتابع'
                                      : 'أيام متتابعة',
                                  data.current == 1 ? 'day in a row' : 'days in a row',
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              l10n.bestStreak,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              '${data.best}',
                              style: theme.textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(context, 'آخر 28 يومًا', 'Last 28 days'),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: days.map((day) {
                            final active = data.activeDays.contains(_dayKey(day));
                            return Tooltip(
                              message: _dayKey(day),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  color: active
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          data.lastActivity == null
                              ? _t(
                                  context,
                                  'لا يوجد نشاط مسجل بعد.',
                                  'No activity recorded yet.',
                                )
                              : _t(
                                  context,
                                  'آخر نشاط: ${_dayKey(data.lastActivity!)}',
                                  'Last activity: ${_dayKey(data.lastActivity!)}',
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (data.timezone.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _t(
                              context,
                              'يُحسب اليوم بتوقيت ${data.timezone}',
                              'Days are counted in ${data.timezone}',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(context, 'إيه اللي يزوّد السلسلة؟', 'What keeps the streak going?'),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _t(
                            context,
                            'منشور جديد، مشاركة داخل دائرة، محطة في خطك الزمني، أو المشاركة في تحدٍ. فتح التطبيق وحده لا يُحسب.',
                            'A new post, a circle post, a timeline milestone, or joining a challenge. Opening the app alone does not count.',
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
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
