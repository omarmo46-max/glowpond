#!/bin/sh
# Daily database and uploads backup. Keeps the newest KEEP copies of each.
set -u
KEEP=${KEEP:-7}
while true; do
  day=$(date +%Y%m%d-%H%M)
  # Write to .part first, so a failed run never looks like a good backup.
  if pg_dump -h db -U postgres -Fc glowpond > "/backups/db-$day.part"; then
    mv "/backups/db-$day.part" "/backups/db-$day.dump"
  else
    echo "database backup failed" >&2; rm -f "/backups/db-$day.part"
  fi
  if tar -czf "/backups/files-$day.part" -C /uploads .; then
    mv "/backups/files-$day.part" "/backups/files-$day.tar.gz"
  else
    echo "uploads backup failed" >&2; rm -f "/backups/files-$day.part"
  fi
  for kind in db files; do
    ls -1t /backups/$kind-* 2>/dev/null | tail -n +$((KEEP + 1)) | xargs -r rm -f
  done
  sleep 86400
done
