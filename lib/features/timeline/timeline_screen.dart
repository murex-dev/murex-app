import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';

/// Timeline: the user's own record. What they shipped, in order, on one rail.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _events = const [];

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
    if (db == null || uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final rows = await db
          .from('timeline_events')
          .select('id, kind, title, description, event_date, is_public')
          .eq('user_id', uid)
          .filter('deleted_at', 'is', null)
          .order('event_date', ascending: false)
          .limit(60);
      if (!mounted) return;
      setState(() {
        _events = (rows as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final event in _events) {
      final raw = event['event_date'] as String?;
      final date = raw == null ? null : DateTime.tryParse(raw);
      final key = date == null
          ? tr(context, 'أقدم', 'Earlier')
          : _monthLabel(context, date);
      grouped.putIfAbsent(key, () => []).add(event);
    }

    return FeaturePage(
      onBack: () => context.pop(),
      kicker: tr(context, 'التايم لاين', 'Timeline'),
      title: tr(context, 'سجلك', 'Your record'),
      subtitle: tr(
        context,
        'كل حاجة عملتها، بالترتيب. ده اللي بيتقال عنك لما حد يدخل ملفك.',
        'Everything you did, in order. This is what your profile says about you.',
      ),
      slivers: _loading
          ? const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : _events.isEmpty
              ? [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(context, 'السجل لسه فاضي', 'Nothing recorded yet'),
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
                                'أول مشروع تنشره، أول شهادة تاخدها، أول تحدي تخلصه، كلهم بيتكتبوا هنا لوحدهم.',
                                'Your first shipped project, your first badge, your '
                                    'first finished challenge: they all land here.',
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
                ]
              : [
                  for (final entry in grouped.entries) ...[
                    SliverToBoxAdapter(child: SectionHead(entry.key)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: SurfaceCard(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            16,
                            6,
                            16,
                            6,
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < entry.value.length; i++)
                                _EventRow(
                                  event: entry.value[i],
                                  first: i == 0,
                                  last: i == entry.value.length - 1,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
    );
  }

  static String _monthLabel(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final months = tr(
      context,
      'يناير,فبراير,مارس,أبريل,مايو,يونيو,يوليو,أغسطس,سبتمبر,أكتوبر,نوفمبر,ديسمبر',
      'January,February,March,April,May,June,July,August,September,October,November,December',
    ).split(',');
    final name = months[date.month - 1];
    return date.year == now.year ? name : '$name ${date.year}';
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.first,
    required this.last,
  });

  final Map<String, dynamic> event;
  final bool first;
  final bool last;

  static const _icons = <String, IconData>{
    'first_line_of_code': Icons.code_rounded,
    'first_project': Icons.folder_outlined,
    'first_published_project': Icons.rocket_launch_rounded,
    'first_team': Icons.groups_rounded,
    'first_challenge': Icons.flag_rounded,
    'new_skill': Icons.auto_awesome_rounded,
    'project_completed': Icons.task_alt_rounded,
    'learning_milestone': Icons.school_rounded,
    'custom': Icons.push_pin_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = _icons[(event['kind'] as String?) ?? 'custom'] ??
        Icons.push_pin_outlined;
    final date = DateTime.tryParse((event['event_date'] as String?) ?? '');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 1.5,
                height: 12,
                color: first ? Colors.transparent : cs.outlineVariant,
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: cs.primary),
              ),
              Expanded(
                child: Container(
                  width: 1.5,
                  color: last ? Colors.transparent : cs.outlineVariant,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 12, 0, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (event['title'] as String?) ?? '',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (date != null)
                        Text(
                          _relative(context, date),
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  if ((event['description'] as String?)?.trim().isNotEmpty ??
                      false) ...[
                    const SizedBox(height: 4),
                    Text(
                      event['description'] as String,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (event['is_public'] == false) ...[
                    const SizedBox(height: 8),
                    const ChipPill(
                      label: 'خاص',
                      icon: Icons.lock_outline_rounded,
                      tone: PillTone.muted,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _relative(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(date.year, date.month, date.day))
        .inDays;
    if (days <= 0) return tr(context, 'النهاردة', 'today');
    if (days == 1) return tr(context, 'امبارح', 'yesterday');
    if (days < 7) return tr(context, 'من $days أيام', '$days days ago');
    if (days < 30) {
      final weeks = days ~/ 7;
      return weeks == 1
          ? tr(context, 'من أسبوع', 'a week ago')
          : tr(context, 'من $weeks أسابيع', '$weeks weeks ago');
    }
    if (days < 365) {
      final months = days ~/ 30;
      return months == 1
          ? tr(context, 'من شهر', 'a month ago')
          : tr(context, 'من $months شهور', '$months months ago');
    }
    final years = days ~/ 365;
    return years == 1
        ? tr(context, 'من سنة', 'a year ago')
        : tr(context, 'من $years سنين', '$years years ago');
  }
}
