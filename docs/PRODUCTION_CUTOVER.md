# MathCity AI — Render → Supabase Production Cutover Guide

**Branch:** `feature/supabase-client-cutover`  
**Verified Local Readiness (Offline / Local Harness):**
- Backend Express security fixes (`S-01`..`S-06`, `D-03`..`D-05`): `npm run build` + Jest `54/55` passed (`1,315` passed, `6` skipped in DB-gated `billingPersistence.test.ts` when `BILLING_TEST_DATABASE_URL` unset).
- Additive Supabase SQL migrations (`20261214000100`..`20261214000300`) + 5 SQL test suites (`auth_identity_link.sql`, `full_migration_parity.sql`, `lesson_catalog_read.sql`, `module_catalog_read.sql`, `student_isolation.sql`): **ALL PASSED** on clean local PostgreSQL 18 cluster.
- Edge Functions (`mathcity-v1`, `mathcity-admin`, `mathcity-cron` + `_shared/`): Strict TypeScript check passed (`0` errors) + `tests/edgeFunctionsParity.test.ts` (`7/7` passed).
- Flutter (`supabase_flutter 2.18.5` + PKCE + `FlutterSecureStorage` + Realtime + Fail-Closed `AppConfig`): `flutter analyze` (`0` issues), `flutter test` (`524/524` passed).
- Admin Portal (`admin/build.mjs`, `admin/index.html`): Verified both `MATHCITY_ADMIN_BACKEND=supabase` (`<SUPABASE_URL>/functions/v1/mathcity-admin` + `SUPABASE_ANON_KEY`) and legacy `render` build modes.

---

## Remaining Remote Operations (Require Credentials & Explicit User Approval)

The steps below were **NOT** executed automatically because `SUPABASE_DB_PASSWORD`, `SUPABASE_SERVICE_ROLE_KEY`, Render `DATABASE_URL`, and `GEMINI_API_KEY` are excluded from local files and remote writes require explicit owner approval.

### Step 1: Apply Additive Migrations to Staging (`szloqepqhpaydjfjaedw`)
```bash
supabase link --project-ref szloqepqhpaydjfjaedw
supabase db push --db-url "postgresql://postgres:<DB_PASSWORD>@db.szloqepqhpaydjfjaedw.supabase.co:5432/postgres"
```

### Step 2: Set Server-Only Edge Secrets (Staging first, then Production `jorlwvnjbbzxtvhqcggo`)
Never set `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY`, or `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` inside Flutter or `admin/` bundles.
```bash
supabase secrets set --project-ref szloqepqhpaydjfjaedw \
  GEMINI_API_KEY="<GEMINI_KEY>" \
  CHILD_SAFE_AI_PROVIDER_APPROVED="false" \
  CRON_SECRET="<RANDOM_32B_HEX>" \
  GOOGLE_PLAY_PACKAGE_NAME="com.mathcityai.mathcity_ai" \
  MATHCITY_ALLOWED_ORIGINS="https://mathcity-frontend-admin.vercel.app,https://app.mathcity.uz"
```
When Google Play Console service account JSON is ready:
```bash
supabase secrets set --project-ref szloqepqhpaydjfjaedw \
  GOOGLE_PLAY_SERVICE_ACCOUNT_JSON='<JSON_STRING>'
```

### Step 3: Deploy Edge Functions
```bash
supabase functions deploy mathcity-v1 --project-ref szloqepqhpaydjfjaedw
supabase functions deploy mathcity-admin --project-ref szloqepqhpaydjfjaedw
supabase functions deploy mathcity-cron --project-ref szloqepqhpaydjfjaedw
```

### Step 4: Authorize & Run Full Data Sync (Render PG → Supabase PG)
1. Take a fresh Render backup (`pg_dump --format=custom --no-owner`).
2. Run `DataMigrationEngine` with explicit `renderProductionExportApproved: true` and `stagingWriteApproved: true` against `szloqepqhpaydjfjaedw`.
3. Verify row counts and per-table SHA-256 checksums + coin wallet sums (`17 wallets`, `1,616 coins`).
4. Link legacy password users via `mathcity_admin_link_legacy_password_identity`.

### Step 5: Deploy Supabase-Backed Flutter & Admin Production Builds
**Flutter Standalone APK / Play AAB:**
```bash
flutter build apk --release --flavor standalone \
  --dart-define=BACKEND=supabase \
  --dart-define=SUPABASE_URL="https://<TARGET_REF>.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="<TARGET_ANON_KEY>"

flutter build appbundle --release --flavor play \
  --dart-define=BACKEND=supabase \
  --dart-define=SUPABASE_URL="https://<TARGET_REF>.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="<TARGET_ANON_KEY>"
```
**Vercel Admin Build (`admin/`):**
```bash
MATHCITY_ADMIN_BACKEND=supabase \
SUPABASE_URL="https://<TARGET_REF>.supabase.co" \
SUPABASE_ANON_KEY="<TARGET_ANON_KEY>" \
node admin/build.mjs
```

### Step 6: Smoke Test & Retiring Render
1. Verify `GET /functions/v1/mathcity-v1/health`, `GET /functions/v1/mathcity-v1/health/db`, student login, AI chat local solver, Premium Max-only lesson guard (403 for Pro, 200 for Max), Admin `/analytics/overview` (401/403/200), and Support Realtime messages.
2. Only after 100% live smoke pass on `jorlwvnjbbzxtvhqcggo`, suspend/delete Render `mathcity-ai-api`, `mathcity-ai-web`, `mathcity-ai-admin`, and `mathcity-ai-db`.
