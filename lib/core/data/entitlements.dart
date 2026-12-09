import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'plan_tiers.dart';

/// What the current plan actually allows. Every row on the plans screen has to
/// be answered by something in here, or the screen is selling a promise the
/// app does not keep.
class Entitlements {
  const Entitlements({
    required this.spec,
    required this.proposalsThisMonth,
    required this.requested,
  });

  /// Null means the free account.
  final PlanSpec? spec;
  final int proposalsThisMonth;
  final bool requested;

  bool get isPro => spec != null;

  PlanTier get tier => spec?.tier ?? PlanTier.free;

  /// The allowance comes from the tier that is actually active, and it is
  /// checked before the sheet opens rather than after it closes.
  int get proposalCap => spec?.proposals ?? kFreeProposals;

  int get proposalsLeft =>
      proposalCap >= 999 ? 999 : (proposalCap - proposalsThisMonth).clamp(0, 999);

  bool get canSendProposal => proposalsLeft > 0;

  /// The verification badge and priority in results are paid tiers only.
  bool get showsVerifiedBadge => spec?.badge ?? false;

  /// A free account sees a taste of the side opportunities; a paid one sees
  /// the number its tier names.
  int get opportunityPreview => spec?.featured ?? kFreePreview;

  double get rankingBoost => spec?.ranking ?? 0;

  static const monthKey = 'plan.proposals_month';
  static const countKey = 'plan.proposals_count';
  static const requestKey = 'plan.pro_requested';

  static String currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}

final entitlementsProvider = FutureProvider<Entitlements>((ref) async {
  PlanTier tier = PlanTier.free;
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user != null) {
      final row = await client
          .from('profiles')
          .select('is_pro')
          .eq('id', user.id)
          .maybeSingle();
      if ((row?['is_pro'] as bool?) ?? false) tier = PlanTier.pro;
    }
  } catch (_) {
    // no backend, or the column has not been applied yet: free stands
    tier = PlanTier.free;
  }

  var count = 0;
  var requested = false;
  try {
    final prefs = await SharedPreferences.getInstance();
    requested = prefs.getBool(Entitlements.requestKey) ?? false;
    if (prefs.getString(Entitlements.monthKey) == Entitlements.currentMonth()) {
      count = prefs.getInt(Entitlements.countKey) ?? 0;
    }
  } catch (_) {
    // no store: the counter starts at zero for this visit
  }

  PlanSpec? spec;
  for (final plan in kPlanTiers) {
    if (plan.tier == tier) spec = plan;
  }

  return Entitlements(
    spec: spec,
    proposalsThisMonth: count,
    requested: requested,
  );
});

/// One proposal sent is one line off the month's allowance.
Future<void> countProposalSent() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final month = Entitlements.currentMonth();
    if (prefs.getString(Entitlements.monthKey) != month) {
      await prefs.setString(Entitlements.monthKey, month);
      await prefs.setInt(Entitlements.countKey, 1);
      return;
    }
    await prefs.setInt(
        Entitlements.countKey, (prefs.getInt(Entitlements.countKey) ?? 0) + 1);
  } catch (_) {
    // the count is a courtesy limit, not a lock
  }
}
