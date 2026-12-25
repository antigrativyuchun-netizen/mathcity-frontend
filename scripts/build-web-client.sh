#!/usr/bin/env bash
# Called by the production and staging scripts with the same public settings
# for Flutter and the standalone pages copied out of web/.
set -euo pipefail

output="$1"
project="${2%/}"
public_key="$3"
shift 3

case "$project" in
  https://szloqepqhpaydjfjaedw.supabase.co|https://jorlwvnjbbzxtvhqcggo.supabase.co) ;;
  *) echo "Unknown MathCity web project." >&2; exit 1 ;;
esac
if [[ ! "$public_key" =~ ^sb_publishable_[A-Za-z0-9_-]+$ ]]; then
  # Existing web builds can also supply a project-specific public anon JWT.
  # Check its role before passing any value to Flutter or a static page.
  if ! node -e '
    const [project, key] = process.argv.slice(1);
    if (!/^[\w-]+\.[\w-]+\.[\w-]+$/.test(key)) process.exit(1);
    try {
      const claims = JSON.parse(Buffer.from(key.split(".")[1], "base64url").toString());
      if (claims.role !== "anon" || claims.ref !== new URL(project).hostname.split(".")[0]) process.exit(1);
    } catch { process.exit(1); }
  ' "$project" "$public_key"; then
    echo "Expected a publishable key or the project's public anon JWT." >&2
    exit 1
  fi
fi

flutter build web --release --pwa-strategy=none --output="$output" "$@" \
  --dart-define=BACKEND=supabase \
  --dart-define=SUPABASE_URL="$project" \
  --dart-define=SUPABASE_ANON_KEY="$public_key"

cat > "$output/backend-config.js" <<EOF
window.__MATHCITY_CONFIG__ = Object.freeze({
  BACKEND: 'supabase',
  API_BASE_URL: '$project/functions/v1/mathcity-v1',
  SUPABASE_URL: '$project',
  SUPABASE_ANON_KEY: '$public_key',
});
EOF
