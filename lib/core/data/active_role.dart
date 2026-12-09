import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which half of the market the person is standing in right now. The two
/// surfaces are the two roles, so this decides what the app offers: a
/// programmer browses and takes work, an owner posts it.
enum ActiveRole {
  provider,
  client;

  String get id => name;

  static ActiveRole fromId(String? id) =>
      id == ActiveRole.client.id ? ActiveRole.client : ActiveRole.provider;
}

class ActiveRoleController extends StateNotifier<ActiveRole> {
  ActiveRoleController() : super(ActiveRole.provider) {
    _restore();
  }

  static const _key = 'pilot.active_role';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = ActiveRole.fromId(prefs.getString(_key));
    } catch (_) {
      // a missing store just means the default stands
    }
  }

  Future<void> set(ActiveRole role) async {
    if (state == role) return;
    state = role;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, role.id);
    } catch (_) {
      // the switch already happened in memory; the store can catch up
    }
  }
}

final activeRoleProvider =
    StateNotifierProvider<ActiveRoleController, ActiveRole>(
        (ref) => ActiveRoleController());
