#!/usr/bin/env bash
# MuRex — local build/run helper.
#
# Reads Supabase values from ~/workspace/murex-app-config.txt
# (LOCAL ONLY — that file lives outside the repo and is never committed)
# and passes them as --dart-define flags. The key itself is never printed.
#
# Usage (from the repo root ~/workspace/murex-app):
#   tool/run_local.sh            # flutter run (device/emulator)
#   tool/run_local.sh apk        # flutter build apk --release
#
# CI does the same thing with GitHub Secrets SUPABASE_URL / SUPABASE_ANON_KEY.
set -euo pipefail

CONFIG_FILE="$HOME/workspace/murex-app-config.txt"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "ERROR: config file not found: $CONFIG_FILE" >&2
  echo "It holds SUPABASE_URL and SUPABASE_ANON_KEY for the NEW project." >&2
  exit 1
fi

# shellcheck disable=SC1090
set -a
source "$CONFIG_FILE"
set +a

if [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_ANON_KEY:-}" ]; then
  echo "ERROR: SUPABASE_URL / SUPABASE_ANON_KEY missing in $CONFIG_FILE" >&2
  exit 1
fi

DEFINE_ARGS=(
  "--dart-define=SUPABASE_URL=$SUPABASE_URL"
  "--dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
)

case "${1:-run}" in
  run)
    exec flutter run "${DEFINE_ARGS[@]}" "${@:2}"
    ;;
  apk)
    exec flutter build apk --release "${DEFINE_ARGS[@]}" "${@:2}"
    ;;
  *)
    echo "Usage: $0 [run|apk]" >&2
    exit 1
    ;;
esac
