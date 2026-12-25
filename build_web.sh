#!/usr/bin/env bash
set -e

echo "========================================================"
echo "🚀 MathCity AI — Flutter Web Production Build Pipeline"
echo "========================================================"

# If flutter command is missing in build environment, install it
if ! command -v flutter &> /dev/null; then
  echo "📦 Flutter SDK topilmadi, stable versiya yuklanmoqda..."
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 /tmp/flutter
  export PATH="/tmp/flutter/bin:$PATH"
fi

echo "ℹ️ Flutter versiyasi:"
flutter --version

echo "🧹 Eski Web build cache tozalanmoqda..."
rm -rf build/web

echo "📦 Bog'liqliklar yuklanmoqda (flutter pub get)..."
flutter pub get

PRODUCTION_URL="https://jorlwvnjbbzxtvhqcggo.supabase.co"
SUPABASE_URL_VAL="${SUPABASE_URL:-$PRODUCTION_URL}"
SUPABASE_ANON_VAL="${SUPABASE_ANON_KEY:-}"
if [[ "${SUPABASE_URL_VAL%/}" == "$PRODUCTION_URL" ]]; then
  SUPABASE_ANON_VAL="${SUPABASE_ANON_VAL:-sb_publishable_Skm9Am9RWquzwIj6VNtLPA_5fD1WmLz}"
fi
bash scripts/build-web-client.sh build/web "$SUPABASE_URL_VAL" "$SUPABASE_ANON_VAL"

# Remove 0-byte placeholder service worker emitted with --pwa-strategy=none
rm -f build/web/flutter_service_worker.js

echo "✅ MathCity AI Flutter Web ishlab chiqarishga tayyor (build/web)!"
