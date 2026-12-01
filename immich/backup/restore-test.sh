#!/usr/bin/env bash
# Restore drill: restores a snapshot to a temp folder, diffs it against the live library,
# and loads its database dump into a throwaway Postgres.
#
# Usage: ./restore-test.sh [snapshot-id]   (default: latest)
# Needs free disk about the size of the library; downloads the whole backup from S3.

set -euo pipefail

BACKUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_DIR="$(dirname "$BACKUP_DIR")"
SNAPSHOT="${1:-latest}"
DB_CONTAINER="immich_restore_test_db"

set -a
# shellcheck disable=SC1091
source "$STACK_DIR/.env"
# shellcheck disable=SC1091
source "$BACKUP_DIR/backup.env"
set +a
cd "$BACKUP_DIR"
if [[ "$UPLOAD_LOCATION" != /* ]]; then
  UPLOAD_LOCATION="$(cd "$STACK_DIR" && cd "$UPLOAD_LOCATION" && pwd)"
fi

TARGET="$(mktemp -d "${TMPDIR:-/tmp}/immich-restore-test.XXXXXX")"
cleanup() {
  docker rm -f "$DB_CONTAINER" >/dev/null 2>&1 || true
  rm -rf "$TARGET"
}
trap cleanup EXIT

step() { printf '\n== %s\n' "$*"; }

step "Restoring snapshot '$SNAPSHOT' into $TARGET"
restic restore "$SNAPSHOT" --target "$TARGET" --verify
RESTORED="$TARGET$UPLOAD_LOCATION"
[[ -d "$RESTORED" ]] || { echo "FAIL: restored tree not found at $RESTORED"; exit 1; }

step "Comparing restored files with the live library"
# "Only in <live>" = added after the snapshot (expected); anything else is a mismatch.
diff_out="$(diff -rq "$RESTORED" "$UPLOAD_LOCATION" \
  -x thumbs -x encoded-video -x backups -x database-backup || true)"
unexpected="$(printf '%s\n' "$diff_out" | grep -v "^Only in $UPLOAD_LOCATION" | grep -v '^$' || true)"
restored_files="$(find "$RESTORED" -type f | wc -l | tr -d ' ')"
echo "restored files: $restored_files ($(du -sh "$RESTORED" | cut -f1))"
if [[ -n "$unexpected" ]]; then
  echo "FAIL: restored files differ from the live library:"
  printf '%s\n' "$unexpected" | head -20
  exit 1
fi
echo "OK: every restored photo and video matches the live library"
newer="$(printf '%s\n' "$diff_out" | grep -c "^Only in $UPLOAD_LOCATION" || true)"
[[ "$newer" == 0 ]] || echo "($newer files or folders were added to the live library after this snapshot)"

step "Loading the restored database dump into a throwaway Postgres"
DUMP="$RESTORED/database-backup/immich-database.sql"
[[ -s "$DUMP" ]] || { echo "FAIL: no database dump in the snapshot"; exit 1; }
DB_IMAGE="$(docker inspect immich_postgres --format '{{.Config.Image}}')"
docker run -d --name "$DB_CONTAINER" \
  -e POSTGRES_PASSWORD=restoretest -e POSTGRES_USER="$DB_USERNAME" -e POSTGRES_DB="$DB_DATABASE_NAME" \
  "$DB_IMAGE" >/dev/null
for _ in $(seq 1 60); do
  docker exec "$DB_CONTAINER" pg_isready -U "$DB_USERNAME" -d "$DB_DATABASE_NAME" >/dev/null 2>&1 && break
  sleep 2
done
sleep 5 # let the image's init scripts finish
docker exec -i "$DB_CONTAINER" psql -q -v ON_ERROR_STOP=1 -U "$DB_USERNAME" -d "$DB_DATABASE_NAME" < "$DUMP" >/dev/null
counts_sql="select (select count(*) from asset where type = 'IMAGE' and \"deletedAt\" is null) || ' photos, ' || (select count(*) from asset where type = 'VIDEO' and \"deletedAt\" is null) || ' videos, ' || (select count(*) from album) || ' albums'"
restored_counts="$(docker exec "$DB_CONTAINER" psql -tA -U "$DB_USERNAME" -d "$DB_DATABASE_NAME" -c "$counts_sql")"
live_counts="$(docker exec immich_postgres psql -tA -U "$DB_USERNAME" -d "$DB_DATABASE_NAME" -c "$counts_sql")"
echo "restored database: $restored_counts"
echo "live database:     $live_counts"
echo "OK: the database dump restores cleanly"

step "Restore test passed"
