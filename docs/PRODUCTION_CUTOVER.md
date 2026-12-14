# MathCity AI — Render → Supabase Production Cutover Guide

**Branch:** `feature/supabase-client-cutover`  
**Production Supabase:** `jorlwvnjbbzxtvhqcggo` (`MathCity AI`, `eu-central-1`)  
**Vercel Admin Portal:** `https://mathcity-frontend-admin.vercel.app`

## Verified Production Cutover State (2026-12-14)

- **Backend & Edge Functions (`jorlwvnjbbzxtvhqcggo`):**
  - Edge Functions ACTIVE: `mathcity-v1` (incl. `GET /app-version`), `mathcity-admin` (`SUPER_ADMIN` `mirzobek`, full Dashboard/Students/Lessons/Questions/Finance/AI/Support/Settings parity, 5-attempt `429` brute-force lockout), `mathcity-cron`.
  - Backend Express & Edge checks: `npm run build` (`0` errors), Jest `54/55` suites passed (`1` skipped: DB-gated `billingPersistence.test.ts`), Deno `fmt --check`, `deno check`, `deno test` (`10/10` passed), `edgeFunctionsParity.test.ts` (`8/8` passed).
- **Database, Auth, Storage & Data Parity (`jorlwvnjbbzxtvhqcggo`):**
  - `14` SQL migrations applied (`20261211000100`..`20261214000600`), RLS + `mathcity_rpc_*` + `pg_cron` active.
  - Preserved data: `17` users (`17/17` `auth.users` + `user_identities`), `1,616` coins, `17` subscriptions, `17` courses, `26` modules, `411` lessons, `650` sections, `6,299` questions, `75` support messages, `7/7` Storage objects in `mathcity-support-media`, `7` `rag_knowledge_docs`.
  - Pre-shutdown Render dump: `~/.mathcity-backups/production/mathcity_ai_db_pre_shutdown_20261214_130332.dump` (`498K`), verified via isolated PostgreSQL 18 `pg_restore` (`users=17, coins=1616, subs=17, msgs=75`). Zero unmigrated delta between Render and Production Supabase.
- **Admin Portal & Auth (`mirzobek`, `SUPER_ADMIN`):**
  - Owner set strong password via `~/.mathcity-backups/set_admin_password.py` and verified live login on `https://mathcity-frontend-admin.vercel.app`.
  - `admin/build.mjs` sanitizes placeholder `SUPABASE_ANON_KEY` values to verified `sb_publishable_...` and blocks `service_role`/`sb_secret_` keys.
- **Flutter & Legacy APK Upgrade Strategy (`v1.0.2+3`):**
  - `AppConfig` defaults directly to Production Supabase (`https://jorlwvnjbbzxtvhqcggo.supabase.co`), `0` active `onrender.com` defaults.
  - Legacy `1.0.1+2` Render APKs lose API connectivity once `mathcity-ai-api` is suspended and must upgrade to signed `v1.0.2+3` (`app-standalone-release.apk` / `app-play-release.aab`), which includes `GET /app-version` check support (`ApiClient.fetchAppVersionPolicy`).
  - `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (all tests passing).
  - Signed Release APK (`build/app/outputs/flutter-apk/app-standalone-release.apk`) and Play AAB (`build/app/outputs/bundle/playRelease/app-play-release.aab`) built and signature-verified (`apksigner` / `jarsigner`).

## Remaining Actions

1. **Google Play Billing Live Verification (`BLOCKED`):** Play Console account & `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` not yet created; server verification stays fail-closed (`503 GOOGLE_PLAY_NOT_CONFIGURED`). Click & Payme remain `coming_soon`.
2. **Render Dashboard Final Actions:** Suspend `mathcity-ai-api`, `mathcity-ai-web`, `mathcity-ai-admin`; rotate `mathcity-ai-db` password; delete `mathcity-ai-db` only upon explicit owner confirmation after reviewing final backups.
