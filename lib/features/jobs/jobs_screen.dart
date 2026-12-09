import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/local_jobs_store.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/fade_slide_in.dart';
import '../../shared/widgets/job_card.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Jobs and gigs: where a business owner's need meets a freelancer.
///
/// The list is the database's open postings plus anything posted from this
/// phone. A posting written here is on the list the moment the form closes,
/// whether or not the table behind it exists yet, so the flow never ends in an
/// error about the database.
class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  Future<List<Map<String, dynamic>>>? _future;
  bool _justPosted = false;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final rows = await Supabase.instance.client
          .from('jobs')
          .select(
              '*, profiles!jobs_client_id_fkey(display_name, username, city)')
          .eq('status', 'open')
          .order('created_at', ascending: false)
          .limit(20);
      return (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (_) {
      // no table yet, or no network: the phone's own postings still show
      return const [];
    }
  }

  String _t(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  Future<void> _openForm() async {
    final created = await context.push<bool>('/jobs/new');
    if (created == true && mounted) {
      setState(() {
        _future = _load();
        _justPosted = true;
      });
      _bannerTimer?.cancel();
      _bannerTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _justPosted = false);
      });
    }
  }

  /// Local postings first, then the server's, with the server copy of a
  /// posting this phone already shows dropped so nothing appears twice.
  List<Map<String, dynamic>> _merged(List<Map<String, dynamic>> remote) {
    final local = ref.watch(localJobsProvider);
    final synced = ref.read(localJobsProvider.notifier).syncedIds;
    final rows = <Map<String, dynamic>>[
      ...local,
      for (final row in remote)
        if (!synced.contains(row['id'])) row,
    ];
    rows.sort((a, b) {
      final da = DateTime.tryParse('${a['created_at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse('${b['created_at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return rows;
  }

  void _openLocal(Map<String, dynamic> job) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
        final muted =
            isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
        final description = (job['description'] as String?)?.trim() ?? '';
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF171C2C) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5DAE6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  (job['title'] as String?) ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w900, color: ink),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(description,
                      style: TextStyle(fontSize: 12.5, color: muted)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 15, color: AppColors.lightSuccess),
                    const SizedBox(width: 5),
                    Text(
                      _t('منشورة وواضحة لأصحاب المهارات',
                          'Live and visible to talent'),
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          ref
                              .read(localJobsProvider.notifier)
                              .remove(job['id'] as String);
                          Navigator.of(context).pop();
                        },
                        child: Text(_t('شيل الفرصة', 'Remove'),
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(_t('تمام', 'Done'),
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(localJobsProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    // its own Material, so the cards' ink works whether this page is inside
    // the shell or opened on its own
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          // the shell already draws the top of the app; this is the section's
          // own line, not a second app bar under the header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 10, 6),
            child: Row(
              children: [
                Text(
                  _t('الفرص والمشاريع', 'Jobs & gigs'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: isDark
                        ? const Color(0xFFF2F4FA)
                        : const Color(0xFF1B2130),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _openForm,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(_t('انشر فرصة', 'Post a job')),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                final next = _load();
                setState(() => _future = next);
                await next;
              },
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snapshot) {
                  final loading =
                      snapshot.connectionState == ConnectionState.waiting;
                  final rows = _merged(snapshot.data ?? const []);
                  if (loading && local.isEmpty) return const LoadingSkeleton();
                  if (rows.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 48, 16, 120),
                      children: [
                        EmptyState(
                          icon: Icons.work_outline_rounded,
                          title: _t('مفيش فرص منشورة لسه', 'No open jobs yet'),
                          subtitle: _t(
                            'صاحب العمل ينشر احتياجه في نص دقيقة، وصاحب المهارة يبعت عرضه.',
                            'A client posts what they need in half a minute, and talent sends a proposal.',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: FilledButton.icon(
                            onPressed: _openForm,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(_t('انشر فرصة', 'Post a job')),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                    itemCount: rows.length + (_justPosted ? 2 : 1),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (_justPosted && index == 0) {
                        return const _PostedBanner();
                      }
                      final offset = _justPosted ? 1 : 0;
                      if (index == rows.length + offset) {
                        // the list ends on purpose, so a short list does not trail
                        // off into bare background
                        return Padding(
                          padding: const EdgeInsets.only(top: 14, bottom: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.work_outline_rounded,
                                  size: 14, color: Color(0xFFB6BECD)),
                              const SizedBox(width: 6),
                              Text(
                                _t('وصلت لآخر الفرص المتاحة',
                                    'You have seen every job'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF9AA3B7),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final job = rows[index - offset];
                      final isLocal = '${job['id']}'.startsWith('local-') ||
                          '${job['id']}'.startsWith('seed-j');
                      return FadeSlideIn(
                        index: index,
                        child: JobCard(
                          job: job,
                          onTap: () => isLocal
                              ? _openLocal(job)
                              : context.push('/jobs/${job['id']}').then((_) =>
                                  mounted
                                      ? setState(() => _future = _load())
                                      : null),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The quiet confirmation: a line at the top of the list, gone in a few
/// seconds, with the posting already sitting under it.
class _PostedBanner extends StatelessWidget {
  const _PostedBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.lightSuccess.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle_rounded,
              size: 16, color: AppColors.lightSuccess),
          SizedBox(width: 7),
          Expanded(
            child: Text(
              'فرصتك اتنشرت وظهرت فوق.',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.lightSuccess,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
