# MathCity AI — Render → Supabase Production Cutover Guide

**Branch:** `feature/supabase-client-cutover`  
**Production Supabase:** `jorlwvnjbbzxtvhqcggo` (`MathCity AI`, `eu-central-1`)  
**Vercel Admin Portal:** `https://mathcity-frontend-admin.vercel.app`

## Verified Final Production State (2026-12-14)

- **Supabase Production (`jorlwvnjbbzxtvhqcggo`) Live & Active:**
  - Edge Functions ACTIVE: `mathcity-v1` (incl. `GET /app-version`), `mathcity-admin` (`mirzobek` `SUPER_ADMIN`, 28/28 endpoints verified, 5-attempt `429` brute-force lockout), `mathcity-cron`.
  - Preserved data: `17` student users (`18` `auth.users` incl. `mirzobek`, `17/17` student `identity_links`), `1,616` coins, `17` subscriptions, `17` courses, `26` modules, `411` lessons, `650` sections, `6,299` questions, `75` support messages, `7/7` Storage objects in `mathcity-support-media`, `7` `rag_knowledge_docs`.
  - AI Ustoz runs strictly on local math solver + Supabase `rag_knowledge_docs` (`LOCAL_MATH_ENGINE`) without external Gemini/OpenAI APIs.
- **Database Backups & Verified PG18 Restore (Stored Outside Git in `~/.mathcity-backups/production/`):**
  - Pre-shutdown Render dump: `mathcity_ai_db_pre_shutdown_20261214_130332.dump` (`498K`, SHA-256 `bdfb7bb3085a2377...`, PG18 restore verified: `users=17, coins=1616, subs=17, msgs=75`).
  - Pre-migration Supabase dump: `supabase_prod_pre_migration_20261214_102534.dump` (`1,346K`, SHA-256 `259f415296841679...`).
  - Post-cutover Production Supabase dump: `supabase_prod_post_cutover_20261214_132648.dump` (`1,169K`, SHA-256 `53e78f4b2550a970...`, PG18 restore verified for `public` & `mathcity_private` after filtering Supabase-specific `SET (pg_attver=...)` lines via `~/.mathcity-backups/production/restore_supabase_dump.sh`).
- **Render Decommission Status:**
  - Suspended (`HTTP 503`): `mathcity-ai-api`, `mathcity-ai-web`, `mathcity-ai-admin`.
  - `mathcity-ai-db`: password rotated (prior connection credentials confirmed rejected); database kept intact awaiting explicit final owner deletion confirmation.
  - Render active network dependencies in code/config/APK binary: `0`.
- **Flutter `v1.0.2+3` & Vercel Admin Panel:**
  - `https://mathcity-frontend-admin.vercel.app` live on `jorlwvnjbbzxtvhqcggo` (`mirzobek` login confirmed).
  - Signed Release APK (`app-standalone-release.apk`, `versionCode=3`, `versionName=1.0.2`) & Play AAB (`app-play-release.aab`) built and verified (`apksigner` / `jarsigner`).

## Remaining External / Dashboard Confirmations

1. **Google Play Billing (`BLOCKED`):** Play Console account & `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` pending; server verify stays fail-closed (`503 GOOGLE_PLAY_NOT_CONFIGURED`). Click & Payme stay `coming_soon`.
2. **Render Billing & `mathcity-ai-db` Deletion:** Verify in [Render Dashboard Billing](https://dashboard.render.com/billing) that no paid plans/add-ons remain active, and delete `mathcity-ai-db` only after confirming above backups & final owner approval.
