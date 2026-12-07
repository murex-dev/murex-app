# MuRex — A Social Network for Developers

> **Your Tech. Your People. Your Journey.**

MuRex is a social network for developers: daily stories, posts and
achievements, developer circles, daily streaks, a daily pulse question,
timelines, projects, challenges and messages — in one calm, Instagram-clean
app. English by default, full Arabic (RTL) support from day one.

- **Package:** `com.murex.app` · **App name:** MuRex
- **Stack:** Flutter + Dart, Material 3, Riverpod, GoRouter, Supabase
  (Auth, Postgres, Storage, Realtime) — all on free tiers.
- **Spec:** [`SPEC.md`](SPEC.md) (36 sections, the full product spec).
- **Status: Phase 1 — Foundation** (spec §32). See
  [`lib/features/README.md`](lib/features/README.md) for the phase map.

## What works in this scaffold (Phase 1)

- App shell: Material 3 theme (exact spec §5 tokens, light + dark + system),
  bottom navigation (Home / Explore / Create / Circles / Profile), top bar
  (MuRex wordmark, messages, notifications).
- Splash screen + 3-screen onboarding (exact spec §8 wording, shown once).
- Auth against Supabase: login, sign-up (username / display name / email /
  password), forgot/reset password, email verification, complete profile
  (avatar upload to the `avatars` bucket). Google sign-in is prepared as an
  optional hook — the app never depends on it.
- Home shell: stories bar (Your Story + followed users' stories) and a
  paginated feed reading the `posts` table; honest empty states until the
  backend schema lands — **no fake data, no dead buttons**.
- Localisation: hand-rolled `AppLocalizations` (English default, Arabic
  RTL), 189 keys, verified identical key sets in both languages.
- Supabase config **only** via `--dart-define` (never hardcoded). If the
  values are missing the app shows a setup screen instead of crashing.

## Project structure (spec §31)

```
lib/
  core/
    constants/      app_constants.dart
    theme/          app_theme.dart
    routing/        app_router.dart
    localization/   app_en.dart, app_ar.dart, app_localizations.dart
    services/       supabase_config.dart, supabase_client.dart,
                    auth_service.dart, secure_storage.dart
    utils/          validators.dart, time_ago.dart, image_helpers.dart
    errors/         auth_errors.dart
  features/
    auth/ home/ stories/ posts/ explore/ profile/ circles/
    pulse/ timeline/ projects/ challenges/ achievements/
    messages/ notifications/ settings/
    splash/ onboarding/ setup/ shell/      (entry + navigation shell)
  shared/
    widgets/        app_logo, empty_state, loading_skeleton,
                    post_card, stories_bar
    models/         models.dart (Profile, Post, Story)
    providers/      theme_mode_provider, locale_provider
  main.dart
```

`pulse/`, `timeline/`, `projects/`, `challenges/`, `achievements/` contain
placeholder screens (Phase 3/4, spec §32) that are **not wired into the
router** — they are structure only, never faked features.

## Supabase — NEW project (do not use the old one)

- **Project:** `murex-app` (Free plan, Frankfurt eu-central-1)
- **URL:** `https://rzxrbzohomnuqztjxagp.supabase.co`
- **Key format:** this project uses the **new publishable-key format**
  (`sb_publishable_...`), not the legacy JWT anon key.
  `supabase_flutter` **2.9.0+** is required (see `pubspec.yaml`; CI
  validates with `flutter pub get` + `flutter analyze`).
- The key lives **only** in `~/workspace/murex-app-config.txt` (local file,
  outside the repo, never committed) and in GitHub Secrets as
  `SUPABASE_ANON_KEY`. The service-role key must never appear in the app.
- The backend schema (30 tables, spec §23) and RLS policies are **not**
  applied yet — Phase 1 is the app foundation; the DB migration is the
  next step (see "Foundation plan" below).

## Build & run locally

```bash
# Needs a Flutter SDK (3.22+) — not installed on the scaffold machine.
# Easiest: use tool/run_local.sh, which reads the local config file and
# passes both values as --dart-define flags (the key is never printed).
tool/run_local.sh            # flutter run
tool/run_local.sh apk        # flutter build apk --release

# Manual equivalent:
flutter run \
  --dart-define=SUPABASE_URL=https://rzxrbzohomnuqztjxagp.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<publishable key from the config file>
```

## Build the APK

Two ways — both use the same two `--dart-define` values (never hardcoded):

**1. From CI (recommended — this is how the owner gets each build):**
push to `main` (or run the workflow manually) and download the
`murex-apk` artifact from the **Build Android APK** run
(`.github/workflows/android-apk.yml`). The workflow needs the GitHub
Secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` set on the repo first.

**2. Locally:** `tool/run_local.sh apk` (reads the values from
`~/workspace/murex-app-config.txt`). The APK lands at
`build/app/outputs/flutter-apk/app-release.apk`.

## CI (GitHub Actions)

- `flutter-ci.yml` — `flutter analyze` + `flutter test` on push/PR.
- `android-apk.yml` — release APK build with `--dart-define` from GitHub
  Secrets (`SUPABASE_URL`, `SUPABASE_ANON_KEY`), APK uploaded as an
  artifact named `murex-apk`.
- `ios-build.yml` — `workflow_dispatch` only, macOS runner,
  `flutter build ios --no-codesign`, unsigned IPA as artifact
  (`murex-ios-unsigned`). See the header comment in that file: an
  unsigned IPA cannot be installed — a developer must re-sign it.

## Free-tier notes (spec §4)

Free only: Supabase Free + GitHub Free. No paid VPS, hosting, SMS, email,
analytics, AI, or notification services. The app is built to stay inside
free limits: pagination everywhere, image compression before upload
(quality 70, max width 1200px, 5 MB cap), cached images, no video upload
in v1, Realtime only where needed, no polling. If a service hits its free
limit the app shows a clear message instead of crashing.

## Theme tokens (spec §5)

|  | Light | Dark |
|---|---|---|
| Background | `#FFFFFF` | `#0A0A0A` |
| Secondary bg | `#F8F9FA` | `#121212` |
| Surface | `#FFFFFF` | `#171717` |
| Primary text | `#171717` | `#FAFAFA` |
| Secondary text | `#737373` | `#A3A3A3` |
| Accent (used sparingly) | `#2563EB` | `#3B82F6` |
| Border | `#E5E5E5` | `#292929` |
| Success / Warning / Error | `#16A34A` / `#D97706` / `#DC2626` | `#22C55E` / `#F59E0B` / `#EF4444` |

Radius 12, buttons 10, circular avatars, no gradients, no neon, no glow,
no glassmorphism. Fonts: Cairo (Arabic) + Inter (Latin) via the
`google_fonts` package (runtime-loaded; bundled font files under
`assets/fonts/` replace them later — the font download failed on the
scaffold machine, so bundling is still open).

## iOS — honest note (spec §30)

The project is Flutter from day one so iOS stays possible, and the iOS
workflow is prepared. But **building, signing and publishing an iPhone
app needs a paid Apple Developer account ($99/year)** — Apple does not
offer a free path to the App Store. The planned flow: GitHub macOS
runners build an **unsigned** IPA; a developer with a paid Apple
Developer account re-signs it and uploads it to App Store Connect. The
unsigned IPA alone cannot be installed on a real iPhone.

## Known gaps (Phase 1)

1. **Platform folders, workflows, tests and `.gitignore` are in the tree
   now** (`android/`, `ios/`, `.github/workflows/`, `test/`,
   `.gitignore`) — but they have **never been validated by a real Flutter
   SDK** (none is installed on this machine). The first CI run must pass
   before the first APK is trusted: `flutter analyze` + `flutter test`
   on `flutter-ci.yml`, then the APK build on `android-apk.yml`. The
   iOS project file (`project.pbxproj`) was authored by hand from the
   standard template — same caveat, validate with the iOS workflow.
2. No local Flutter/Dart SDK on the scaffold machine, so `flutter
   analyze` / `flutter test` / `flutter build` have **never run here** —
   CI must validate before the first APK.
3. Backend schema + RLS not applied yet (next step after the scaffold).
4. Fonts are runtime-loaded via `google_fonts`, not bundled.
5. App icon is a placeholder (blue rounded square, white "MR") in
   `assets/images/murex_logo.png`; a real M+R mark logo comes later.
6. Google sign-in is a hook only (needs enabling in the Supabase
   project); email + password is the primary login.
7. Password-reset deep-link handling is a phase-2 wiring item.
