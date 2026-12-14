# MathCity AI — Render → Supabase Production Cutover Guide

**Branch:** `feature/supabase-client-cutover`  
**Staging Project:** `szloqepqhpaydjfjaedw` (`mathcity-staging`, `ap-northeast-2`)  
**Production Project:** `jorlwvnjbbzxtvhqcggo` (`MathCity AI`, `eu-central-1`)

## Verified Cutover State (2026-12-14)

- **Backend Express & Local Verification:** `npm run build` + Jest `54/55` suites passed (`1,315` passed, `6` skipped in DB-gated `billingPersistence.test.ts` when `BILLING_TEST_DATABASE_URL` is unset), Edge parity `7/7` passed.
- **Database Schema & Migrations (`jorlwvnjbbzxtvhqcggo`):** All `14` SQL migrations (`20261211000100`..`20261214000600`) applied to Production (`aws-0-eu-central-1.pooler.supabase.com:5432`) with RLS enforced across `public` tables, private storage buckets (`mathcity-support-media`, `mathcity-ai-images`), transactional `mathcity_rpc_*` ledger RPCs, `pg_cron` schedules, and OAuth linking (`mathcity_admin_link_oauth_identity`).
- **Pre-Cutover Backups (Outside Git):**
  - Render final dump: `~/.mathcity-backups/production/mathcity_ai_db_render_final_20261214_102648.dump` (`499K`)
  - Production Supabase pre-migration dump: `~/.mathcity-backups/production/supabase_prod_pre_migration_20261214_102534.dump` (`1.3M`)
- **Production Data & Auth Parity (`jorlwvnjbbzxtvhqcggo`):**
  - Curriculum preserved: `17` courses, `26` modules, `411` lessons, `650` sections, `6,299` questions.
  - User & economy parity preserved: `17` users (`16` legacy password + `1` Google-only OAuth linked), `17/17` `auth.users` & `user_identities`, `17` wallets (`1,616` total coins), `17` subscriptions, `75` support messages, `7/7` `media_blobs` uploaded to `mathcity-support-media`, `7` `rag_knowledge_docs`.
- **Edge Functions Live on Production (`jorlwvnjbbzxtvhqcggo`):**
  - `mathcity-v1` (ACTIVE), `mathcity-admin` (ACTIVE), `mathcity-cron` (ACTIVE).
  - Secrets set server-side: `CHILD_SAFE_AI_PROVIDER_APPROVED=false`, `GOOGLE_PLAY_PACKAGE_NAME=com.mathcityai.mathcity_ai`, `EXTERNAL_PAYMENTS_MODE=coming_soon`, `MATHCITY_ALLOWED_ORIGINS`, `CRON_SECRET`.
  - AI Ustoz runs purely on local math engine + internal `rag_knowledge_docs` (`LOCAL_MATH_ENGINE`) with zero Gemini/OpenAI API dependency.
- **Live Production E2E Checks (`https://jorlwvnjbbzxtvhqcggo.supabase.co`):**
  - `/health` (`200`), `/health/db` (`connected`), `/lessons` (`total=411`, no `correctAnswer`), `/modules` (`26`), `/pricing` (`200`), Play flavor `403`, `coming_soon` `403`, Auth password grant + `/students/me`, `/pro-lessons` `403 PREMIUM_MAX_REQUIRED`, `/ai/chat` local solver + RAG, `/exercises/submit` wrong=0 / right=+2 / idempotent replay, `/subscriptions/google-play/verify` fail-closed `503 GOOGLE_PLAY_NOT_CONFIGURED`, `mathcity-admin` RBAC (`401`/`403`/`200`), private Storage signed URL download (`200`) + unauth blocked, `mathcity-cron` (`401`/`200`), Realtime WebSocket `realtime:public:support_messages` (`phx_join` `status: ok`).
  - Post-E2E synthetic data cleanup verified: exact counts (`17` users, `1,616` coins, `411` lessons, `26` modules, `6,299` questions).
- **Flutter & Admin Production Builds:**
  - `flutter analyze --no-pub`: `0` issues; `flutter test --no-pub`: `524/524` passed.
  - Signed Production Release APK (`standalone`, `build/app/outputs/flutter-apk/app-standalone-release.apk`) and Play AAB (`play`, `build/app/outputs/bundle/playRelease/app-play-release.aab`) built against `https://jorlwvnjbbzxtvhqcggo.supabase.co` (`apksigner` & `jarsigner` verified, zero `service_role` keys).
  - Production Admin bundle built into `admin/dist/` pointed at `https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-admin`.

---

## Remaining Owner Actions (External Accounts / Credentials)

1. **Vercel Admin Panel (`mathcity-frontend-admin.vercel.app`) Environment Variables:**
   Set in Vercel Project Settings -> Environment Variables (Production) and trigger Redeploy (never set `SUPABASE_SERVICE_ROLE_KEY` in frontend/admin):
   - `MATHCITY_ADMIN_BACKEND=supabase`
   - `SUPABASE_URL=https://jorlwvnjbbzxtvhqcggo.supabase.co`
   - `SUPABASE_ANON_KEY=<Production Supabase anon key>`
2. **Google Play Billing Live Verification (BLOCKED until Google Play Console is created):**
   Once Play Console + service account JSON are ready, configure server secret:
   ```bash
   supabase secrets set --remote=jorlwvnjbbzxtvhqcggo GOOGLE_PLAY_SERVICE_ACCOUNT_JSON='<JSON_STRING>'
   ```
3. **Render Credential Rotation & Service Shutdown:**
   - Rotate leaked `mathcity-ai-db` password in Render Dashboard immediately (or revoke by deleting `mathcity-ai-db` once backups are verified).
   - Suspend/delete `mathcity-ai-api`, `mathcity-ai-web`, `mathcity-ai-admin`, and `mathcity-ai-db` only after confirming Vercel Admin (`mathcity-frontend-admin.vercel.app`) is live on Supabase and giving final owner sign-off.
