import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

/// What the current plan actually allows. Every row on the plans screen has to
/// be answered by something in here, or the screen is selling a promise the
/// app does not keep.
class Entitlements {
  const Entitlements({
    required this.isPro,
    required this.proposalsThisMonth,
    required this.requested,
  });

  final bool isPro;
  final int proposalsThisMonth;
  final bool requested;

  /// Free sends five proposals a month, Pro sends twenty. Both are real
  /// numbers, checked before the sheet opens rather than after it closes.
  int get proposalCap => isPro ? 20 : 5;

  int get proposalsLeft => (proposalCap - proposalsThisMonth).clamp(0, 99);

  bool get canSendProposal => proposalsLeft > 0;

  /// The verification badge and priority in results are Pro only.
  bool get showsVerifiedBadge => isPro;

  /// A free account sees three side opportunities; Pro sees the rest.
  int get opportunityPreview => isPro ? 100 : 3;

  double get rankingBoost => isPro ? 0.8 : 0;

  static const monthKey = 'plan.proposals_month';
  static const countKey = 'plan.proposals_count';
  static const requestKey = 'plan.pro_requested';

  static String currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}

final entitlementsProvider = FutureProvider<Entitlements>((ref) async {
  var isPro = false;
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user != null) {
      final row = await client
          .from('profiles')
          .select('is_pro')
          .eq('id', user.id)
          .maybeSingle();
      isPro = (row?['is_pro'] as bool?) ?? false;
    }
  } catch (_) {
    // no backend, or the column has not been applied yet: free stands
    isPro = false;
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

  return Entitlements(
    isPro: isPro,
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
