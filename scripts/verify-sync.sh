#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ $# != 2 || ! $1 =~ ^[a-zA-Z0-9_-]+$ || ! $2 =~ ^[a-zA-Z0-9_-]+$ || $1 == "$2" ]]; then
  echo 'Usage: verify-sync.sh source-pg-service target-pg-service' >&2
  exit 2
fi

scratch=$(mktemp -d)
trap 'for file in projection source target; do if [[ -f "$scratch/$file" ]]; then unlink "$scratch/$file"; fi; done; rmdir "$scratch"' EXIT
psql_read() {
  local service=$1
  shift
  psql -XqAtw --set=ON_ERROR_STOP=1 --dbname="service=$service" "$@" 2>/dev/null
}

# Generate identical SELECTs for both databases using only legacy columns.
if ! psql_read "$1" > "$scratch/projection" <<'SQL'
SET search_path = pg_catalog;
SELECT format($query$
  WITH rows AS (
    SELECT encode(sha256(convert_to(to_jsonb(projected)::text, 'UTF8')), 'hex') AS digest
    FROM (SELECT %s FROM ONLY %I.%I) AS projected
  ), buckets AS (
    SELECT left(digest, 3) AS prefix, count(*) AS row_count,
           encode(sha256(convert_to(string_agg(digest, '' ORDER BY digest COLLATE "C"), 'UTF8')), 'hex') AS digest
    FROM rows
    GROUP BY 1
  )
  SELECT jsonb_build_array(%L, coalesce(sum(row_count), 0),
    encode(sha256(convert_to(coalesce(string_agg(prefix || digest, '' ORDER BY prefix COLLATE "C"), ''), 'UTF8')), 'hex'))
  FROM buckets;
$query$, string_agg(format('%I', a.attname), ', ' ORDER BY a.attnum), n.nspname, c.relname, c.relname)
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'public' AND c.relkind = 'r'
GROUP BY n.nspname, c.relname
ORDER BY c.relname COLLATE "C";
SELECT format('SELECT jsonb_build_array(%L, %L, last_value, is_called) FROM %I.%I;',
  'sequence', c.relname, n.nspname, c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'S'
ORDER BY c.relname COLLATE "C";
SQL
then
  echo 'Could not read the legacy schema.' >&2
  exit 1
fi
if [[ ! -s "$scratch/projection" ]]; then
  echo 'No legacy public tables or sequences were found.' >&2
  exit 1
fi

manifest() {
  {
    cat <<'SQL'
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL search_path = pg_catalog;
SET LOCAL timezone = 'UTC';
SET LOCAL datestyle = 'ISO, YMD';
SET LOCAL intervalstyle = 'iso_8601';
SET LOCAL extra_float_digits = 3;
SET LOCAL bytea_output = 'hex';
SET LOCAL row_security = off;
SQL
    cat "$scratch/projection"
    echo 'COMMIT;'
  } | psql_read "$1"
}
if ! manifest "$1" > "$scratch/source"; then
  echo 'Could not read source data with the legacy projection.' >&2
  exit 1
fi
if ! manifest "$2" > "$scratch/target"; then
  echo 'Could not read target data with the legacy projection. Check columns and grants.' >&2
  exit 1
fi
if ! cmp -s "$scratch/source" "$scratch/target"; then
  echo 'Legacy row counts, row digests or sequence states differ.' >&2
  exit 1
fi
echo 'Legacy row counts, row digests and sequence states match.'
