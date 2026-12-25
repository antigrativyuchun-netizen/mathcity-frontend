#!/usr/bin/env bash
set -euo pipefail
[[ "${CONTEXT:-}" == "deploy-preview" ]] || { echo "Only for Netlify Deploy Previews" >&2; exit 1; }
cd "$(dirname "$0")/.."
# The preview key is scoped to the two Netlify sites and supplied by the owner.
# Refuse production defaults, JWTs and service credentials.
[[ "${MATHCITY_PREVIEW_PUBLISHABLE_KEY:-}" =~ ^sb_publishable_[A-Za-z0-9_-]+$ &&
   "$MATHCITY_PREVIEW_PUBLISHABLE_KEY" != sb_publishable_Skm9* ]] || {
  echo "Set the Staging publishable key for the Deploy Previews context." >&2
  exit 1
}

# Use the same SDK as CI regardless of the provider's current default image.
if ! command -v flutter >/dev/null; then
  sdk="$(mktemp -d)/flutter"
  git clone --quiet --branch 3.47.3 --depth 1 https://github.com/flutter/flutter.git "$sdk"
  export PATH="$sdk/bin:$PATH"
fi
flutter --version | grep -F 'Flutter 3.47.3 '
flutter pub get --enforce-lockfile
flutter build web --release --no-pub --pwa-strategy=none \
  --dart-define=SUPABASE_ANON_KEY="$MATHCITY_PREVIEW_PUBLISHABLE_KEY" \
  --dart-define-from-file=scripts/staging-public.json

# The HTML OAuth tag and deletion page read static config outside Dart.
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const cfg = JSON.parse(readFileSync('scripts/staging-public.json', 'utf8'))
cfg.SUPABASE_ANON_KEY = process.env.MATHCITY_PREVIEW_PUBLISHABLE_KEY
assert.equal(cfg.SUPABASE_URL, 'https://szloqepqhpaydjfjaedw.supabase.co')
assert.match(cfg.SUPABASE_ANON_KEY, /^sb_publishable_[A-Za-z0-9_-]+$/)
assert.match(cfg.GOOGLE_CLIENT_ID, /^\d+-[a-z0-9]+\.apps\.googleusercontent\.com$/)
const root = 'build/web/'
const html = readFileSync(root + 'index.html', 'utf8')
const meta = /<meta name="google-signin-client_id" content="[^"]+">/g
assert.equal(html.match(meta)?.length, 1)
writeFileSync(root + 'index.html', html.replace(meta,
  '<meta name="google-signin-client_id" content="' + cfg.GOOGLE_CLIENT_ID + '">'))
const { BACKEND, SUPABASE_URL, SUPABASE_ANON_KEY } = cfg
const web = { BACKEND, SUPABASE_URL, SUPABASE_ANON_KEY, API_BASE_URL: SUPABASE_URL + '/functions/v1/mathcity-v1' }
writeFileSync(root + 'backend-config.js', 'window.__MATHCITY_CONFIG__ = Object.freeze(' + JSON.stringify(web) + ');\n')
for (const name of ['main.dart.js', 'index.html', 'backend-config.js']) {
  const src = readFileSync(root + name, 'utf8')
  assert.doesNotMatch(src, /jorlwvnjbbzxtvhqcggo|d6oq3gvc5n199671ho1npgr240afkjup|sb_publishable_Skm9/)
}
assert.ok(readFileSync(root + 'main.dart.js', 'utf8').includes(SUPABASE_URL))
writeFileSync(root + '_headers', '/*\n  X-Robots-Tag: noindex, nofollow\n  Cache-Control: no-store\n')
writeFileSync(root + '_redirects', '/*  /index.html  200\n')
JS
