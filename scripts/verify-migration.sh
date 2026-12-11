#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ $# != 2 ]]; then
  echo 'Usage: verify-migration.sh source-pg-service target-pg-service' >&2
  exit 2
fi
[[ $1 =~ ^[a-zA-Z0-9_-]+$ && $2 =~ ^[a-zA-Z0-9_-]+$ && $1 != "$2" ]]
scratch=$(mktemp -d)
trap 'for report in "$scratch/source" "$scratch/target"; do if [[ -f $report ]]; then unlink "$report"; fi; done; rmdir "$scratch"' EXIT
manifest() {
  local args=()
  if [[ -n ${2:-} ]]; then
    [[ $2 =~ ^[0-9A-Fa-f-]+$ ]] || return 1
    args+=(--set=migration_snapshot="$2")
  fi
  if ! psql -XqAtw --set=ON_ERROR_STOP=1 ${args[@]+"${args[@]}"} --dbname="service=$1" 2>/dev/null <<'SQL'
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
\if :{?migration_snapshot}
SET TRANSACTION SNAPSHOT :'migration_snapshot';
\endif
SET LOCAL search_path = pg_catalog;
SET LOCAL timezone = 'UTC';
SET LOCAL datestyle = 'ISO, YMD';
SET LOCAL intervalstyle = 'iso_8601';
SET LOCAL extra_float_digits = 3;
SET LOCAL bytea_output = 'hex';
SET LOCAL row_security = off;
SELECT format($query$
  WITH row_digests AS (
    SELECT encode(sha256(convert_to(to_jsonb(t)::text, 'UTF8')), 'hex') AS digest
    FROM ONLY %I.%I t
  ), buckets AS (
    SELECT left(digest, 3) AS prefix, count(*) AS row_count,
           encode(sha256(convert_to(string_agg(digest, '' ORDER BY digest COLLATE "C"), 'UTF8')), 'hex') AS digest
    FROM row_digests
    GROUP BY 1
  )
  SELECT jsonb_build_array('table', %L, coalesce(sum(row_count), 0),
    encode(sha256(convert_to(coalesce(string_agg(prefix || digest, '' ORDER BY prefix COLLATE "C"), ''), 'UTF8')), 'hex'))
  FROM buckets
$query$, n.nspname, c.relname, c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r','m')
ORDER BY c.relname COLLATE "C"
\gexec
SELECT jsonb_build_array('column', c.relname, a.attname, format_type(a.atttypid, a.atttypmod), a.attnotnull, a.attidentity, a.attgenerated, pg_get_expr(d.adbin, d.adrelid))
FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
WHERE n.nspname = 'public' AND c.relkind IN ('r','p','m','v') AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY c.relname COLLATE "C", a.attnum;
SELECT jsonb_build_array('constraint', c.relname, x.conname, x.convalidated, pg_get_constraintdef(x.oid))
FROM pg_constraint x JOIN pg_class c ON c.oid = x.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
ORDER BY c.relname COLLATE "C", x.conname COLLATE "C";
SELECT jsonb_build_array('index', t.relname, c.relname, i.indisvalid, pg_get_indexdef(i.indexrelid))
FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
JOIN pg_class t ON t.oid = i.indrelid JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = 'public'
ORDER BY t.relname COLLATE "C", c.relname COLLATE "C";
SELECT format('SELECT jsonb_build_array(%L, %L, last_value, is_called, %L::jsonb) FROM %I.%I',
  'sequence', c.relname, jsonb_build_array(s.seqstart, s.seqincrement, s.seqmin, s.seqmax, s.seqcache, s.seqcycle),
  n.nspname, c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_sequence s ON s.seqrelid = c.oid
WHERE n.nspname = 'public' AND c.relkind = 'S'
ORDER BY c.relname COLLATE "C"
\gexec
COMMIT;
SQL
  then
    echo 'Verification query failed. Check connectivity, grants, PostgreSQL version and table size.' >&2
    return 1
  fi
}
manifest "$1" "${MATHCITY_BACKUP_SNAPSHOT:-}" > "$scratch/source"
manifest "$2" > "$scratch/target"
if [[ ! -s $scratch/source ]]; then
  echo 'No application objects were found in the source public schema.' >&2
  exit 1
fi
# Compare without printing digests or schema defaults to the terminal.
if ! cmp -s "$scratch/source" "$scratch/target"; then
  echo 'Source and destination manifests differ.' >&2
  exit 1
fi
echo 'Public-schema row counts, row digests, columns, constraints, indexes and sequence states match.'
