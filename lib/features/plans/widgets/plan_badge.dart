import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/entitlements.dart';
import '../../../core/data/plan_tiers.dart';
import '../../../core/theme/app_theme.dart';

/// The plan a person is on, said in one word, anywhere it has to be said.
///
/// The names come from [kPlanTiers] rather than from a string typed at the
/// call site, so a plan renamed in one place is renamed everywhere and no
/// screen can print a Latin "pro" next to an Arabic "برو".
String planName(PlanTier tier) {
  if (tier == PlanTier.free) return 'الخطة المجانية';
  for (final plan in kPlanTiers) {
    if (plan.tier == tier) return plan.name;
  }
  return 'الخطة المجانية';
}

/// The cheapest tier that turns one feature on. Derived from the same list the
/// plans screen sells, so a locked row can never name a plan that does not
/// unlock it.
PlanTier? _unlockedBy(bool Function(PlanSpec) has) {
  for (final plan in kPlanTiers) {
    if (has(plan)) return plan.tier;
  }
  return null;
}

/// The pill in the top bar: who you are with us, and the way to change it.
class PlanBadge extends ConsumerWidget {
  const PlanBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    if (ent == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paid = ent.isPro;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => context.push('/plans'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: paid
                  ? AppColors.brandViolet.withValues(alpha: 0.12)
                  : (isDark
                      ? const Color(0xFF232A3D)
                      : const Color(0xFFEEF1FA)),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: paid
                    ? AppColors.brandViolet.withValues(alpha: 0.4)
                    : (isDark
                        ? const Color(0xFF2A3147)
                        : AppColors.lightTintBorder),
              ),
            ),
            child: Text(
              planName(ent.tier),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: paid
                    ? AppColors.brandViolet
                    : (isDark
                        ? const Color(0xFF9AA3B7)
                        : const Color(0xFF5B6478)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The card that shows what the month still allows and what the paid tiers
/// would add, with the plan that unlocks each line named on it. It sits on the
/// surfaces a person actually opens, not only on the limit sheet, so the
/// upgrade is visible before anything runs out.
class PlanUpgradeCard extends ConsumerWidget {
  const PlanUpgradeCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    if (ent == null) return const SizedBox.shrink();

    final locked = <(IconData, String, PlanTier)>[
      if (_unlockedBy((p) => p.proposals > kFreeProposals) case final tier?)
        (Icons.inventory_2_outlined, 'عروض أكتر في الشهر', tier),
      if (_unlockedBy((p) => p.featured > kFreePreview) case final tier?)
        (Icons.star_border_rounded, 'الفرص المميزة', tier),
      if (_unlockedBy((p) => p.boosts > 0) case final tier?)
        (Icons.bolt_rounded, 'تعزيز الفرص', tier),
      if (_unlockedBy((p) => p.badge) case final tier?)
        (Icons.verified_outlined, 'شارة التوثيق', tier),
    ];
    // a price list reads down, so it only climbs: the cheapest tier that opens
    // a feature comes first, and rows inside one tier keep their order
    final order = {for (final plan in kPlanTiers) plan.tier: plan.tier.index};
    final ranked = [...locked]
      ..sort((a, b) => (order[a.$3] ?? 0).compareTo(order[b.$3] ?? 0));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  size: 17, color: AppColors.brandViolet),
              const SizedBox(width: 6),
              Text(
                planName(ent.tier),
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w900, color: ink),
              ),
              const Spacer(),
              Text(
                ent.proposalCap >= 999
                    ? 'عروض بلا حد'
                    : 'فاضل ${ent.proposalsLeft} من ${ent.proposalCap} الشهر ده',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: muted),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            // the bar is what is left, not what is used: it starts full on the
            // first of the month and drains with every proposal sent, and the
            // caption below says so, because a full bar under the word فاضل
            // reads as "used up" to anyone who does not stop to parse it
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 5,
                value: ent.proposalCap >= 999
                    ? 1
                    : (ent.proposalsLeft / ent.proposalCap).clamp(0.0, 1.0),
                backgroundColor:
                    isDark ? const Color(0xFF2A3147) : const Color(0xFFEEF1FA),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.brandViolet),
              ),
            ),
            if (ent.proposalCap < 999)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  'الشريط بيفضى كل ما تبعت عرض',
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ),
            const SizedBox(height: 12),
            for (final row in ranked)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Icon(row.$1,
                        size: 14,
                        color: ent.isPro && ent.tier.index >= row.$3.index
                            ? AppColors.lightSuccess
                            : muted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        row.$2,
                        style: TextStyle(fontSize: 11.5, color: ink),
                      ),
                    ),
                    Text(
                      ent.isPro && ent.tier.index >= row.$3.index
                          ? 'مفتوحة'
                          : 'في ${planName(row.$3)}',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: ent.isPro && ent.tier.index >= row.$3.index
                              ? AppColors.lightSuccess
                              : AppColors.brandViolet),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push('/plans'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                ent.isPro ? 'شوف الخطط' : 'اعرف أكتر',
                style: const TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
