# MuRex features — phase map (spec §32)

Phase 1 (foundation — this scaffold):
- `auth/` — login, sign-up, forgot/reset password, email verification, complete profile.
- `home/` — home feed shell (stories bar + posts feed, honest empty states).
- `posts/` — create post + post details + comments.
- `stories/` — create story + story viewer (24h expiry, views).
- `explore/` — search + suggested developers / trending posts.
- `profile/` — my profile + public user profile.
- `circles/` — circles list + create/join (10-member cap, spec §13).
- `messages/` — conversations list + 1:1 conversation.
- `notifications/` — in-app notifications list.
- `settings/` — appearance, language, account, about.

Phase 2 (social foundation):
- Follows, likes, comments polish, profile completion, explore ranking.

Phase 3 (daily engagement):
- `pulse/` — Daily Pulse (one question/day, one vote per user).
- Streaks (server-side) + notifications polish.
- Stories viewer polish.

Phase 4 (community):
- `timeline/` — developer timeline events.
- `projects/` — project showcase (idea / in progress / completed / paused).
- `challenges/` — challenges + participation.
- `achievements/` — badges earned server-side only.

Phase 5 (communication):
- Messages realtime, privacy settings, blocking, reporting.

Phase 6 (testing + release):
- Full test pass (spec §33), RLS audit, APK artifact.

The `pulse/`, `timeline/`, `projects/`, `challenges/` and `achievements/`
directories exist now as structure only — each contains a placeholder
screen that is NOT wired into the router. They are built in their phase,
never faked.
