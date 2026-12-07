import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/secure_storage.dart';

/// Holds the user's theme choice (system / light / dark, spec §5).
/// Persisted in secure storage; defaults to system.
final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier({ThemeMode initial = ThemeMode.system}) : super(initial) {
    if (initial == ThemeMode.system) {
      _load();
    }
  }

  Future<void> _load() async {
    final raw = await SecureStorage.read(StorageKeys.themeMode);
    if (raw == null) return;
    state = ThemeMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await SecureStorage.write(StorageKeys.themeMode, mode.name);
  }
}
