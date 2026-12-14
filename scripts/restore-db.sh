#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ $# != 4 ]]; then
  echo 'Usage: restore-db.sh backup.dump.age age-identity /absolute/local/socket-dir port' >&2
  exit 2
fi
archive=$1
identity=$2
socket=$3
port=$4
[[ $socket == /* && $port =~ ^[0-9]+$ && -S "$socket/.s.PGSQL.$port" ]]
export PGHOST="$socket" PGPORT="$port" PGSERVICEFILE=/dev/null
unset PGHOSTADDR PGSERVICE PGDATABASE PGOPTIONS
scratch=$(mktemp -d)
trap 'unlink "$scratch/archive" 2>/dev/null || true; rmdir "$scratch"' EXIT
# Authenticate the complete encrypted archive before opening a database connection.
age --decrypt --identity "$identity" --output "$scratch/archive" "$archive"
database="mathcity_restore_$(uuidgen | tr -d '-' | tr '[:upper:]' '[:lower:]')"
createdb --no-password --maintenance-db=postgres --template=template0 "$database"
if ! pg_restore --no-password --single-transaction --no-owner --no-privileges \
    --schema=public --dbname="$database" "$scratch/archive" 2>/dev/null; then
  echo "Restore transaction failed in isolated database $database." >&2
  exit 1
fi
printf '%s\n' "$database"
