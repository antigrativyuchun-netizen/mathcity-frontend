# MathCity AI client cutover report

**Status: PARTIALLY COMPLETED · Supabase client cutover BLOCKED.** This report records local repository evidence only. No Render request, production DB access/write, Supabase project query/write, deploy, push, merge, or paid service was used.

## Repository and branch

- Original app/admin repo: `/Users/mirzobek/Desktop/MathCity Ai`.
- New local branch: `feature/supabase-client-cutover`, created from `feature/logo-newyear` HEAD `d0e03e9c`.
- Before creating the branch, `git log main..HEAD --oneline` showed **54 existing commits** to inherit. The latest include `d0e03e9c` branding, `4a1d68ca` local branch note, `21054110` seasonal Home UI, and migration audit/auth-preparation commits. This branch retains the current app baseline rather than dropping its UI, billing, auth, and migration work.
- Separate backend checkout: `/private/tmp/mathcity-backend-migration-20261211`, branch `feature/supabase-full-migration`; its pre-existing modified `data/rag_knowledge.json` was left untouched. No backend code was changed in this task.
- The pre-existing app changes in `docs/API_REFERENCE.md`, `docs/FINAL_MIGRATION_REPORT.md`, `scripts/backup_db.sh`, `FULL_MIGRATION_AUDIT.md`, and `MATHCITY_FINAL_DEPLOYMENT_REPORT.md` remain outside this task commit. `data/rag_knowledge.json` also remains outside it.

## NIMA UCHUN O‘TMAYAPTI

| Symptom | Local code evidence | What can be concluded |
|---|---|---|
| Login returns 401 | Flutter sends `identifier` and `password` to `/auth/login` in `lib/core/auth/auth_service.dart:398-430`; `student_provider.dart:1273-1296` forwards credentials. Backend mounts `/api/auth` in `src/app.ts:147`; `src/modules/auth/auth.routes.ts:606-645` returns 401 `INVALID_CREDENTIALS` only when the username/email lookup fails or password verification fails. Invalid payload/empty identifier is 400; age rejection is 403. This handler does not require email confirmation. | The source contract agrees on the request shape. The actual Render response may come from an older/different deployment; without a permitted live request or deployment SHA, the user’s specific 401 cause is **UNVERIFIED**. No Render login was attempted. |
| `/health/db` returns 404 | No `/health/db` handler exists in the inspected backend source. It defines `/health`, `/ready`, `/health/live`, `/health/ready`, and `/api/health` (`src/app.ts:74-139`). Flutter probes `/health` then `/health/db` (`lib/core/network/api_client.dart:324-397`) and intentionally accepts 404 for the optional second probe. | A 404 is expected for this source version and does not by itself block warm-up. It does not prove which SHA is deployed on Render. |
| Client cannot switch safely to Supabase | `pubspec.yaml` has no `supabase_flutter` dependency. Existing `AppConfig` was Render-only; the app’s requests use its `/api` REST contract. | The current Supabase Edge function is not an API-compatible replacement. A direct base-URL substitution would break login and other routes. |

## Diagnostics and current migration coverage

| Area | Findings |
|---|---|
| Flutter API configuration | Before this task, `lib/core/config/app_config.dart:1-55` defined `API_BASE_URL` with a Render default and all `ApiClient` calls used that config. `auth_service.dart` uses the same API for login/registration/Google/Apple and password recovery. |
| Other client/admin URL references | Flutter Web’s account-deletion page and admin HTML also contained Render defaults. These now read separate public backend config files. The main Flutter app remains controlled by `AppConfig`. |
| Backend CORS | Express CORS reads configured origins and environment additions in `src/config/env.ts:22-26, 114-122` and `src/config/security.ts:41-69`; localhost is allowed, and the source has an explicit allowlist/domain matcher. The Edge function checks `config.allowedOrigins` and echoes only an allowed request origin (`supabase/functions/mathcity-v1/index.ts:1-28`). No live CORS settings were read. |
| Route parity | `FULL_MIGRATION_AUDIT.md` records 359 HTTP registrations (358 unique method/path pairs): 326 `LEGACY`, 33 `HYBRID`, and 12 Edge GET route matches. In the inspected Edge source, non-GET methods return 405 (`index.ts:54-65`). This is the prior audit’s source inventory, not a new hosted parity test. |
| Supabase schema/Auth/Functions | The local backend checkout contains 8 SQL migration files, one `mathcity-v1` Edge function, and four SQL test files. The Supabase CLI is not installed/on PATH and no Supabase MCP/read-only staging profile is available in this session. The previous `docs/FINAL_MIGRATION_REPORT.md` (2026-12-11) reports 67 hosted public tables, 16 imported but unconfirmed Auth accounts, one unlinked Google-only account, and incomplete API/admin parity. Those earlier results were not revalidated against staging today. Current hosted table/RLS/Auth/function state is therefore **BLOCKED/UNVERIFIED**. |
| Realtime/Storage/admin | Prior audit says support WebSocket was still legacy, the Edge function did not implement admin routes, and private media needed client integration. The current Edge GET-only handler provides no secure admin write contract, payments, AI generation, rewards/progress writes, or support Realtime. These flows remain **BLOCKED**. |

### Data-flow recommendation (implementation remains BLOCKED)

| Flow | Recommended target | Why / current limit |
|---|---|---|
| Login, registration, password reset, Google/Apple | Supabase Auth plus a server-validated identity/profile RPC or Edge handler | Legacy IDs and imported bcrypt identities need the documented mapping/recovery flow; staging SMTP and OAuth proof are missing. |
| Lessons and modules | Read-only PostgREST/RPC with a deliberately public catalog policy, or the existing catalog Edge GET | Current Edge has catalog GET handlers, but prior hosted report found only 15 visible lesson rows against 411 canonical lessons. Verify catalog completeness before switching. |
| Lesson progress, practice submissions, test attempts | Authenticated Edge Function calling transactional RPCs | Writes must bind `auth.uid()` to the mapped legacy user and calculate mastery/progress server-side. Current Edge is GET-only. |
| Coin/XP rewards and daily missions | Authenticated Edge Function + transactional, idempotent RPC/ledger | The client must not choose its reward amount or directly update balances. This write path is not implemented in the inspected Edge handler. |
| Leaderboard | RLS-scoped read view/RPC; Realtime only after channel/user scope tests | Do not expose private progress/balance fields; current Edge supports no Realtime subscription. |
| AI Ustoz and diagnostics | Edge Function proxy to Gemini; user-scoped AI history through RLS/RPC | Gemini credential/quota stays server-side. Current Edge offers limited history reads only, not generation. |
| Support chat | Authenticated Edge actions and per-thread RLS; Supabase Realtime after A/B subscription tests | Existing support is Express/WebSocket. No equivalent isolated Realtime implementation was verified. |
| Announcements | RLS/PostgREST for public reads; Edge Function for admin writes | Admin role must be checked server-side; current Edge admin actions are absent. |
| Payments/subscriptions and finance | Existing payment provider webhooks plus server-side Edge/backend verification and reconciliation | Never let client write payment status or entitlement. No Supabase verifier/webhook parity exists in current Edge. |
| Private media | Private Storage bucket with short-lived signed URLs issued after owner/thread authorization | Prior migration report says bucket private and empty; no Flutter signed URL client seam was validated in this task. |
| Admin users, reports, finance, support and announcements | Explicit server-side admin-role check in each Edge Function; no browser service-role key | Current Edge exposes no admin contract; admin build refuses Supabase mode until this is implemented. |

## Local changes

- `lib/core/config/app_config.dart` now defines `BackendProvider.render | supabase`, reads `BACKEND`, `API_BASE_URL`, `SUPABASE_URL`, and `SUPABASE_ANON_KEY` through compile-time defines, and keeps Render as the default. Only the public anon key is supported; no service-role key field exists.
- `AppConfig.logActiveBackend()` logs only the selected provider name. `main.dart` no longer logs the full URL. Render warm-up runs only for the Render provider.
- Supabase selection currently fails closed for legacy API calls. It does not fall back to Render. This prevents a partially migrated build from sending requests to the wrong service; it also means `BACKEND=supabase` is not yet a usable app build.
- `web/backend-config.js` centralizes the Render URL for the static account-deletion page. `admin/backend-config.js` and `admin/build.mjs` centralize admin configuration. Admin builds explicitly reject `MATHCITY_ADMIN_BACKEND=supabase` until server-side admin role enforcement and Edge actions exist.
- `test/app_config_backend_test.dart` tests default Render selection, provider parsing, URL normalization, and fail-closed Supabase selection.
- No dependency, migration file, DB schema, credential, or backend file was changed. `supabase_flutter` was not added because no verified staging Auth/API contract is available to initialize it safely.

## Verification

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | PASS — no issues found (5.3s). |
| `flutter test --no-pub` | PASS — **519 tests passed**, exit code 0. |
| Supabase selector regression | PASS — `flutter test --no-pub --dart-define=BACKEND=supabase test/app_config_backend_test.dart --plain-name 'selected Supabase backend never falls back to Render'`; one test passed and no network request was made. |
| `flutter build web --release` | PASS — `Built build/web`. Wasm dry-run emitted compatibility warnings from existing `flutter_secure_storage_web` and `flutter_tts` dependencies. Build used the default Render configuration, not Supabase credentials. |
| Android debug APK | PASS — `flutter build apk --debug --flavor standalone`; artifact `build/app/outputs/flutter-apk/app-standalone-debug.apk`. Gradle/AGP/Kotlin upgrade warnings did not fail the build. |
| Admin build and JS syntax | PASS — local admin build with placeholder `https://example.invalid`; JavaScript syntax checks passed. A `MATHCITY_ADMIN_BACKEND=supabase` build was refused with the intended “admin routes and server-side role checks are not ready” guard. No network call was made. |
| Privileged artifact scan | PASS — scanned 172 web/admin files and 722 APK archive entries; 0 service-role key name/value patterns, `sb_secret_` prefixes, privileged-role JWTs, or direct Gemini endpoint matches. No existing standalone scanner file was found, so this was an equivalent local read-only scan, not a rerun of a repository test. |
| Staging smoke tests | **BLOCKED** — no staging read-only profile/CLI and no staging student/admin accounts, SMTP inbox, or OAuth/sandbox access. No Supabase login/data request was made. |
| Backend test suite / iOS build | Not run — backend source was not changed; iOS/Xcode build was not requested in the local checks. |

## Remaining BLOCKED work

1. **Supabase Auth:** add and initialize `supabase_flutter`; implement login, registration, username availability/uniqueness, Google/Apple OAuth, password recovery, logout and refresh only after staging email confirmation, redirects, provider settings, and session contract are verified. The current Express login does not require verified email; the Supabase import report says all 16 legacy accounts are unconfirmed. Do not auto-confirm or email those users without an approved SMTP/recovery plan. Safely linking the Google-only account requires its verified provider subject; do not link on email alone.
2. **Data/API parity:** choose and implement an Edge/RPC or RLS route for each lesson/module, progress, rewards/coin/XP, leaderboard, daily mission, AI, support, announcement, and payment flow. Money and rewards must remain server-authoritative. The 12 Edge GET matches do not cover the 359-route contract.
3. **Realtime and Storage:** implement and test user/thread isolation for support and leaderboard, plus private bucket signed URLs. No current realtime subscription or signed URL cutover was validated.
4. **Admin:** implement Supabase admin login and server-side role-checked Edge operations before enabling the admin provider. Do not put service-role credentials in browser config.
5. **Staging acceptance:** verify live schema/RLS and deployed Edge functions read-only first. Then use two staging students and a staging admin to test login, registration, recovery, lesson, progress, rewards, AI, support, and admin flows. Keep every write within staging and collect A/B isolation evidence.
6. **Environment and delivery:** create a local ignored `.env.local` or use protected build variables for `SUPABASE_URL` and anon key only; configure Gemini and other privileged values on the server. Verify web/APK/AAB release artifacts after adapters exist. Never use production credentials for local builds.

## Render stop criteria

Keep Render online and retain the current Render default. Consider stopping or suspending it only after **all** of these have documented evidence: 359-route contract coverage or an approved retirement map; complete Auth/recovery/OAuth and legacy-user mapping; RLS and A/B isolation tests; server-authoritative coin/XP/payment behavior and reconciliation; AI secret/quota controls; support Realtime and private media; admin server-side role checks; web/mobile release and rollback rehearsal; and at least 14 days of observed stable traffic after a separately approved cutover. Per the task instruction, do not suspend or delete any Render service/database until the user gives a separate written instruction. No cutover or shutdown was started here.

## User actions required to unblock

- Provide/enable a verified **staging-only, read-only** Supabase CLI/profile in the local environment, without pasting credentials into chat. Confirm which project is staging; the current checkout’s linked metadata alone is not proof of environment.
- Provide two disposable staging student identities and one staging admin identity, plus a test SMTP inbox and the permitted Google/Apple OAuth configuration for staging.
- Decide the legacy-account experience: (A) require password reset/reconfirmation for imported but unconfirmed users, or (B) approve another recovery plan. Confirm how to handle the unlinked Google-only account after its verified provider subject is available.
- Provide staging-only payment sandbox and AI test/quota setup if those flows are to be exercised. No purchase or paid service is needed for local work.
- After the implementation has parity and staging evidence, review a separate cutover/rollback plan. Render shutdown remains a later written decision after the 14-day observation window.

No production-facing change was made. No push, merge, or deploy was performed.
