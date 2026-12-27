#!/usr/bin/env bash
set -euo pipefail

# Run or build MathCity AI against the STAGING Supabase project ONLY.
# Never commit SUPABASE_ANON_KEY or any OAuth client secrets to git.
#
# Usage:
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh run
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh build-apk
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh build-web
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh closed-testing

STAGING_SUPABASE_URL="https://szloqepqhpaydjfjaedw.supabase.co"
STAGING_GOOGLE_CLIENT_ID="608766203356-q3cbvr5qj58ds0ftmcgrshnop503kmi6.apps.googleusercontent.com"

if [[ -z "${STAGING_SUPABASE_ANON_KEY:-}" ]]; then
  echo "ERROR: Export STAGING_SUPABASE_ANON_KEY (publishable/anon key for szloqepqhpaydjfjaedw) first." >&2
  exit 1
fi

MODE="${1:-run}"
shift || true

APP_ARGS=(
  "--dart-define=GOOGLE_CLIENT_ID=${STAGING_GOOGLE_CLIENT_ID}"
  "--dart-define=GOOGLE_WEB_CLIENT_ID=${STAGING_GOOGLE_CLIENT_ID}"
  "--dart-define=PLAY_BILLING_ENABLED=false"
)
COMMON_ARGS=(
  "--dart-define=BACKEND=supabase"
  "--dart-define=SUPABASE_URL=${STAGING_SUPABASE_URL}"
  "--dart-define=SUPABASE_ANON_KEY=${STAGING_SUPABASE_ANON_KEY}"
  "${APP_ARGS[@]}"
)

case "${MODE}" in
  run)
    EXTRA_WEB_ARGS=()
    if [[ " $* " == *" chrome "* && " $* " != *" --web-port"* ]]; then
      EXTRA_WEB_ARGS=("--web-port=8085" "--web-hostname=localhost")
    fi
    exec flutter run "${COMMON_ARGS[@]}" "${EXTRA_WEB_ARGS[@]}" "$@"
    ;;
  build-apk)
    exec flutter build apk --flavor play --debug "${COMMON_ARGS[@]}" "$@"
    ;;
  closed-testing|build-web)
    # Only the staging project's publishable client key belongs in a release.
    if [[ ! "${STAGING_SUPABASE_ANON_KEY}" =~ ^sb_publishable_[A-Za-z0-9_-]+$ || $# -ne 0 ]]; then
      echo "Use a staging publishable key and no additional build flags." >&2
      exit 1
    fi
    if [[ "$MODE" == build-web ]]; then
      exec bash scripts/build-web-client.sh build/families-web \
        "$STAGING_SUPABASE_URL" "$STAGING_SUPABASE_ANON_KEY" --no-pub "${APP_ARGS[@]}"
    fi
    for target in apk appbundle; do
      flutter build "$target" --flavor play --release --no-pub "${COMMON_ARGS[@]}"
    done
    ;;
  *)
    echo "Usage: $0 [run|build-apk] [extra flutter args...] or $0 [closed-testing|build-web]" >&2
    exit 1
    ;;
esac
