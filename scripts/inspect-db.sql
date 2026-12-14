\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '5min';
SET LOCAL row_security = off;
SET LOCAL search_path = pg_catalog;
SET LOCAL timezone = 'UTC';

SELECT current_setting('server_version') AS postgres_version,
       pg_database_size(current_database()) AS database_bytes,
       current_setting('server_encoding') AS encoding;

SELECT nspname AS application_schema
FROM pg_namespace
WHERE nspname NOT LIKE 'pg_%' AND nspname <> 'information_schema'
ORDER BY nspname;

SELECT extname, extversion FROM pg_extension ORDER BY extname;

SELECT c.relname AS table_name, pg_total_relation_size(c.oid) AS bytes, c.relrowsecurity AS rls
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p', 'm')
ORDER BY bytes DESC, table_name;

SELECT format('SELECT %L AS table_name, count(*) AS exact_rows FROM ONLY %I.%I',
              c.relname, n.nspname, c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'm')
ORDER BY c.relname
\gexec

SELECT c.relname AS relation, x.contype AS kind, x.conname, x.convalidated
FROM pg_constraint x JOIN pg_class c ON c.oid = x.conrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
ORDER BY relation, conname;

SELECT c.relname AS relation, a.attname AS column_name, format_type(a.atttypid, a.atttypmod) AS data_type,
       a.attnotnull, a.attidentity, a.attgenerated
FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p', 'm', 'v') AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY relation, a.attnum;

SELECT c.relname AS relation, t.tgname AS trigger, t.tgenabled AS enabled
FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND NOT t.tgisinternal
ORDER BY relation, trigger;

SELECT proname AS routine, pg_get_function_identity_arguments(p.oid) AS arguments, prosecdef AS security_definer
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY routine, arguments;

SELECT relname, relkind AS object_kind
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('i', 'I', 'v', 'm', 'S')
ORDER BY object_kind, relname;

SELECT query
FROM (VALUES
  ('public.users', $query$
    SELECT count(*) AS users,
      count(*) FILTER (WHERE "passwordHash" ~ '^\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$') AS bcrypt_hashes,
      count(*) FILTER (WHERE "passwordHash" IS NULL) AS no_password,
      count(*) FILTER (WHERE "passwordHash" !~ '^\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$') AS other_password_formats
    FROM public.users$query$),
  ('public.coin_wallets', 'SELECT count(*) AS wallets, coalesce(sum(balance), 0) AS coin_total FROM public.coin_wallets'),
  ('public.payment_transactions', 'SELECT provider, status, currency, count(*) AS transactions, sum("amountUzs") AS total FROM public.payment_transactions GROUP BY provider, status, currency ORDER BY provider, status, currency'),
  ('public.payments', 'SELECT provider, status, currency, count(*) AS legacy_payments, sum(amount_uzs) AS total FROM public.payments GROUP BY provider, status, currency ORDER BY provider, status, currency'),
  ('public._prisma_migrations', 'SELECT migration_name, started_at, finished_at, rolled_back_at, applied_steps_count FROM public._prisma_migrations ORDER BY started_at')
) AS optional (required_table, query)
WHERE to_regclass(required_table) IS NOT NULL
\gexec

COMMIT;
