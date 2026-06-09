#!/bin/bash
set -euo pipefail

DATE=$(date +%Y_%m_%d)
BACKUP_NAME="datawarehouse_${DATE}"
CONTAINER="clickhouse-clickhouse-1"

echo "[$(date)] Iniciando backup: ${BACKUP_NAME}"

docker exec "$CONTAINER" \
  clickhouse-client --user airbyte --password "${CLICKHOUSE_PASSWORD}" \
  --query "BACKUP DATABASE datawarehouse TO Disk('backups', '${BACKUP_NAME}') SETTINGS allow_s3_native_copy=0;"

echo "[$(date)] Backup completado: ${BACKUP_NAME}"

# Eliminar backups con más de 7 días
docker exec "$CONTAINER" \
  clickhouse-client --user airbyte --password "${CLICKHOUSE_PASSWORD}" \
  --query "
    SELECT name FROM system.backups
    WHERE start_time < now() - INTERVAL 7 DAY
      AND status = 'BACKUP_CREATED'
  " | while read -r old_backup; do
    echo "[$(date)] Eliminando backup viejo: ${old_backup}"
    docker exec "$CONTAINER" \
      clickhouse-client --user airbyte --password "${CLICKHOUSE_PASSWORD}" \
      --query "DROP BACKUP Disk('backups', '${old_backup}');"
  done
