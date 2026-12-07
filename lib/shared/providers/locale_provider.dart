import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/secure_storage.dart';
import '../../core/localization/app_localizations.dart';

/// Holds the app locale (English default, Arabic fully supported, spec §5).
/// Persisted in secure storage.
final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>(
  (ref) => LocaleNotifier(),
);

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier({Locale initial = const Locale('en')}) : super(initial) {
    if (initial.languageCode == 'en') {
      _load();
    }
  }

  Future<void> _load() async {
    final raw = await SecureStorage.read(StorageKeys.locale);
    if (raw == null) return;
    if (AppLocalizations.supportedLocales
        .any((l) => l.languageCode == raw)) {
      state = Locale(raw);
    }
  }

  Future<void> setLocale(Locale locale) async {
    if (!AppLocalizations.supportedLocales
        .any((l) => l.languageCode == locale.languageCode)) {
      return;
    }
    state = locale;
    await SecureStorage.write(StorageKeys.locale, locale.languageCode);
  }
}
