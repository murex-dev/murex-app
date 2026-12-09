import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';

/// Streak: the centre of the product, not a side feature.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  bool _loading = true;
  int _current = 0;
  int _best = 0;
  DateTime? _last;
  final Set<String> _activeDays = <String>{};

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

  static String _key(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final now = DateTime.now();
      final first = DateTime(now.year, now.month, 1);
      final streak = await db
          .from('streaks')
          .select('*')
          .eq('user_id', uid)
          .maybeSingle();
      final activities = await db
          .from('streak_activities')
          .select('activity_date')
          .eq('user_id', uid)
          .gte('activity_date', _key(first));
      if (!mounted) return;
      setState(() {
        _current = (streak?['current_streak'] as int?) ?? 0;
        final bestRow = (streak?['best_streak'] as int?) ?? 0;
        // The database keeps best >= current; never show a contradiction.
        _best = bestRow < _current ? _current : bestRow;
        final lastRaw = streak?['last_activity_date'] as String?;
        _last = lastRaw == null ? null : DateTime.tryParse(lastRaw);
        _activeDays
          ..clear()
          ..addAll(
            (activities as List)
                .map((row) => row['activity_date'] as String)
                .toSet(),
          );
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _doneToday => _last != null && _key(_last!) == _key(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final hoursLeft = 24 - now.hour;

    return FeaturePage(
      onBack: () => context.pop(),
      kicker: tr(context, 'الستريك', 'Streak'),
      title: tr(context, 'كل يوم بتكمّل فيه', 'Every day you keep going'),
      subtitle: tr(
        context,
        'الستريك مش رقم في الجنب. هو إثبات إنك شغال، والشبكة كلها شايفاه.',
        'The streak is not a number in the corner. It is proof you are working, '
            'and the network sees it.',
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
                  child: _HeroCard(
                    current: _current,
                    best: _best,
                    doneToday: _doneToday,
                    hoursLeft: hoursLeft,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SectionHead(tr(context, 'الشهر ده', 'This month')),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SurfaceCard(
                    child: _MonthGrid(
                      month: now,
                      activeDays: _activeDays,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SectionHead(tr(context, 'المحطات', 'Milestones')),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final milestone in const [
                          (7, 'أول أسبوع كامل', 'First full week', 'badge_week'),
                          (30, 'شهر متواصل', 'A full month', 'badge_month'),
                          (100, 'مية يوم', '100 days', 'badge_hundred'),
                          (365, 'سنة كاملة', 'A full year', 'badge_year'),
                        ]) ...[
                          _MilestoneRow(
                            days: milestone.$1,
                            title: tr(context, milestone.$2, milestone.$3),
                            current: _current,
                            best: _best,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SectionHead(tr(context, 'إيه اللي بيكسره', 'What breaks it')),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            context,
                            'يوم كامل بيعدي من غير أي نشاط في الشبكة بيكسر الستريك.',
                            'A full day with no activity in the network breaks it.',
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.65,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final line in [
                          tr(context, 'بوست أو تعليق في الدواير', 'A post or a comment in a circle'),
                          tr(context, 'حدث في التايم لاين', 'An event on your timeline'),
                          tr(context, 'تحدي خلصته أو خطوة فيه', 'A challenge finished, or a step in one'),
                          tr(context, 'إنجاز جديد', 'A new achievement'),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: cs.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    line,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.current,
    required this.best,
    required this.doneToday,
    required this.hoursLeft,
  });

  final int current;
  final int best;
  final bool doneToday;
  final int hoursLeft;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 170,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(170, 170),
                  painter: _RingPainter(
                    // The ring fills toward the next milestone, so it always
                    // means something: how far the current streak has to go.
                    progress: (current % 7) / 7 == 0 && current > 0
                        ? 1
                        : (current % 7) / 7,
                    color: cs.primary,
                    track: cs.surfaceContainerHighest,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$current',
                          style: TextStyle(
                            fontSize: 46,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: cs.onSurface,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.local_fire_department_rounded,
                            size: 20,
                            color: Color(0xFFF97316),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(context, 'يوم متواصل', 'day streak'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: MiniStat(
                  value: '$best',
                  label: tr(context, 'أطول ستريك', 'best ever'),
                ),
              ),
              Expanded(
                child: MiniStat(
                  value: doneToday
                      ? tr(context, 'متسجل', 'done')
                      : tr(context, 'فاضل $hoursLeft س', '${hoursLeft}h left'),
                  label: tr(context, 'النهاردة', 'today'),
                  accent: doneToday,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.activeDays});

  final DateTime month;
  final Set<String> activeDays;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Sunday-first grid; Dart's weekday is 1=Mon..7=Sun.
    final leading = (first.weekday + 1) % 7;
    final today = DateTime.now();
    final weeks = ((leading + daysInMonth) / 7).ceil();
    // Arabic weeks start on Saturday: س ح ن ث ر خ ج.
    final weekdays = [
      tr(context, 'س', 'S'),
      tr(context, 'ح', 'S'),
      tr(context, 'ن', 'M'),
      tr(context, 'ث', 'T'),
      tr(context, 'ر', 'W'),
      tr(context, 'خ', 'T'),
      tr(context, 'ج', 'F'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final day in weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Column(
          children: [
            for (var week = 0; week < weeks; week++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    for (var slot = 0; slot < 7; slot++)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final day = week * 7 + slot - leading + 1;
                            if (day < 1 || day > daysInMonth) {
                              return const SizedBox(height: 36);
                            }
                            return SizedBox(
                              height: 36,
                              child: Center(
                                child: _DayCell(
                                  day: day,
                                  active: activeDays.contains(
                                    '${month.year}-${month.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
                                  ),
                                  isToday: month.year == today.year &&
                                      month.month == today.month &&
                                      day == today.day,
                                  isFuture: DateTime(month.year, month.month, day)
                                      .isAfter(DateTime(
                                          today.year, today.month, today.day)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.active,
    required this.isToday,
    required this.isFuture,
  });

  final int day;
  final bool active;
  final bool isToday;
  final bool isFuture;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = active
        ? cs.primary
        : isFuture
            ? Colors.transparent
            : cs.surfaceContainerHighest;
    final fg = active
        ? cs.onPrimary
        : isFuture
            ? cs.outlineVariant
            : cs.onSurfaceVariant;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: isToday
            ? Border.all(color: cs.primary, width: 1.5)
            : null,
      ),
      child: Text(
        '$day',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: active || isToday ? FontWeight.w700 : FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.days,
    required this.title,
    required this.current,
    required this.best,
  });

  final int days;
  final String title;
  final int current;
  final int best;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reached = current >= days || best >= days;
    final progress = (current / days).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: reached
                  ? cs.primary.withValues(alpha: 0.12)
                  : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              reached ? Icons.emoji_events_rounded : Icons.lock_outline_rounded,
              size: 17,
              color: reached ? cs.primary : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: cs.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            reached ? tr(context, 'وصلته', 'earned') : '$current/$days',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: reached ? cs.primary : cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
