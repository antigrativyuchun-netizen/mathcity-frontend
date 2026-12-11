#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ $# != 3 ]]; then
  echo 'Usage: backup-db.sh pg-service age-public-recipient /absolute/path/to/backup.dump.age' >&2
  exit 2
fi
service=$1
recipient=$2
output=$3
[[ $service =~ ^[a-zA-Z0-9_-]+$ && $recipient == age1* && $output == /*.dump.age ]]
root=$(cd "$(dirname "$0")/.." && pwd -P)
directory=$(cd "$(dirname "$output")" && pwd -P)
case "$directory/" in "$root/"*) echo 'Choose a backup directory outside the repository.' >&2; exit 2;; esac
[[ ! -e $output && ! -L $output ]]
temporary=$(mktemp "$directory/.mathcity-backup.XXXXXXXX")
trap 'unlink "$temporary"' EXIT
snapshot_args=()
if [[ -n ${MATHCITY_BACKUP_SNAPSHOT:-} ]]; then
  [[ $MATHCITY_BACKUP_SNAPSHOT =~ ^[0-9A-Fa-f-]+$ ]]
  snapshot_args=(--snapshot="$MATHCITY_BACKUP_SNAPSHOT")
fi
if ! pg_dump --no-password --format=custom --no-owner --no-privileges \
    --schema=public ${snapshot_args[@]+"${snapshot_args[@]}"} --dbname="service=$service" 2>/dev/null |
    age --encrypt --recipient "$recipient" --output "$temporary"; then
  echo 'Backup failed. Check the PostgreSQL service, permissions and client version.' >&2
  exit 1
fi
# Hard link publishes the completed file atomically and refuses overwrite.
ln "$temporary" "$output"
