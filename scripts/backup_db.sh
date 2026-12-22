#!/usr/bin/env bash
set -euo pipefail

# MathCity AI — Safe PostgreSQL Backup Script
# Usage:
#   export BACKUP_DATABASE_URL="postgresql://..."
#   ./scripts/backup_db.sh
# Optional: BACKUP_DIR=/custom/secure/path ./scripts/backup_db.sh

if [[ -z "${BACKUP_DATABASE_URL:-}" ]]; then
  echo "ERROR: BACKUP_DATABASE_URL environment variable is not set." >&2
  echo "Pass the database URL via BACKUP_DATABASE_URL; never commit connection strings or backups." >&2
  exit 1
fi

if ! command -v pg_dump >/dev/null 2>&1; then
  echo "ERROR: pg_dump is not installed or not in PATH." >&2
  exit 1
fi

BACKUP_DIR="${BACKUP_DIR:-$HOME/.mathcity-backups/production}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"



case "$BACKUP_DIR" in
  "$REPO_ROOT"|"$REPO_ROOT"/*)
    echo "ERROR: BACKUP_DIR ($BACKUP_DIR) must be outside the git repository ($REPO_ROOT)." >&2
    exit 1
    ;;
esac

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

TIMESTAMP="$(date -u +%Y%m%d_%H%M%S)"
OUT_FILE="${BACKUP_DIR}/mathcity_ai_${TIMESTAMP}.dump"

echo "Creating PostgreSQL custom-format backup..."
pg_dump \
  --format=custom \
  --no-owner \
  --no-privileges \
  --dbname="$BACKUP_DATABASE_URL" \
  --file="$OUT_FILE"

chmod 600 "$OUT_FILE"

if command -v pg_restore >/dev/null 2>&1; then
  TABLE_COUNT="$(pg_restore --list "$OUT_FILE" | grep -c " TABLE DATA " || true)"
  echo "Backup verified (pg_restore TOC table count: ${TABLE_COUNT})."
fi

SIZE_BYTES="$(wc -c < "$OUT_FILE" | tr -d ' ')"
echo "Saved: $OUT_FILE (${SIZE_BYTES} bytes, mode 600)."
