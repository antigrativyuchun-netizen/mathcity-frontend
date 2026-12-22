# MathCity AI staging results

**Last updated:** 2026-12-14

**Branch:** `feature/supabase-client-cutover` in `/Users/mirzobek/Desktop/MathCity Ai`
**Result:** full migration remains **BLOCKED**. The requested ref is healthy and host-side read-only database connectivity succeeded, but the Supabase API/runtime environment separation is not fully proven, the remote role cannot read Auth/Storage metadata, and no data was imported. The CLI provisioned a temporary login role during its preview; after the user explicitly approved cleanup, the role and counterpart were removed and their absence was verified read-only. The eight SQL migrations and the new data engine were exercised only in local synthetic environments.

## Safety boundary

- No Render database was queried, dumped, or changed. Only the exact Supabase ref supplied by the user was contacted. The CLI labeled the project `mathcity-staging · production`; the user confirmed that this exact ref is the intended staging project despite that label. The label mismatch remains a configuration discrepancy. No other Supabase project was contacted.
- No migration, seed, Auth account, Storage object, or user-data row was applied to Supabase remotely. A separate local PostgreSQL 18 harness applied the SQL files against synthetic Auth/Storage schemas. The two passwordless Supabase CLI calls provisioned/refreshed a platform-managed temporary database login role. After the user explicitly approved cleanup of only the expired CLI-managed role(s), the Management API returned HTTP 200 and the read-only catalog query confirmed zero matching role records. This was an unintended remote role-metadata side effect; the approved cleanup is disclosed below.
- No service-role key, password, URL value, or database credential is recorded here.
- The frontend working tree’s pre-existing protected files remain outside this report’s commit: `docs/API_REFERENCE.md`, `docs/FINAL_MIGRATION_REPORT.md`, `scripts/backup_db.sh`, `FULL_MIGRATION_AUDIT.md`, and `MATHCITY_FINAL_DEPLOYMENT_REPORT.md`. The backend checkout’s pre-existing `data/rag_knowledge.json` remains untouched.

## Stage 1 — preconditions and account readiness

| Check | Result | Evidence |
| --- | --- | --- |
| `SUPABASE_URL` present | PASS | Local `.env.local` presence-only check. |
| `SUPABASE_ANON_KEY` present | PASS | Local `.env.local` presence-only check; value was not printed. |
| `STAGING_DATABASE_URL_READONLY` present | PASS | Local `.env.local` presence-only check. |
| Read-only pooler target and TLS configuration | PASS | `.env.local` parser confirmed the supplied Session Pooler host, port `5432`, database `postgres`, requested project suffix, existing `codex_readonly` role, and `sslmode=require`. No credential value was printed. |
| Codex sandbox DNS/TCP to pooler | BLOCKED | Sandbox `getaddrinfo` and TCP probe both failed with `gaierror`. |
| Mac host DNS/TCP 5432 | PASS | Approved host-side comparison resolved the supplied pooler and opened TCP 5432. Only the address count was recorded. |
| Read-only staging connection / `SELECT 1` | PASS | Host-side `psql` returned `transaction_read_only=on` and `1`; no write query was sent. |
| Existing staging test users | PARTIAL | The user confirmed all three accounts are absent. The read-only DB profile cannot SELECT from `auth.users`, so absence was not independently verified. Three unique 64-character random passwords are present locally; no Auth users were created. |
| `.env.local` preservation | PASS | The three new password variables were appended; all previous lines were preserved. The file is ignored by Git (`.gitignore:45`) and now has owner-only permissions (`0600`). |

Generated local password variable names (values intentionally omitted):

```text
STAGING_STUDENT_A_PASSWORD
STAGING_STUDENT_B_PASSWORD
STAGING_ADMIN_PASSWORD
```

The generated credentials do not create the Auth accounts. If a requested account is later found to exist, use its current password instead; do not overwrite it with the generated value. Do not send passwords in chat.

## Stage 2 — schema and RLS plan (not applied)

Local source inventory found 8 Supabase SQL migration files and 4 SQL test files in `/private/tmp/mathcity-backend-migration-20261211/supabase/`. Existing migration files were not changed. A local read-only SQL source scan found the following apply surface:

| Migration | Local contents / risk |
| --- | --- |
| `20261211000100_legacy_schema.sql` | Creates 67 public tables and 7 enum types, applies RLS to every public table in its `DO` block, revokes direct client access/default privileges, and defines no row data inserts. Includes `public._prisma_migrations` as an application history table. |
| `20261211000200_student_identity.sql` | Creates `mathcity_private.user_identities` with RLS and a student-profile security-definer RPC. |
| `20261211000300_private_media.sql` | Inserts the private `mathcity-ai-images` row into `storage.buckets`; this is a real metadata write and may fail if that bucket already exists. Bucket state is not visible to the configured read-only role. |
| `20261211000400_ai_history.sql` | Creates an owner-scoped AI-history RPC. |
| `20261211000500_password_identity_link.sql` | Creates a service-role-only legacy password identity-link RPC. Its `INSERT` is inside the function body and does not run during migration. |
| `20261211000600_auth_identity_mapping.sql` | Drops the previous overload and creates the text-ID-aware service-role-only link RPC. Its `INSERT` is inside the function body and does not run during migration. |
| `20261211000700_lesson_catalog_read.sql` | Creates a lesson-catalog read RPC. |
| `20261211000800_module_catalog_read.sql` | Creates module and lesson read RPCs. |

The initial scan was source inspection and showed schema creation only; it did not import existing users, subscriptions, coins, results, or other records. No migration file was changed. Mac-host CLI `3.6.0` previously accepted `--remote=<ref>` and `db push --dry-run`. A fresh local help invocation was blocked because the sandbox CLI tried to write `~/.supabase/telemetry.json`; it made no remote request. Local execution evidence is in the Task 8 continuation section below.

The current read-only catalog view showed zero `public` application tables and no visible `mathcity_private` or `supabase_migrations` schemas. It cannot read Auth or Storage tables. Prior audit documents describe a different hosted project and cannot establish this target’s 67-table inventory or RLS state. Do not generate a blanket “67 tables” migration from that historical count. Obtain an approved read-only catalog view of all application tables, RLS flags, `anon`/`authenticated` grants, policies, security-definer functions/search paths, storage bucket privacy, and migration versions. Draft a **new additive migration only for verified gaps**; leave all existing SQL untouched. Avoid blanket grants or revokes until each required RPC/table dependency is reviewed.

CLI 3.6.0 preflight and side-effect findings:

- Official CLI documentation says `migration list` reads local/remote migration history and `db push --dry-run` prints what would be applied without applying migrations. CLI v3 accepts `--remote=<ref>`, which was set to the user-specified project ref in both commands. [CLI migration list reference](https://supabase.com/docs/reference/cli/supabase-migration-list), [hosted/local CLI guide](https://supabase.com/docs/guides/local-development/local-and-hosted-projects).
- The commands were run from an isolated temporary directory with only the 8 existing migration SQL files; no `roles.sql` or seed file was copied.
- Both commands printed `Initialising login role...`. Supabase documents that passwordless CLI access can provision a temporary `cli_login_postgres` role. A read-only `pg_catalog.pg_roles` check initially found one matching role with login enabled; a later check showed its password validity had expired. Following explicit user approval, the documented Management API cleanup returned HTTP 200. A subsequent read-only catalog query found zero matching CLI-managed role records. No SQL role deletion was issued. [Supabase temporary CLI login role guidance](https://supabase.com/kb/troubleshooting/permission-denied-when-deleting-the-cli_login_postgres-role).
- `supabase migration list --remote=szloqepqhpaydjfjaedw`: exit 0; 8 local versions, no remote versions listed.
- `supabase db push --remote=szloqepqhpaydjfjaedw --dry-run`: exit 0; output `dryRun=true` and listed all 8 local migrations as pending, while stating they would not be pushed. This did **not** apply migrations, but the temporary login-role provisioning means the invocation was not free of remote side effects.
- Post-run read-only checks found no `supabase_migrations` schema/table and no `public._prisma_migrations` table. No migration history metadata was created. The CLI described the exact ref as project `mathcity-staging` with environment label `production`; the user confirmed this exact ref is the intended staging project. The project’s CLI environment label still differs from that classification and should be checked during the final pre-apply review.

Do not rerun passwordless CLI commands under the no-role-change constraint. A later CLI run without temporary-role provisioning requires the project database password via a protected local mechanism; the existing read-only DSN is not that credential. That credential has not been supplied or placed in `.env.local`. The user must approve any new credential use separately. The temporary role record was removed through the documented Management API after explicit user approval; a read-only catalog check verified no matching role remains.

Version-compatible isolated preview recipe (not a command to apply):

```sh
# Isolate CLI state and migration files from any existing project link.
STAGE_DIR="$(mktemp -d /private/tmp/mathcity-supabase-stage.XXXXXX)"
cd "$STAGE_DIR"
supabase init
mkdir -p supabase/migrations
cp /private/tmp/mathcity-backend-migration-20261211/supabase/migrations/*.sql \
  supabase/migrations/

# Do not leave the DB-password prompt blank: passwordless CLI access provisioned
# a temporary role on the target. Link only this isolated directory to the exact
# target, and type the separately approved database password only at the CLI's
# hidden prompt. Do not put it in command arguments, shell history, or .env.local.
supabase link --project-ref szloqepqhpaydjfjaedw
supabase migration list --remote=szloqepqhpaydjfjaedw
supabase db push --remote=szloqepqhpaydjfjaedw --dry-run
```

The displayed preview commands above are the exact 3.6.0 syntax, but must remain blocked until the user separately approves use of a database-owner credential via the hidden CLI prompt. The user has confirmed the exact ref is intended staging despite the CLI's `production` environment label; retain that discrepancy in the pre-apply review. This new privileged credential is not the existing read-only DSN; do not send it in chat, put it in command arguments, or add it to `.env.local`. After the catalog and migration set are reviewed, any new additive migration must be made separately and previewed again.

**Apply command shown for later approval only; it has not been run:**

```sh
# Run in the isolated work directory after secure link, reviewed preview,
# confirmation of the exact target, and separate written apply approval.
supabase db push --remote=szloqepqhpaydjfjaedw
```

This command would apply all 8 pending migrations, create Supabase's `supabase_migrations.schema_migrations` history table, create the 67-table legacy schema and functions, and insert the private Storage bucket metadata row. It does not copy legacy records. It may partially advance if an individual migration fails after earlier files succeed; the bucket insert is a known duplicate risk because Storage metadata is unreadable. The broad client-privilege revokes/RLS setup can also leave client features unavailable until all intended RPCs and data are deployed. Before any apply, all of the following must be true: the user-confirmed staging target remains exactly `szloqepqhpaydjfjaedw`; the CLI/dashboard environment-label discrepancy is rechecked; an owner-approved read-only check verifies Storage bucket state and current schema/grants; the dry-run lists only the reviewed 8 migration files; the database-owner password is entered through a protected local prompt, separate from the read-only DSN; and the user gives separate written approval for that exact staging apply. If any migration changes or the dry-run includes unreviewed content, stop. Never use `db reset`, `--include-all`, `prisma migrate deploy`, `prisma migrate resolve`, or `--yes` for this stage.

For Prisma D-01, use only `prisma migrate status` with the staging read-only role. The previous audit records a failed unfinished migration and checksum mismatch in legacy history. Do not alter Prisma migration SQL or mark a migration resolved. Reconcile D-01 in an isolated database snapshot only; production/Render access is explicitly out of scope here.

## Stages 3–6 — data, Auth, backend, isolation

| Area | Result | Evidence / next safe check |
| --- | --- | --- |
| Render `pg_dump`, local copy, staging import, row-count/checksum comparison | BLOCKED | It conflicts with the instruction not to touch Render or production data. No Render connection was attempted. It requires a revised scope or an owner-provided staging-safe snapshot; this task’s current no-Render rule takes precedence. |
| Password hash format | PARTIAL | Local backend source uses `bcryptjs`, treats `$2…` as bcrypt, and verifies via `bcrypt.compareSync` (`src/utils/repository.ts:2, 2010-2015`). No hash value was read. |
| Legacy user status | BLOCKED / historical only | Current catalog has no `public.users` or `mathcity_private.user_identities`; the read-only role cannot SELECT from Auth. No current LINKED/UNLINKED/CONFLICT counts can be established. The 16/1 report is historical only. Do not link the Google account by email alone. |
| Node `/health/db` | PARTIAL | Added `GET /health/db` on backend branch `feature/supabase-client-cutover` (`src/app.ts:102`, handler `src/health/dbHealth.ts:6-38`). It issues only `SELECT 1`, returns generic 200/503 status, and does not return exception/connection details. Focused handler tests passed 3/3 and `npm run build` passed. A real HTTP test server could not bind localhost (`EPERM`); the unit tests invoke the handler directly. The backend was not started against staging. The backend checkout still has its pre-existing dirty `data/rag_knowledge.json`, untouched. |
| Lessons/progress/rewards | BLOCKED | No staging request made. Existing Edge source has catalog/history GET handlers and rejects non-GET methods; it does not implement progress or reward writes. Test read scopes first; writes require a reviewed server-side transaction/RPC and staging writer approval. |
| AI Ustoz | BLOCKED | No staging request made. Gemini must remain server-side. Test conversation A/B ownership only after users and Edge behavior are verified; no direct Gemini call from Flutter. |
| Support chat/Realtime | BLOCKED | No Supabase support Realtime route was verified. Existing support SQL isolation fixture is local test code only; it was not run against staging. |
| Admin role/auth | BLOCKED | The inspected `mathcity-v1` Edge handler has no admin endpoint. Require server-side role validation from trusted `app_metadata`/database role, student 403, anonymous 401, and no service-role credential in browser artifacts before enabling admin staging tests. |

### A/B and authorization test plan

Run only after staging connectivity and disposable account credentials are verified. Use the anon key plus each account’s own access token; do not use a service-role key for client-path tests.

| Test | Expected evidence |
| --- | --- |
| A and B call their own student profile/balance read | Each response maps to that session’s identity; no email, date of birth, private fields, or other account’s balance appears. |
| A requests B’s profile, progress, test result, or AI conversation ID | `403`/`404` or empty owner-scoped response; never B’s private row. Capture only status and redacted test IDs. |
| A/B coin and XP access | Both can read only their own values. SQL privilege checks show authenticated clients cannot directly update wallet/ledger/XP tables. Do not probe with an UPDATE that might succeed. |
| A/B AI history | A’s list contains only A’s conversations; A requesting B’s conversation ID returns no B content; repeat in reverse. |
| Support chat | A and B subscribe/send only within their own threads; cross-thread subscribe/read/send is denied. No current staging test performed. |
| Admin | Anonymous access returns 401; student token returns 403; approved admin role succeeds only on allowed admin routes. Role is verified server-side and cannot come from user-editable metadata. Current Edge lacks those routes, so this test is presently BLOCKED. |
| Database/RLS | Read-only catalog inventory found no `public` application tables and no visible policy rows; Auth/Storage schemas are not readable by this profile. Current app table grants, bucket privacy, and signed-URL ownership are not confirmed. |

`supabase/tests/student_isolation.sql` contains synthetic profile/coin/AI-history isolation assertions, including direct wallet update denial, inside a rollback transaction. It ran in the local PostgreSQL harness with synthetic Auth/Storage schemas. This verifies the SQL contract against PostgreSQL, not the actual Supabase Auth/Storage services or staging project.

## Stage 7 — acceptance and rollback

| # | Acceptance criterion | Status |
| ---: | --- | --- |
| 1 | Configuration and requested staging identity | PARTIAL — exact ref and owner confirmation are recorded; a targeted Management API GET returned the matching name and healthy status. The project API has no `environment` or `parent_project_ref`; CLI labels the standalone target `production`, and Flutter/Admin/Render runtime isolation is not fully confirmed. |
| 2 | Test identities and passwords | PARTIAL — user confirmed they are absent and local passwords were generated; Auth accounts were not created. |
| 3 | Schema and all current application tables’ RLS | PARTIAL — all 8 files apply on a local PostgreSQL 18 harness, with 67/67 public tables RLS-enabled and SQL fixtures passing. Remote application schema, policies, grants, Auth and Storage state remain unreadable/unknown. |
| 4 | Data preservation, counts, checksums | BLOCKED — Render export conflicts with current no-Render rule. |
| 5 | Auth/hash mapping and recovery | PARTIAL — bcrypt source confirmed; 16/1 mapping is historical only. |
| 6 | Local Node backend and `/health/db` on staging | PARTIAL — local endpoint, 3 focused tests, and TypeScript build pass; staging DB and HTTP process not exercised. |
| 7 | Lessons, progress, coins and XP | BLOCKED — no staging tests; write routes are not implemented in the inspected Edge function. |
| 8 | AI and support isolation | BLOCKED — no staging requests or Realtime verification. |
| 9 | Admin role and database security checks | BLOCKED — no Auth role data or Storage policy access; public app schema is absent, public grants could not be fully audited, and Edge admin routes are absent. |
| 10 | Full tests, accepted rollback and cutover readiness | BLOCKED — full backend tests could not bind loopback in the sandbox (`listen EPERM`); no staging E2E, data sync, rollback drill, or cutover occurred. |

**Readiness:** 0/10 criteria fully complete (**0%**); 5 are partial and 5 are blocked. This is the share of fully completed acceptance criteria, not a general engineering score. Database reachability, local SQL tests, and a dry-run do not establish remote schema, Auth, data, or feature parity.

No cutover occurred. Preserve the existing Render service and its data; keep clients on the existing default until parity and approved staging tests pass. If a staging-only additive migration is later applied and verification fails, stop further applies and restore the staging project from its approved pre-change snapshot. Do not run a rollback migration or alter migration history without a separately reviewed plan. The user confirmed this exact ref is the intended staging project; the CLI's `production` label remains a discrepancy to recheck before any write.

## Follow-up — supplied Session Pooler endpoint

The user supplied `aws-1-ap-northeast-2.pooler.supabase.com:5432` for project `szloqepqhpaydjfjaedw`. The existing read-only username/password were preserved; only the connection query was amended to require SSL. Safe metadata checks confirmed the target host/port/database/project suffix and read-only role, file mode `0600`, three present and distinct local test-password variables, and that `.env.local` is git-ignored (`.gitignore:45`). No values were emitted.

Sandbox DNS and TCP checks fail with `gaierror`; the approved Mac host resolves the pooler and connects to TCP 5432. Host-side `psql` returned `transaction_read_only=on` and `SELECT 1` returned `1`. CLI 3.6.0 resolved the exact requested ref and labeled it `mathcity-staging · production`; the user confirmed it is the intended staging project. `migration list` showed 8 local versions and no remote versions; `db push --dry-run` exited 0 and listed all 8 local migrations as pending. No migration, seed, or history table was applied/created. Both commands provisioned/refreshed a temporary CLI login role. A later read-only `pg_roles` check showed its validity had expired (`rolcanlogin=true`, `rolvaliduntil > now()` false). After explicit user approval, the Management API cleanup returned HTTP 200; a subsequent read-only `pg_roles` query confirmed zero matching role records.

The read-only catalog inventory by non-system schema was: `public` 0 tables/0 RLS; `auth` 27/16; `storage` 10/10; `realtime` 3/1; `vault` 1/0; `extensions`, `graphql`, `graphql_public`, and `pgbouncer` 0 tables. `pg_policies` returned no visible rows. `mathcity_private`, `supabase_migrations`, and `public._prisma_migrations` were absent from the catalog view. `public` has schema usage, and `public.users` is absent, so that application table is not merely hidden by table SELECT privilege. Auth and Storage schemas are not usable by this role, and `auth.users`, `auth.identities`, and `storage.buckets` have no SELECT privilege. Therefore Auth mapping and bucket visibility could not be inspected. Current 17-account LINKED/UNLINKED/CONFLICT counts are **BLOCKED/UNKNOWN**. The prior audit’s 16 linked password identities and one Google-only unlinked identity are historical evidence for a prior Supabase environment, not proof about this target. The local backend source still contains 8 SQL migrations and 4 SQL test fixtures; they were inspected, not applied. Existing migrations remain unchanged.

Minimal read-only privilege plan (not applied): prefer an authorized operator to return sanitized aggregate counts without personal fields. If direct access is required, grant `USAGE` only on the needed schemas and column-level `SELECT` on `public.users(id)`, `mathcity_private.user_identities(auth_user_id, legacy_user_id)`, `auth.users(id)`, `auth.identities(user_id, provider)`, and `supabase_migrations.schema_migrations(version)`. For Storage visibility, limit to `storage.buckets(id, name, public)`. Do **not** grant table-wide SELECT on `auth.users`, which can expose password hashes and auth tokens. The relevant app/mapping/migration tables are currently absent, so grants cannot yet be applied. Any grant change is a staging write requiring separate approval.

No staging Auth accounts were created. Although the user earlier authorized their creation once connectivity is available, the latest instruction requires separate approval before any staging write. Account creation and schema apply therefore both remain pending. Before either, present the exact operation and target; schema apply must additionally confirm the CLI environment label, explicit project ref, and reviewed dry-run output. The staging writer credential must remain separate from `STAGING_DATABASE_URL_READONLY` and must never be placed in frontend configuration.

## Required unblockers

1. Continue remote read-only checks through the approved Mac host path; the Codex sandbox cannot resolve the pooler. Do not broaden or print the connection credentials.
2. The user confirmed all three staging Auth accounts are absent, but the read-only profile cannot verify that from `auth.users`. Keep their distinct local passwords; before creating accounts, show the exact staging operation and obtain separate write approval.
3. Provide an approved read-only catalog path with SELECT access to required Auth/mapping/Storage metadata, or share sanitized aggregate results from an authorized operator. Do not alter grants as part of this task.
4. The CLI preview ran, but passwordless CLI access provisioned a temporary database role. The user approved cleanup; the Management API returned HTTP 200 and the read-only catalog recheck found zero matching role records. Do not rerun passwordless CLI commands.
5. To rerun CLI v3.6.0 without provisioning that role, the project database password must be entered at `supabase link`'s protected local prompt in an isolated workdir. This is a new privileged credential and needs separate approval; never send it in chat or store it in the read-only/frontend config.
6. The user confirmed this exact project ref is intended staging despite the CLI `production` label. Recheck the environment label/discrepancy in the pre-apply review.
7. Keep the Render data-copy step blocked unless the no-Render/no-production-data instruction is explicitly revised, or provide an approved sanitized staging snapshot locally.

No migration push, deployment, main checkout, Render operation, Auth/data/Storage write, or user-data import was performed. Only the user-specified Supabase ref was contacted; the user confirmed that ref is the intended staging project despite the CLI's `production` label. A temporary Supabase CLI login role was provisioned there; after explicit user approval, the documented Management API cleanup returned HTTP 200 and a read-only catalog query verified no matching role records remain.

## Task 8 continuation — project classification, local SQL tests, and data engine

**Updated:** 2026-12-14. The targeted read-only Management API GET for `szloqepqhpaydjfjaedw` was made on 2026-12-13. This continuation made no staging database query, schema apply, Auth/Storage write, Render request, push, merge, deployment, or other remote request.

### Project classification and local config comparison

| Surface | Result | Evidence |
| --- | --- | --- |
| Supabase project metadata | PARTIAL | The one-ref GET returned a matching project ID, name `mathcity-staging`, region `ap-northeast-2`, and status `ACTIVE_HEALTHY`. The response had no `environment` or `parent_project_ref` field. No API key or database credential was read or printed. |
| CLI `production` label | PARTIAL | Supabase CLI reported `mathcity-staging · production`. Current CLI docs describe target environment values as `production`, `branch`, or `unverified`; the project API response has no environment/parent field. Best supported explanation: this is a standalone project rather than a Supabase branch, so the CLI classifies the root target as `production`. That label alone does not prove what data it contains or establish isolation. [CLI target metadata](https://supabase.com/docs/reference/cli/global-flags), [Supabase environment guide](https://supabase.com/docs/guides/deployment/managing-environments). |
| Flutter | PARTIAL | `lib/core/config/app_config.dart:33-35` reads `SUPABASE_URL` and anon-key values from build-time defines; no project ref is hardcoded in the Dart source. The ignored `.env.local` has the requested ref, but Flutter does not automatically consume that file unless the build command passes it. |
| Admin panel | BLOCKED | No Supabase project ref or URL was found in `admin/backend-config.js`; no admin deployment dashboard/runtime value was queried. The active project ID therefore cannot be confirmed from this checkout. |
| Render backend | PARTIAL | `render.yaml` still declares `DATABASE_URL` from Render’s `mathcity-ai-db`; it contains no Supabase project ref. Render dashboard environment values were not queried. The protected historical `docs/API_REFERENCE.md` and `docs/FINAL_MIGRATION_REPORT.md` contain another ref, but those are reports, not confirmed runtime configuration, and were not changed. |
| Staging/production isolation | BLOCKED | The owner confirms this ref is intended staging, but the Supabase project object does not expose a staging environment/parent marker, Flutter receives its URL dynamically, and Admin/Render runtime settings were unavailable. No remote write was attempted while this remained unproven. |

### Local PostgreSQL 18 migration harness

Docker is unavailable in this workspace, so the full Supabase local stack could not be started. Instead, a temporary PostgreSQL 18 cluster used only a Unix socket under `/private/tmp`; `auth.users`, `auth.uid()`, `storage.buckets`, Supabase roles, and a local migration-history table were synthetic test fixtures. The cluster and its data directory were deleted after the run. No remote endpoint was used.

| Check | Result | Evidence |
| --- | --- | --- |
| Apply all 8 migration files in order | PASS | Each of the exact files listed above completed in its own local transaction. |
| Existing SQL fixtures | PASS | `auth_identity_link.sql`, `lesson_catalog_read.sql`, `module_catalog_read.sql`, and `student_isolation.sql`: 4/4 passed. |
| Public schema catalog | PASS (local harness) | 67 public tables; 67 have RLS enabled; 147 indexes; 0 non-internal triggers; 0 `pg_policies` rows. |
| Storage fixture | PASS (local harness) | One private synthetic bucket row was created by migration 003. This does not establish whether that bucket already exists on staging. |
| Migration-history fixture | PASS (local harness) | Eight versions were recorded in the harness’s synthetic `supabase_migrations.schema_migrations`; this is not a CLI apply or remote history check. |
| Supabase Auth/Storage service integration | BLOCKED | The SQL tests used synthetic schemas/tables and did not start the Supabase services because Docker is unavailable. |

The local result confirms that all eight SQL files execute against a fresh PostgreSQL schema with the required Auth/Storage-shaped objects. It also confirms that there are no explicit RLS policies in this migration set; access relies on revoked direct grants plus the reviewed RPCs. It does not resolve the staging bucket conflict, existing grants, or data drift. Existing migration files remain unchanged.

### Code-level endpoint and background-job parity

This is a source inventory, not an end-to-end migration test. Backend source is in `/private/tmp/mathcity-backend-migration-20261211`; no Render runtime was queried or changed.

| Area | Local source evidence | Supabase-side evidence | Status |
| --- | --- | --- | --- |
| Express API families | `src/app.ts:151-183` mounts auth, lessons/modules, practice, games, AI, city, coins/XP, tasks/achievements, analytics/profile/activity/settings, students, subscriptions/Google Play, admin, payments, media, exercises, announcements, pricing/promotions, pro-lessons, and support. | `supabase/functions/mathcity-v1/index.ts:31-62` accepts only `GET /health`, `/students/me`, `/coins/balance`, `/lessons`, module list/detail/lessons, and AI conversation history/detail. | BLOCKED — Edge Function rejects the other paths with 404, and its method gate rejects mutations with 405. |
| Identity and authorization | Existing backend has legacy auth/session routes and admin guards. | The inspected Edge Function accepts bearer tokens for a few reads, but has no auth/session, account-deletion, or admin route. | BLOCKED — no complete Supabase Auth/JWT/admin-role parity or client login cutover was verified. |
| Business writes | Backend has progress, practice, game, city purchase, rewards, subscriptions, payments, support and media mutation routes. | Current Edge code is GET-only; the reviewed public SQL functions cover a subset of catalog/read behavior and do not provide the full mutation surface. | BLOCKED — coins, XP, progress, subscription entitlement, and payment state must be changed only through reviewed server-side transactions/RPCs. |
| Integrations | Backend source includes Gemini, Google Play reconciliation, Click/Payme handling, SMS, media and support WebSockets. | No complete Edge/service replacement or staging E2E evidence was found for these integrations. | BLOCKED — preserve each provider contract and independently verify secrets remain server-side before cutover. |
| Background work | `src/modules/reminders/smsScheduler.ts:83-96` schedules SMS checks every 15 minutes. `src/server.ts:316-385` runs subscription/payment expiry and Google Play reconciliation every minute, plus a daily PostgreSQL backup. | No equivalent scheduled functions/worker or backup/restore drill was verified in this repository. | BLOCKED — design and test each job’s retry, idempotency, alerting and ownership before switching traffic. |
| Startup database mutations | `src/server.ts` runs `prisma migrate deploy` when `DATABASE_URL` is present; `src/server.ts:61-282` defines and invokes `ensureSupportTables()` DDL on DB connect. | These operations are not a reviewed Supabase cutover mechanism. | BLOCKED — do not point the current Render-startup path at staging; separate migration execution from application startup and review the target-specific schema first. |

No endpoint or background job is marked migrated based on source presence alone. Existing Render routes and jobs remain in service; the parity gaps above prevent a claim that Supabase can replace Render today.

### Local Data Migration Engine

Added on backend branch `feature/supabase-client-cutover`:

| File | Contents | Status |
| --- | --- | --- |
| `src/db/dataMigrationEngine.ts` | Prisma-DMMF registry for 66 models, dependency ordering, protected JSONL export (`0700` directory/`0600` files), per-table SHA-256, row-count and FK checks, idempotent transactional upserts, target conflict detection, post-import checksums, coin-wallet count/sum/min/max comparison, and fail-closed Prisma connection target verification. User IDs remain unchanged. | PASS (local unit tests/build) |
| `tests/dataMigrationEngine.test.ts` | Synthetic checks for archive permissions, dates/JSON/binary values, checksums, FK gaps, repeated imports, target conflicts, staging/Render guards, connection target verification, and linked/unlinked/conflict mapping classification. | PASS: 7/7 |

The engine derives the 66 Prisma models and imports 63 application models; it records but does not copy `AuthSession`, `RefreshToken`, or `RateLimitEntry`. Auth mapping is classified only from explicit ID pairs and verified Auth IDs; it never links users by email. `MediaBlob` bytes are included as a Prisma table, but external S3/R2/Cloudinary objects still need a separately verified asset adapter. Any archive contains password hashes and other private rows, so export creates private files outside the repository. No real or remote user export/import was run; the integration fixture used only five synthetic rows in temporary local databases.

| Backend verification | Result | Evidence |
| --- | --- | --- |
| Focused engine tests | PASS | `npm test -- --runTestsByPath tests/dataMigrationEngine.test.ts`: 1 suite, 7 tests passed. Includes rejection of a localhost Prisma target when the requested import target is staging, plus acceptance of only the exact staging project ref encoded in the pooler username. |
| TypeScript build | PASS | `npm run build` completed without diagnostics. |
| Prisma adapter integration | PASS (local only) | Two temporary PostgreSQL databases each applied all 8 migrations. Five synthetic rows (user, wallet, coin transaction, subscription, binary media blob) exported/imported; repeat import preserved counts, IDs, bytes, and wallet sum `207`. Five selected models verified; temporary cluster and archive were deleted. |
| Current Prisma connection target guard | PASS (local unit test) | `src/db/dataMigrationEngine.ts:208-275,817-832`; `tests/dataMigrationEngine.test.ts:214-255`. Unknown hosts, missing TLS mode, or a project ref mismatch throw before bundle validation or writes. |
| Full backend test suite | BLOCKED | `npm test` exited non-zero before the last DMMF registry test was added: 13 suites passed, 39 failed, 1 skipped; 1008 tests passed, 292 failed, 6 skipped (1306 total). Captured failures were HTTP tests denied localhost bind with `listen EPERM 127.0.0.1` in the sandbox. The protected `data/rag_knowledge.json` remains untouched; the suite was not rerun with broader permissions. |

The engine itself requires an explicit `renderProductionExportApproved` flag for Render production exports. Staging imports require `stagingWriteApproved` and the exact `szloqepqhpaydjfjaedw` ref; the Prisma adapter additionally verifies that its resolved connection URL points to that same ref and explicitly requires TLS before it reads the bundle or writes. Neither path was invoked against a remote database. This guard does not establish the target's data classification; the owner-confirmed staging intent and CLI `production` label discrepancy remain separately documented.

### Continuation status

| Work area | Status | Next requirement |
| --- | --- | --- |
| Project classification | PARTIAL | Confirm CLI/dashboard environment semantics and inspect active Admin/Render runtime config through a read-only owner path. |
| Local migrations | PARTIAL | Full Supabase Auth/Storage service test awaits Docker/local stack availability; staging catalog and bucket metadata remain unreadable. |
| Data engine | PARTIAL | External object-store asset adapter and verified 17-account/Auth mapping remain; use only approved sanitized fixtures until Render export is separately authorized. |
| Remote schema apply and data import | BLOCKED | Fresh protected-credential preview, read-only schema/bucket inventory, data snapshot approval, and separate exact staging-write approval are still required. |

Readiness remains **0/10 fully complete (0%)**, with 5 PARTIAL and 5 BLOCKED criteria. No migration/data import, Auth account creation, Render export, or cutover was performed.
