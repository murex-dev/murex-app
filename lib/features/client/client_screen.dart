import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/pilot_seed.dart';
import '../../core/data/local_jobs_store.dart';
import '../../core/data/boost_store.dart';
import '../../core/data/marketplace_repository.dart';
import '../../core/data/entitlements.dart';
import '../../core/data/talent_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/favourites_provider.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/fade_slide_in.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/talent_card.dart';
import '../../shared/widgets/verified_badge.dart';
import '../../core/widgets/forward_chevron.dart';

/// بشغّل: the surface for the person who needs work done.
///
/// The list is the product: people ranked by the signals a client can trust
/// (verification, rating, finished work, and how long they have kept going),
/// with the shortlist one tap away and the posting action always in reach.
class ClientScreen extends ConsumerStatefulWidget {
  const ClientScreen({super.key});

  @override
  ConsumerState<ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends ConsumerState<ClientScreen> {
  final _repo = const TalentRepository();
  Future<List<PilotTalent>>? _talentFuture;
  Future<List<Map<String, dynamic>>>? _myPosts;
  int _segment = 0;
  bool _verifiedOnly = false;
  final Set<String> _requested = {};
  final _market = const MarketplaceRepository();

  @override
  void initState() {
    super.initState();
    _talentFuture = _repo.loadTalent();
    _myPosts = _market.myOpportunities();
  }

  /// Who applied to one of my opportunities. The database answers this one:
  /// the policy shows an owner their own proposals and nothing else.
  Future<void> _openProposals(Map<String, dynamic> opportunity) async {
    final title = '${opportunity['title'] ?? ''}'.trim();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProposalsSheet(
        title: title,
        future: _market.proposalsOn('${opportunity['id'] ?? ''}'),
      ),
    );
  }

  String _t(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  Color _ink() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFF2F4FA)
      : const Color(0xFF1B2130);

  Color _muted() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF9AA3B7)
      : const Color(0xFF5B6478);

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _post() async {
    final created = await context.push<bool>('/jobs/new');
    if (created == true && mounted) {
      _say(_t('الفرصة اتنشرت وظهرت في فرصك.', 'Your opportunity is posted.'));
      setState(() => _segment = 1);
    }
  }

  Future<void> _requestWork(PilotTalent talent) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RequestSheet(talent: talent, say: _say),
    );
    if (sent == true) {
      setState(() => _requested.add(talent.id));
      _say(_t('الطلب اتبعت. هتلاقي الرد في الرسايل.',
          'Request sent. The reply lands in messages.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final favourites = ref.watch(favouritesProvider);
    final myLocalJobs = ref.watch(localJobsProvider);
    return FutureBuilder<List<PilotTalent>>(
      future: _talentFuture,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final all = snapshot.data ?? const <PilotTalent>[];
        final shown =
            _verifiedOnly ? all.where((t) => t.verified).toList() : all;
        final favouriteTalents =
            all.where((t) => favourites.contains(t.id)).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
          children: [
            _Segments(
              index: _segment,
              labels: [
                _t('مقدّمين الخدمة', 'Talent'),
                _t('فرصي', 'My posts'),
                _t('المفضلة', 'Saved'),
              ],
              onSelect: (i) => setState(() => _segment = i),
            ),
            const SizedBox(height: 12),
            if (_segment == 0) ...[
              Row(
                children: [
                  Text(
                    _t('مرتبين بالأولوية', 'Ranked'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _muted(),
                    ),
                  ),
                  const Spacer(),
                  FilterChip(
                    selected: _verifiedOnly,
                    onSelected: (v) => setState(() => _verifiedOnly = v),
                    avatar: const Icon(Icons.verified_rounded,
                        size: 15, color: Color(0xFF1D9BF0)),
                    label: Text(_t('الموثّقين بس', 'Verified only'),
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700)),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (loading)
                const LoadingSkeleton()
              else if (shown.isEmpty)
                EmptyState(
                  icon: Icons.verified_user_outlined,
                  title:
                      _t('مفيش حد مطابق للفلتر', 'Nobody matches that filter'),
                  subtitle: _t('شيل فلتر الموثّقين تشوف الكل.',
                      'Turn the verified filter off to see everyone.'),
                  actionLabel: _t('شيل الفلتر', 'Clear filter'),
                  onAction: () => setState(() => _verifiedOnly = false),
                )
              else
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeSlideIn(
                      index: i,
                      child: TalentCard(
                        talent: shown[i],
                        favourite: favourites.contains(shown[i].id),
                        onFavourite: () {
                          ref
                              .read(favouritesProvider.notifier)
                              .toggle(shown[i].id);
                          _say(favourites.contains(shown[i].id)
                              ? _t('شيلناه من المفضلة.', 'Removed from saved.')
                              : _t('بقى في المفضلة.', 'Saved.'));
                        },
                        onTap: () => _openTalent(shown[i], favourites),
                      ),
                    ),
                  ),
              if (all.isNotEmpty && all.first.isSeed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _t('الناس دي بيانات تجريبية لحد ما الحسابات الحقيقية تبدأ.',
                        'These people are sample rows until real accounts join.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: _muted()),
                  ),
                ),
            ],
            if (_segment == 1) ...[
              Row(
                children: [
                  Text(
                    _t('اللي نشرته', 'What you posted'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _muted(),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _post,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(_t('انشر فرصة', 'Post'),
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w800)),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _myPosts,
                builder: (context, snap) {
                  final posts = snap.data ?? const <Map<String, dynamic>>[];
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: LoadingSkeleton(),
                    );
                  }
                  if (posts.isEmpty) return const SizedBox.shrink();
                  return Column(
                    children: [
                      for (final row in posts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _LiveOpportunityTile(
                            opportunity: row,
                            onOpen: () => _openProposals(row),
                          ),
                        ),
                    ],
                  );
                },
              ),
              for (var i = 0; i < myLocalJobs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FadeSlideIn(
                    index: i,
                    child: _PostedJobTile(job: myLocalJobs[i]),
                  ),
                ),
              for (var i = 0; i < pilotMyOpportunities.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FadeSlideIn(
                    index: i,
                    child: _MyOpportunityTile(
                      opportunity: pilotMyOpportunities[i],
                      onOpen: () => context.push('/jobs'),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _t('وصلت لآخر فرصك. انشر فرصة جديدة لو عندك شغل مستني حد.',
                      'That is everything you posted. Post another when you need someone.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: _muted()),
                ),
              ),
            ],
            if (_segment == 2) ...[
              if (favouriteTalents.isEmpty)
                EmptyState(
                  icon: Icons.bookmark_border_rounded,
                  title: _t('المفضلة فاضية', 'Nothing saved yet'),
                  subtitle: _t('دوس على العلامة جنب أي حد تحبه، وهتلاقيه هنا.',
                      'Tap the bookmark next to anyone and they land here.'),
                  actionLabel: _t('شوف مقدّمين الخدمة', 'Browse talent'),
                  onAction: () => setState(() => _segment = 0),
                )
              else
                for (var i = 0; i < favouriteTalents.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeSlideIn(
                      index: i,
                      child: TalentCard(
                        talent: favouriteTalents[i],
                        favourite: true,
                        onFavourite: () => ref
                            .read(favouritesProvider.notifier)
                            .toggle(favouriteTalents[i].id),
                        onTap: () =>
                            _openTalent(favouriteTalents[i], favourites),
                      ),
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }

  void _openTalent(PilotTalent talent, List<String> favourites) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        talent.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _ink(),
                        ),
                      ),
                    ),
                    if (talent.verified) ...[
                      const SizedBox(width: 6),
                      const VerifiedBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${talent.specialty} · ${talent.city}',
                  style: TextStyle(fontSize: 12, color: _muted()),
                ),
                if (talent.headline.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(talent.headline,
                      style: TextStyle(fontSize: 12.5, color: _ink())),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in talent.skills)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.brandViolet.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          skill,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandViolet,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ref
                              .read(favouritesProvider.notifier)
                              .toggle(talent.id);
                          Navigator.of(context).pop();
                        },
                        icon: Icon(
                          favourites.contains(talent.id)
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 18,
                        ),
                        label: Text(
                          favourites.contains(talent.id)
                              ? _t('شيل من المفضلة', 'Unsave')
                              : _t('ضيف للمفضلة', 'Save'),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GradientButton(
                        pill: true,
                        height: 42,
                        busy: _requested.contains(talent.id),
                        onPressed: () {
                          Navigator.of(context).pop();
                          _requestWork(talent);
                        },
                        child: Text(
                          _requested.contains(talent.id)
                              ? _t('الطلب مرفوع', 'Requested')
                              : _t('اطلب شغل', 'Request work'),
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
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
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.index,
    required this.labels,
    required this.onSelect,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index
                        ? AppColors.brandViolet.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          i == index ? FontWeight.w900 : FontWeight.w600,
                      color: i == index
                          ? AppColors.brandViolet
                          : (isDark
                              ? const Color(0xFF9AA3B7)
                              : const Color(0xFF5B6478)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MyOpportunityTile extends StatelessWidget {
  const _MyOpportunityTile({required this.opportunity, required this.onOpen});

  final PilotOpportunity opportunity;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171C2C) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color:
                  isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              opportunity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                MetaChip(
                    text: opportunity.budgetLabel,
                    icon: Icons.payments_outlined),
                MetaChip(text: '${opportunity.proposalsLabel} وصل'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.pending_actions_rounded,
                    size: 14, color: AppColors.lightWarning),
                const SizedBox(width: 5),
                Text(
                  'مفتوحة · بتستقبل عروض',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: muted),
                ),
                const Spacer(),
                const ForwardChevron(
                    size: 11, color: Color(0xFFB6BECD)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The work request: a title, a budget and what is needed. Sending it records
/// the request and confirms it, so the button is never a dead end.
class _RequestSheet extends StatefulWidget {
  const _RequestSheet({required this.talent, required this.say});

  final PilotTalent talent;
  final void Function(String) say;

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _title = TextEditingController();
  final _budget = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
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
                'اطلب شغل من ${widget.talent.name}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? const Color(0xFFF2F4FA)
                      : const Color(0xFF1B2130),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'الشغل المطلوب',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _budget,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الميزانية (ج.م)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              GradientButton(
                pill: true,
                busy: _sending,
                onPressed: () async {
                  final title = _title.text.trim();
                  if (title.length < 4) {
                    setState(() => _error =
                        'اكتب اسم الشغل في سطر، 4 حروف على الأقل.');
                    return;
                  }
                  final budget = int.tryParse(
                      _budget.text.replaceAll(RegExp(r'[^0-9]'), ''));
                  setState(() {
                    _sending = true;
                    _error = null;
                  });
                  // the request is a row in work_requests: the sheet closes
                  // with true only after the database took it
                  try {
                    await const MarketplaceRepository().requestWork(
                      talentId: widget.talent.id,
                      title: title,
                      budget: budget == null || budget <= 0 ? null : budget,
                    );
                    if (!mounted || !context.mounted) return;
                    Navigator.of(context).pop(true);
                  } on MarketplaceError catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _sending = false;
                      _error = e.message;
                    });
                  }
                },
                child: const Text('إبعت الطلب'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A posting made from this phone: the same shape as the sample rows, with the
/// numbers a client wants to see before anything else.
class _PostedJobTile extends ConsumerWidget {
  const _PostedJobTile({required this.job});

  final Map<String, dynamic> job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final budget = int.tryParse('${job['budget'] ?? ''}');
    final duration = int.tryParse('${job['duration'] ?? ''}');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (job['title'] as String?) ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (budget != null)
                MetaChip(text: '$budget ج.م', icon: Icons.payments_outlined),
              if (duration != null)
                MetaChip(text: '$duration يوم', icon: Icons.schedule_rounded),
              const MetaChip(text: 'منشورة'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  size: 14, color: AppColors.lightSuccess),
              const SizedBox(width: 5),
              Text(
                'ظاهرة لأصحاب المهارات',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (ref.watch(boostProvider).has('${job['id']}'))
            const Row(
              children: [
                Icon(Icons.bolt_rounded,
                    size: 15, color: AppColors.brandViolet),
                SizedBox(width: 5),
                Text(
                  'معزّزة، في أول القايمة عند المبرمجين',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandViolet),
                ),
              ],
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    _boostOpportunity(context, ref, '${job['id']}'),
                icon: const Icon(Icons.bolt_rounded, size: 15),
                label: const Text('عزّزها في القايمة'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.brandViolet,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Spend one of the month's boosts on this posting, or say why there is none
/// left and where the way past it is.
Future<void> _boostOpportunity(
    BuildContext context, WidgetRef ref, String id) async {
  final ent = await ref.read(entitlementsProvider.future);
  final used = ref.read(boostProvider).usedThisMonth;
  final allowance = ent.spec?.boosts ?? 0;
  if (used >= allowance) {
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _BoostLimitSheet(allowance: allowance),
    );
    return;
  }
  await ref.read(boostProvider.notifier).boost(id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('الفرصة بقت في أول القايمة عند المبرمجين.'),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

class _BoostLimitSheet extends StatelessWidget {
  const _BoostLimitSheet({required this.allowance});

  final int allowance;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('مفيش تعزيزات فاضلة الشهر ده',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: ink)),
            const SizedBox(height: 8),
            Text(
              allowance == 0
                  ? 'التعزيز بيبدأ مع برو: تعزيز واحد في الشهر، و3 مع برو بلس، وبلا حد مع أعمال.'
                  : 'خطتك بتسمح بـ $allowance في الشهر، واستخدمتهم كلهم. برو بلس بيديك 3، وأعمال بلا حد.',
              style: TextStyle(fontSize: 13, height: 1.6, color: muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppColors.brandViolet,
              ),
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/plans');
              },
              child: const Text('شوف الخطط'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('رجّعني بعدين'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One opportunity the signed-in client posted, with the number the client
/// actually cares about: how many people applied.
class _LiveOpportunityTile extends StatelessWidget {
  const _LiveOpportunityTile({required this.opportunity, required this.onOpen});

  final Map<String, dynamic> opportunity;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final title = '${opportunity['title'] ?? ''}'.trim();
    final proposals = (opportunity['opportunity_proposals'] as List?)?.length ?? 0;
    final min = (opportunity['budget_min'] as num?)?.toInt() ?? 0;
    final max = (opportunity['budget_max'] as num?)?.toInt() ?? 0;
    final budget = max > 0 && max != min
        ? 'من $min لـ $max ج.م'
        : (min > 0 ? '$min ج.م' : 'الميزانية مفتوحة');
    final count = switch (proposals) {
      0 => 'مفيش عروض لسه',
      1 => 'عرض واحد',
      2 => 'عرضين',
      _ => '$proposals عروض',
    };
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171C2C) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: isDark
                  ? const Color(0xFF2A3147)
                  : AppColors.lightTintBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$budget · $count',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            ForwardChevron(color: muted),
          ],
        ),
      ),
    );
  }
}

/// The people who applied to one opportunity. An empty answer says so; it does
/// not draw placeholder names.
class _ProposalsSheet extends StatelessWidget {
  const _ProposalsSheet({required this.title, required this.future});

  final String title;
  final Future<List<Map<String, dynamic>>> future;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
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
              'العروض على: $title',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w900, color: ink),
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                      height: 60, child: LoadingSkeleton());
                }
                final rows = snap.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'مفيش حد قدّم على الفرصة دي لسه. أول ما حد يقدّم هتلاقيه هنا.',
                      style: TextStyle(fontSize: 12.5, height: 1.7, color: muted),
                    ),
                  );
                }
                return ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final profile = row['profiles'];
                      final name = profile is Map
                          ? '${profile['display_name'] ?? ''}'.trim()
                          : '';
                      final budget =
                          (row['proposed_budget'] as num?)?.toInt() ?? 0;
                      final note = '${row['cover_letter'] ?? ''}'.trim();
                      return Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: isDark
                                  ? const Color(0xFF2A3147)
                                  : AppColors.lightTintBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isEmpty ? 'مستخدم' : name,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: ink),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              budget > 0 ? 'بيطلب $budget ج.م' : 'محددش مبلغ',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                            if (note.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                note,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11.5, height: 1.6, color: ink),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
