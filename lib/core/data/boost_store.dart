import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'entitlements.dart';

/// A boosted opportunity is one the owner pushed to the top of the
/// programmer's list for the rest of the month. The count is per month and
/// per tier, and it is spent here rather than described on a card.
class BoostState {
  const BoostState({this.ids = const {}, this.usedThisMonth = 0});

  final Set<String> ids;
  final int usedThisMonth;

  bool has(String id) => ids.contains(id);
}

class BoostController extends StateNotifier<BoostState> {
  BoostController() : super(const BoostState()) {
    _restore();
  }

  static const _idsKey = 'boost.ids';
  static const _monthKey = 'boost.month';
  static const _countKey = 'boost.count';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final month = prefs.getString(_monthKey);
      if (month != Entitlements.currentMonth()) {
        state = const BoostState();
        return;
      }
      final raw = prefs.getString(_idsKey) ?? '';
      state = BoostState(
        ids: raw.isEmpty ? const {} : raw.split(',').toSet(),
        usedThisMonth: prefs.getInt(_countKey) ?? 0,
      );
    } catch (_) {
      // no store: nothing is boosted, and the action still explains itself
    }
  }

  Future<void> boost(String id) async {
    final next = BoostState(
      ids: {...state.ids, id},
      usedThisMonth: state.usedThisMonth + 1,
    );
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_idsKey, next.ids.join(','));
      await prefs.setString(_monthKey, Entitlements.currentMonth());
      await prefs.setInt(_countKey, next.usedThisMonth);
    } catch (_) {
      // the list already shows it at the top; the store catches up
    }
  }
}

final boostProvider = StateNotifierProvider<BoostController, BoostState>(
    (ref) => BoostController());
