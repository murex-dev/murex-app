/// Supabase configuration.
///
/// Values come ONLY from `--dart-define` at build/run time:
///
///   flutter run --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=<publishable-key>
///
/// Local builds: use `tool/run_local.sh` — it reads the values from
/// `~/workspace/murex-app-config.txt` (local only, never committed).
/// CI: the same two names come from GitHub Secrets (SUPABASE_URL,
/// SUPABASE_ANON_KEY) — see the workflows in .github/workflows.
///
/// KEY FORMAT: the NEW project uses the new publishable-key format
/// (`sb_publishable_...`), NOT the legacy JWT anon key. This is the
/// public-safe key; the service_role key must never appear in the app.
/// `supabase_flutter` 2.9.0+ supports publishable keys.
///
/// NEVER hardcode keys in source. If the values are missing the app shows
/// the setup screen instead of crashing (see [SupabaseService.isConfigured]).
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
