#!/usr/bin/env bash
set -euo pipefail

# Run or build MathCity AI against the STAGING Supabase project ONLY.
# Never commit SUPABASE_ANON_KEY or any OAuth client secrets to git.
#
# Usage:
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh run
#   STAGING_SUPABASE_ANON_KEY="sb_publishable_..." ./scripts/run-staging.sh build-apk

STAGING_SUPABASE_URL="https://szloqepqhpaydjfjaedw.supabase.co"
STAGING_GOOGLE_CLIENT_ID="608766203356-q3cbvr5qj58ds0ftmcgrshnop503kmi6.apps.googleusercontent.com"

if [[ -z "${STAGING_SUPABASE_ANON_KEY:-}" ]]; then
  echo "ERROR: Export STAGING_SUPABASE_ANON_KEY (publishable/anon key for szloqepqhpaydjfjaedw) first." >&2
  exit 1
fi

MODE="${1:-run}"
shift || true

COMMON_ARGS=(
  "--dart-define=BACKEND=supabase"
  "--dart-define=SUPABASE_URL=${STAGING_SUPABASE_URL}"
  "--dart-define=SUPABASE_ANON_KEY=${STAGING_SUPABASE_ANON_KEY}"
  "--dart-define=GOOGLE_CLIENT_ID=${STAGING_GOOGLE_CLIENT_ID}"
  "--dart-define=GOOGLE_WEB_CLIENT_ID=${STAGING_GOOGLE_CLIENT_ID}"
  "--dart-define=PLAY_BILLING_ENABLED=false"
)

case "${MODE}" in
  run)
    exec flutter run "${COMMON_ARGS[@]}" "$@"
    ;;
  build-apk)
    exec flutter build apk --flavor play --debug "${COMMON_ARGS[@]}" "$@"
    ;;
  *)
    echo "Usage: $0 [run|build-apk] [extra flutter args...]" >&2
    exit 1
    ;;
esac
