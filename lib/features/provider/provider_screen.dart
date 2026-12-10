import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/pilot_seed.dart';
import '../../core/data/boost_store.dart';
import '../../core/data/local_projects_store.dart';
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
import '../auth/auth_provider.dart';
import '../../core/widgets/forward_chevron.dart';

/// بشتغل: the surface for the person who does the work.
///
/// One page answers the three questions they open the app with: am I
/// available, what have I got to show, and what can I bid on today. Nothing
/// here waits on a migration to look finished: the rows come from the database
/// when they exist and from the pilot set when they do not.
class ProviderScreen extends ConsumerStatefulWidget {
  const ProviderScreen({super.key});

  @override
  ConsumerState<ProviderScreen> createState() => _ProviderScreenState();
}

class _ProviderScreenState extends ConsumerState<ProviderScreen> {
  final _repo = const TalentRepository();
  Future<_ProviderData>? _future;
  final Set<String> _bidOn = {};
  final _market = const MarketplaceRepository();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ProviderData> _load() async {
    Map<String, dynamic>? profile;
    try {
      profile = await ref.read(myProfileProvider.future);
    } catch (_) {
      // no session yet, or the profile read failed: the page still draws
    }
    final id = profile?['id'] as String?;
    final numbers = await _repo.loadMyNumbers(id);
    final loaded = await _repo.loadOpportunities();
    final opportunities = loaded.rows;
    final works = await _market.projectsOf(id ?? '');
    return _ProviderData(
      numbers: numbers,
      opportunities: opportunities,
      works: works,
      opportunitiesFailed: loaded.failed,
    );
  }

  String _t(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _bid(PilotOpportunity opportunity) async {
    // a sample opportunity is not a row in the database: there is no client to
    // receive a proposal, so the sheet says that instead of pretending to send
    if (opportunity.isSeed) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _SheetShell(
          title: _t('فرصة نموذج', 'Sample opportunity'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t(
                    'الفرصة دي معروضة كنموذج للتجربة، مفيش صاحب عمل حقيقي وراها، '
                        'فمفيش حد هيستقبل العرض.',
                    'This opportunity is a sample, with no real client behind '
                        'it, so there is nobody to receive a proposal.'),
                style: const TextStyle(fontSize: 12.5, height: 1.7),
              ),
              const SizedBox(height: 10),
              Text(
                _t('أول ما فرصة حقيقية تتنشر، هتقدر تبعت عرضك عليها هنا.',
                    'As soon as a real opportunity is posted, you can bid on '
                        'it here.'),
                style: const TextStyle(fontSize: 12.5, height: 1.7),
              ),
            ],
          ),
        ),
      );
      return;
    }
    final ent = await ref.read(entitlementsProvider.future);
    if (!mounted) return;
    if (!ent.canSendProposal) {
      // the limit is explained and the way out is on the same sheet: a toast
      // that only says no is the dead end he keeps finding
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _LimitSheet(cap: ent.proposalCap),
      );
      return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProposalSheet(opportunity: opportunity, say: _say),
    );
    if (sent == true) {
      await countProposalSent();
      ref.invalidate(entitlementsProvider);
      setState(() => _bidOn.add(opportunity.id));
      _say(_t('عرضك اتبعت لصاحب الفرصة.', 'Your proposal was sent.'));
    }
  }

  Future<void> _addWork() async {
    final controller = TextEditingController();
    final added = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _SheetShell(
          title: _t('ضيف شغل للبورتفوليو', 'Add work to your portfolio'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => Navigator.of(context).pop(v),
                decoration: InputDecoration(
                  labelText: _t('اسم الشغل', 'Project name'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              GradientButton(
                pill: true,
                onPressed: () => Navigator.of(context).pop(controller.text),
                child: Text(_t('ضيف', 'Add')),
              ),
            ],
          ),
        ),
      ),
    );
    if (added == null || added.trim().isEmpty) return;
    final name = added.trim();
    // the row lands on the device first, so the work appears on the rail the
    // moment it is saved; the database copy follows and is what makes it a
    // portfolio rather than a note on this phone
    final local = await ref
        .read(localProjectsProvider.notifier)
        .add(title: name, description: '');
    if (!mounted) return;
    try {
      final remote = await _market.addProject(name: name);
      await ref
          .read(localProjectsProvider.notifier)
          .markSynced('${local['id']}', '${remote['id']}');
      if (!mounted) return;
      _say(_t('الشغل اتحفظ في البورتفوليو.', 'Saved to your portfolio.'));
    } on MarketplaceError catch (e) {
      if (!mounted) return;
      // the row is on the device, so nothing is lost; saying it is only local
      // is the honest version of "saved"
      _say(e.message);
    }
  }

  /// What the portfolio rail shows: the rows saved on this phone first, so a
  /// project added a second ago is already there, then the ones the database
  /// holds that this phone does not.
  List<(String, String)> _portfolio(List<Map<String, dynamic>> remote) {
    final local = <Map<String, dynamic>>[];
    try {
      local.addAll(ref.watch(localProjectsProvider));
    } catch (_) {
      // no store: the database copy is the portfolio
    }
    final synced = <String>{
      for (final row in local)
        if (row['synced_id'] is String) row['synced_id'] as String
    };
    final rows = <(String, String)>[];
    for (final row in local) {
      final name = '${row['name'] ?? ''}'.trim();
      if (name.isEmpty) continue;
      rows.add((name, _workMeta(row)));
    }
    for (final row in remote) {
      final name = '${row['name'] ?? ''}'.trim();
      if (name.isEmpty) continue;
      if (synced.contains('${row['id']}')) continue;
      rows.add((name, _workMeta(row)));
    }
    return rows;
  }

  String _workMeta(Map<String, dynamic> row) {
    final description = '${row['description'] ?? ''}'.trim();
    if (description.isNotEmpty) return description;
    final tech = (row['technologies'] as List?)?.cast<String>() ?? const [];
    if (tech.isNotEmpty) return tech.take(2).join(' · ');
    return _t('مشروعي', 'My project');
  }

  /// A boosted opportunity is at the top of the list the programmer reads,
  /// which is the only place the feature means anything.
  List<PilotOpportunity> _ordered(
      List<PilotOpportunity> items, BoostState boosts) {
    final copy = [...items];
    copy.sort((a, b) {
      final ab = boosts.has(a.id) ? 1 : 0;
      final bb = boosts.has(b.id) ? 1 : 0;
      return bb - ab;
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final available = ref.watch(availabilityProvider);
    // a free account sees a taste of the opportunities and a way to the rest
    final preview =
        ref.watch(entitlementsProvider).valueOrNull?.opportunityPreview ?? 3;
    final boosts = ref.watch(boostProvider);
    return RefreshIndicator(
      onRefresh: () async {
        final next = _load();
        setState(() => _future = next);
        await next;
      },
      child: FutureBuilder<_ProviderData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final data = snapshot.data;
          final numbers = data?.numbers ?? const <String, dynamic>{};
          final opportunities =
              data?.opportunities ?? const <PilotOpportunity>[];
          final works = _portfolio(data?.works ?? const []);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              _AvailabilityCard(
                available: available,
                onChanged: (v) async {
                  await ref.read(availabilityProvider.notifier).set(v);
                  _say(v
                      ? _t('بقيت ظاهر كمتاح للشغل.',
                          'You are shown as available.')
                      : _t('شيلناك من قايمة المتاحين.',
                          'You are hidden from the available list.'));
                },
              ),
              const SizedBox(height: 12),
              _StatsStrip(numbers: numbers),
              if ((numbers['rating'] as num? ?? 0) == 0 &&
                  (numbers['completed'] as num? ?? 0) == 0 &&
                  (numbers['streak'] as num? ?? 0) == 0) ...[
                const SizedBox(height: 8),
                Text(
                  'أرقامك هتظهر هنا أول ما تبدأ شغل.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF9AA3B7)
                        : const Color(0xFF5B6478),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _SectionTitle(
                title: _t('شغلي', 'My work'),
                action: _t('ضيف شغل', 'Add work'),
                onAction: _addWork,
              ),
              const SizedBox(height: 10),
              if (works.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: EmptyState(
                    icon: Icons.folder_outlined,
                    title: _t('البورتفوليو فاضي', 'Your portfolio is empty'),
                    subtitle: _t(
                        'ضيف أول شغل عملته، وهو اللي بيخلي صاحب العمل يثق فيك.',
                        'Add the first piece of work you did; it is what makes '
                            'a client trust you.'),
                    actionLabel: _t('ضيف شغل', 'Add work'),
                    onAction: _addWork,
                  ),
                )
              else
              SizedBox(
                // the rail is a fixed height in a horizontal list, so it has
                // to grow with the text size or the labels clip at 1.5x
                height: 96 +
                    (MediaQuery.textScalerOf(context).scale(1) - 1)
                            .clamp(0, 1) *
                        56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: works.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => _WorkTile(
                    title: works[index].$1,
                    meta: works[index].$2,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _SectionTitle(
                title: _t('فرص جانبية', 'Side opportunities'),
                action: _t('الكل', 'All'),
                onAction: () => context.push('/jobs'),
              ),
              const SizedBox(height: 10),
              if (data?.opportunitiesFailed == true)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: _t('معرفناش نجيب الفرص دلوقتي',
                      'Could not load the opportunities'),
                  subtitle: _t('اتأكد من النت وجرب تاني، الفرص اللي تحتاجها لسه مكانها.',
                      'Check your connection and try again.'),
                  actionLabel: _t('جرب تاني', 'Try again'),
                  onAction: () {
                    final next = _load();
                    setState(() => _future = next);
                  },
                )
              else if (opportunities.isEmpty)
                EmptyState(
                  icon: Icons.work_outline_rounded,
                  title:
                      _t('مفيش فرص منشورة دلوقتي', 'No open opportunities yet'),
                  subtitle: _t('أول ما صاحب عمل ينشر احتياج، هتلاقيه هنا.',
                      'New postings show up here as soon as a client posts one.'),
                )
              else
                for (var i = 0;
                    i < _ordered(opportunities, boosts).take(preview).length;
                    i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeSlideIn(
                      index: i,
                      child: _OpportunityTile(
                        opportunity: _ordered(opportunities, boosts)[i],
                        sent: _bidOn.contains(_ordered(opportunities, boosts)[i].id),
                        boosted:
                            boosts.has(_ordered(opportunities, boosts)[i].id),
                        onBid: () => _bid(_ordered(opportunities, boosts)[i]),
                      ),
                    ),
                  ),
                if (opportunities.length > preview)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MoreInPro(
                      remaining: opportunities.length - preview,
                      onOpen: () => context.push('/plans'),
                    ),
                  ),
              const SizedBox(height: 6),
              _ProCard(onOpen: () => context.push('/plans')),
            ],
          );
        },
      ),
    );
  }
}

class _ProviderData {
  const _ProviderData({
    required this.numbers,
    required this.opportunities,
    this.works = const [],
    this.opportunitiesFailed = false,
  });

  final Map<String, dynamic> numbers;
  final List<PilotOpportunity> opportunities;
  final List<Map<String, dynamic>> works;

  /// The read failed, which is not the same as an empty market: the list says
  /// so and offers a retry instead of standing pilot rows in for the truth.
  final bool opportunitiesFailed;
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.available, required this.onChanged});

  final bool available;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  (available ? AppColors.lightSuccess : const Color(0xFF9AA3B7))
                      .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              available
                  ? Icons.check_circle_rounded
                  : Icons.pause_circle_rounded,
              size: 19,
              color:
                  available ? AppColors.lightSuccess : const Color(0xFF9AA3B7),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  available ? 'متاح للشغل' : 'مش متاح دلوقتي',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFF2F4FA)
                        : const Color(0xFF1B2130),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  available
                      ? 'ظاهر في قايمة أصحاب المهارات'
                      : 'مش ظاهر لحد بيدور على حد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? const Color(0xFF9AA3B7)
                        : const Color(0xFF5B6478),
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(value: available, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.numbers});

  final Map<String, dynamic> numbers;

  @override
  Widget build(BuildContext context) {
    final rating = (numbers['rating'] as num?)?.toDouble() ?? 0;
    final completed = (numbers['completed'] as num?)?.toInt() ?? 0;
    final streak = (numbers['streak'] as num?)?.toInt() ?? 0;
    final earnings = (numbers['earnings'] as num?)?.toInt() ?? 0;
    final tiles = <(IconData, String, String, Color)>[
      (
        Icons.star_rounded,
        rating > 0 ? rating.toStringAsFixed(1) : '—',
        'التقييم',
        const Color(0xFFF59E0B)
      ),
      (
        Icons.task_alt_rounded,
        '$completed',
        'شغل مكتمل',
        AppColors.brandViolet
      ),
      (
        Icons.local_fire_department_rounded,
        '$streak',
        'يوم متتابع',
        const Color(0xFFF97316)
      ),
      (
        Icons.account_balance_wallet_rounded,
        earnings > 0 ? '$earnings' : '—',
        'الأرباح',
        AppColors.lightSuccess
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _StatTile(tile: tiles[i])),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.tile});

  final (IconData, String, String, Color) tile;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        children: [
          Icon(tile.$1, size: 15, color: tile.$4),
          const SizedBox(height: 4),
          Text(
            tile.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130),
            ),
          ),
          Text(
            tile.$3,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              color: isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFFF2F4FA)
                : const Color(0xFF1B2130),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            action,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppColors.brandViolet,
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkTile extends StatelessWidget {
  const _WorkTile({required this.title, required this.meta});

  final String title;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 128,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(9),
            ),
            child:
                const Icon(Icons.folder_rounded, size: 14, color: Colors.white),
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130),
            ),
          ),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpportunityTile extends StatelessWidget {
  const _OpportunityTile({
    required this.opportunity,
    required this.sent,
    required this.onBid,
    this.boosted = false,
  });

  final PilotOpportunity opportunity;
  final bool sent;
  final bool boosted;
  final VoidCallback onBid;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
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
          Row(
            children: [
              Expanded(
                child: Text(
                  opportunity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
                ),
              ),
              if (opportunity.isSeed) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF5B6478).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'نموذج',
                    style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF5B6478)),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (opportunity.featured)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.brandViolet.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'مميزة',
                    style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandViolet),
                  ),
                ),
              if (boosted) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.lightSuccess.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'معزّزة',
                    style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lightSuccess),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              MetaChip(
                  text: opportunity.budgetLabel, icon: Icons.payments_outlined),
              MetaChip(
                  text: '${opportunity.durationDays} يوم',
                  icon: Icons.schedule_rounded),
              MetaChip(text: opportunity.proposalsLabel),
            ],
          ),
          const SizedBox(height: 9),
          SizedBox(
            height: 36,
            child: sent
                ? Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.lightSuccess.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'عرضك مرفوع · مستني الرد',
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.lightSuccess),
                    ),
                  )
                : GradientButton(
                    height: 36,
                    onPressed: onBid,
                    // a sample row cannot take a proposal, so its button does
                    // not offer to send one: the word matches what the tap does
                    child: Text(
                        opportunity.isSeed ? 'شوف التفاصيل' : 'إبعت عرضك',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            AppColors.brandViolet.withValues(alpha: 0.10),
            AppColors.brandBlue.withValues(alpha: 0.06),
          ],
        ),
        border:
            Border.all(color: AppColors.brandViolet.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          const Icon(Icons.workspace_premium_rounded,
              size: 20, color: AppColors.brandViolet),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'خطة pro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFFF2F4FA)
                        : const Color(0xFF1B2130),
                  ),
                ),
                Text(
                  'ترتيب أولوية وشارة توثيق',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF9AA3B7)
                        : const Color(0xFF5B6478),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onOpen,
            child: const Text(
              'اعرف أكتر',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandViolet),
            ),
          ),
        ],
      ),
    );
  }
}

/// The proposal sheet: what a person actually sends, with the two numbers a
/// client compares. Submitting records the offer and says so; it never closes
/// on a dead end.
class _ProposalSheet extends StatefulWidget {
  const _ProposalSheet({required this.opportunity, required this.say});

  final PilotOpportunity opportunity;
  final void Function(String) say;

  @override
  State<_ProposalSheet> createState() => _ProposalSheetState();
}

class _ProposalSheetState extends State<_ProposalSheet> {
  final _note = TextEditingController();
  final _budget = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    _budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _SheetShell(
        title: widget.opportunity.title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.opportunity.brief,
              style: TextStyle(
                fontSize: 12,
                color:
                    isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _budget,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'المبلغ اللي طالبه (ج.م)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'كلمة عن شغلك',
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
                final budget = int.tryParse(
                    _budget.text.replaceAll(RegExp(r'[^0-9]'), ''));
                if (budget == null || budget <= 0) {
                  setState(() => _error = 'اكتب المبلغ اللي طالبه بالأرقام.');
                  return;
                }
                setState(() {
                  _sending = true;
                  _error = null;
                });
                // the sheet only closes with true once a row exists: the
                // "sent" line on the card is the database's answer, not ours
                try {
                  await const MarketplaceRepository().sendProposal(
                    opportunityId: widget.opportunity.id,
                    budget: budget,
                    note: _note.text,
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
              child: const Text('إبعت العرض'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color:
                    isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130),
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}


/// The month's proposal allowance is used up. The sheet says what the limit is
/// and puts the way past it on the same card, so the flow ends in a decision
/// rather than in a toast.
class _LimitSheet extends StatelessWidget {
  const _LimitSheet({required this.cap});

  final int cap;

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
            Text('وصلت لحد العروض الشهر ده',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: ink)),
            const SizedBox(height: 8),
            Text(
              'الخطة المجانية بتسمح بـ $cap عروض في الشهر. برو بترفعها لـ 20، '
              'وبتخليك تظهر قبل غيرك في نتايج البحث.',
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
              child: const Text('شوف برو'),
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


/// What a free account cannot see yet, and the way to it. Not a locked blur
/// and not a dead row: the count, in Arabic, with one action.
class _MoreInPro extends StatelessWidget {
  const _MoreInPro({required this.remaining, required this.onOpen});

  final int remaining;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF171C2C) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: AppColors.brandViolet.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  size: 18, color: AppColors.brandViolet),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'فيه $remaining فرص كمان مع برو',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFF2F4FA)
                        : const Color(0xFF1B2130),
                  ),
                ),
              ),
              const ForwardChevron(size: 9, color: AppColors.brandViolet),
            ],
          ),
        ),
      ),
    );
  }
}
