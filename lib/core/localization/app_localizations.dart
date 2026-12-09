import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'app_ar.dart';
import 'app_en.dart';

/// Hand-rolled localizations (no codegen step needed, so CI stays simple).
/// English is the default; Arabic is fully supported with RTL.
///
/// Usage in widgets:
///   final l10n = AppLocalizations.of(context);
///   Text(l10n.home)            // typed getter
///   Text(l10n.t('search'))     // generic lookup
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    final result =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(result != null, 'AppLocalizations not found in widget tree.');
    return result!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('ar'),
  ];

  Map<String, String> get _strings =>
      locale.languageCode == 'ar' ? arStrings : enStrings;

  /// A missing key is a bug, not a fallback: the old version returned the key
  /// itself, so a constant name like `plansNoPayment` could reach a screen and
  /// read as a sentence. Debug builds now say so out loud, and the UI text
  /// guard in `test/ui_text_guard_test.dart` fails the build before a release
  /// can carry it.
  String t(String key) {
    final value = _strings[key] ?? enStrings[key];
    assert(value != null, 'l10n key is in neither map: $key');
    return value ?? '';
  }

  /// Every key either language defines. The guard test compares the two maps
  /// and every call site against this, so a key can never be half-added.
  static Set<String> get allKeys =>
      <String>{...arStrings.keys, ...enStrings.keys};

  bool get isArabic => locale.languageCode == 'ar';

  // ---- Typed getters (most-used strings) ----
  String get appName => t('appName');
  String get appTagline => t('appTagline');
  String get appDescription => t('appDescription');
  String get home => t('home');
  String get explore => t('explore');
  String get create => t('create');
  String get circles => t('circles');
  String get profile => t('profile');
  String get stories => t('stories');
  String get yourStory => t('yourStory');
  String get addStory => t('addStory');
  String get whatsHappening => t('whatsHappening');
  String get like => t('like');
  String get comment => t('comment');
  String get reply => t('reply');
  String get share => t('share');
  String get save => t('save');
  String get follow => t('follow');
  String get following => t('following');
  String get followers => t('followers');
  String get message => t('message');
  String get editProfile => t('editProfile');
  String get myProjects => t('myProjects');
  String get myTimeline => t('myTimeline');
  String get achievements => t('achievements');
  String get currentStreak => t('currentStreak');
  String get bestStreak => t('bestStreak');
  String get dailyPulse => t('dailyPulse');
  String get notifications => t('notifications');
  String get messages => t('messages');
  String get settings => t('settings');
  String get privacy => t('privacy');
  String get appearance => t('appearance');
  String get language => t('language');
  String get logOut => t('logOut');
  String get deleteAccount => t('deleteAccount');
  String get report => t('report');
  String get block => t('block');
  String get cancel => t('cancel');
  String get saveChanges => t('saveChanges');
  String get tryAgain => t('tryAgain');
  String get skip => t('skip');
  String get continueLabel => t('continue');
  String get getStarted => t('getStarted');
  String get login => t('login');
  String get signUp => t('signUp');
  String get email => t('email');
  String get password => t('password');
  String get confirmPassword => t('confirmPassword');
  String get username => t('username');
  String get displayName => t('displayName');
  String get forgotPassword => t('forgotPassword');
  String get resetPassword => t('resetPassword');
  String get loading => t('loading');
  String get retry => t('retry');
  String get close => t('close');
  String get search => t('search');
  String get noPostsYet => t('noPostsYet');
  String get noPostsYetDesc => t('noPostsYetDesc');
  String get feedErrorTitle => t('feedErrorTitle');
  String get feedErrorDesc => t('feedErrorDesc');
  String get setupRequired => t('setupRequired');
  String get setupRequiredDesc => t('setupRequiredDesc');
  String get suggestedDevelopers => t('suggestedDevelopers');
  String get trendingPosts => t('trendingPosts');
  String get posts => t('posts');
  String get projects => t('projects');
  String get timeline => t('timeline');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
