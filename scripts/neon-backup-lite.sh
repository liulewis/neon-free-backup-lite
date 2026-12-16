#!/usr/bin/env bash
# Neon Backup — Free Lite Version
# Weekly pg_dump of a Neon database to Cloudflare R2. No encryption, no drill.
# Live-tested 2026-11-14 on a free Neon project (backup + branch restore).
set -euo pipefail

: "${NEON_DB_URL:?NEON_DB_URL secret is not set}"
: "${R2_ACCOUNT_ID:?R2_ACCOUNT_ID secret is not set}"
: "${R2_ACCESS_KEY_ID:?R2_ACCESS_KEY_ID secret is not set}"
: "${R2_SECRET_ACCESS_KEY:?R2_SECRET_ACCESS_KEY secret is not set}"
: "${R2_BUCKET:?R2_BUCKET secret is not set}"

RETENTION_DAYS="${RETENTION_DAYS:-28}"
PREFIX="neon-backup-lite"

# 1. Guard: pg_dump cannot run against Neon's pooler host (PgBouncer
# transaction mode). The failure message never says "pooler", so check first.
if printf '%s' "$NEON_DB_URL" | grep -qi '\-pooler'; then
  echo "ERROR: NEON_DB_URL points at the pooler host (-pooler). pg_dump must use the DIRECT host (no -pooler suffix). Copy the direct connection string from the Neon dashboard." >&2
  exit 1
fi

# 2. Dump. --no-owner --no-acl: Neon roles are not full superusers, and a
# restore into a different role/project fails on ALTER OWNER otherwise.
# --exclude-schema=neon_auth: managed auth schema; restoring it breaks.
TS="$(date -u +%Y%m%dT%H%M%SZ)"
FILE="neon-${TS}.dump"
pg_dump --format=custom --no-owner --no-acl --exclude-schema=neon_auth "$NEON_DB_URL" -f "$FILE"
ls -lh "$FILE"

# 3. Upload to R2 (S3-compatible).
export AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
export AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
ENDPOINT="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"
aws s3 cp "$FILE" "s3://${R2_BUCKET}/${PREFIX}/${FILE}" --endpoint-url "$ENDPOINT"

# 4. Retention: delete our own files older than RETENTION_DAYS. Only ever
# touches objects under our prefix — never anything else in the bucket.
CUTOFF="$(date -u -d "-${RETENTION_DAYS} days" +%s)"
aws s3 ls "s3://${R2_BUCKET}/${PREFIX}/" --endpoint-url "$ENDPOINT" | while read -r fdate ftime fsize fname; do
  [ -z "$fname" ] && continue
  fepoch="$(date -u -d "$fdate $ftime" +%s)"
  if [ "$fepoch" -lt "$CUTOFF" ]; then
    echo "Deleting expired backup: $fname"
    aws s3 rm "s3://${R2_BUCKET}/${PREFIX}/${fname}" --endpoint-url "$ENDPOINT"
  fi
done

echo "Backup complete: ${PREFIX}/${FILE}"
