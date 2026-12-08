/// App-wide constants. No secrets here — Supabase credentials come only
/// from `--dart-define` (see [SupabaseConfig]).
class AppConstants {
  static const String appName = 'MuRex';
  static const String appTagline = 'Your Tech. Your People. Your Journey.';
  static const String appDescriptionEn = 'A social network for developers.';
  static const String appDescriptionAr =
      'مساحتك لمشاركة رحلتك التقنية، والتواصل مع المطورين، وتسجيل إنجازاتك، والتقدم مع مجتمع يشبهك.';
  static const String packageName = 'com.murex.app';

  /// Where the auth emails and the Google flow come back to. Must stay in
  /// sync with the intent-filter in AndroidManifest.xml and with Supabase's
  /// Site URL + Redirect URLs.
  static const String authRedirectUrl = 'com.murex.app://auth-callback';

  /// With the PKCE flow the link carries only a one-time code, so the app
  /// marks what the link is for in the URL it asked for. Both have to be in
  /// Supabase's Redirect URLs.
  static const String authRedirectRecovery =
      '$authRedirectUrl?type=recovery';
  static const String authRedirectSignup = '$authRedirectUrl?type=signup';

  /// Approved mark only (geometric dog face), no wordmark: used on splash,
  /// login and the app bar. The app name is always drawn as text next to it.
  static const String logoAsset = 'assets/images/murex_mark.png';

  /// Feed pagination.
  static const int feedPageSize = 20;

  /// Image upload limits (free-tier friendly, spec §4).
  static const int maxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const int imageQuality = 70; // JPEG quality for image_picker
  static const double imageMaxWidth = 1200;

  /// Supabase storage buckets (created by the backend setup, spec §24).
  static const String avatarsBucket = 'avatars';
  static const String postsBucket = 'posts';
  static const String storiesBucket = 'stories';
  static const String coversBucket = 'covers';
  static const String projectsBucket = 'projects';
  static const String chatBucket = 'chat';
}

/// Keys for values kept in secure storage.
class StorageKeys {
  static const String onboardingDone = 'murex_onboarding_done';
  static const String themeMode = 'murex_theme_mode'; // system | light | dark
  static const String locale = 'murex_locale'; // en | ar
}
