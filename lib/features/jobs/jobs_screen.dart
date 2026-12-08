import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/fade_slide_in.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Jobs and gigs: where a business owner's need meets a freelancer.
///
/// Reads the `jobs` table. Until the migration that creates it has run on the
/// database the list says so in one calm line instead of failing, and posting
/// stays available because trying costs nothing.
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  Future<List<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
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
      return [];
    }
  }

  String _t(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  Future<void> _openForm() async {
    final created = await context.push<bool>('/jobs/new');
    if (created == true && mounted) setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = Supabase.instance.client.auth.currentUser != null;

    return Scaffold(
      backgroundColor: AppColors.lightTint,
      appBar: AppBar(
        title: Text(_t('الفرص والمشاريع', 'Jobs & gigs')),
        actions: [
          if (signedIn)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: _openForm,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(_t('انشر فرصة', 'Post a job')),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final next = _load();
          setState(() => _future = next);
          await next;
        },
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingSkeleton();
            }
            final rows = snapshot.data ?? const <Map<String, dynamic>>[];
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
              itemCount: rows.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                // the list ends on purpose, so a short list does not trail
                // off into bare background
                if (index == rows.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.work_outline_rounded,
                            size: 14, color: Color(0xFFB6BECD)),
                        const SizedBox(width: 6),
                        Text(
                          _t('وصلت لآخر الفرص المتاحة', 'You have seen every job'),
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
                return FadeSlideIn(
                  index: index,
                  child: _JobCard(
                  job: rows[index],
                  onTap: () => context.push('/jobs/${rows[index]['id']}').then(
                      (_) => mounted ? setState(() => _future = _load()) : null),
                ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// One job as it is stored: what is needed, for how much, for how long.
class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.onTap});

  final Map<String, dynamic> job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (job['title'] as String?)?.trim() ?? '';
    final description = (job['description'] as String?)?.trim() ?? '';
    final specialty = (job['specialty'] as String?)?.trim() ?? '';
    final budget = int.tryParse('${job['budget'] ?? ''}');
    final duration = int.tryParse('${job['duration'] ?? ''}');
    final client = job['profiles'];
    final clientName = client is Map
        ? ((client['display_name'] ?? client['username'] ?? '').toString())
        : '';
    final city = client is Map ? (client['city']?.toString() ?? '') : '';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.lightTintBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1B2130),
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Color(0xFF5B6478)),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              [
                if (clientName.isNotEmpty) clientName,
                if (city.isNotEmpty) city,
                if (specialty.isNotEmpty) specialtyLabel(specialty),
              ].join(' · '),
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (budget != null)
                  Text(
                    moneyLabel(budget),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                const Spacer(),
                if (duration != null)
                  Text(
                    duration == 1 ? 'يوم واحد' : '$duration يوم',
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF8A93A8)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The specialty the database stores, said the way a person says it.
String specialtyLabel(String key) {
  switch (key) {
    case 'developer':
      return 'تطوير';
    case 'designer':
      return 'تصميم';
    case 'marketing':
      return 'تسويق';
    case 'content':
      return 'محتوى';
    default:
      return key;
  }
}

/// 10000 -> 10,000 ج.م
String moneyLabel(int? amount) {
  if (amount == null) return '';
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '${buffer.toString()} ج.م';
}
