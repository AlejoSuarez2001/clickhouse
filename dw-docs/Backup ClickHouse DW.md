
Repo: `clickhouse/`

---

## Configuración (ya aplicada en el repo)

`config/backup_disk.xml` define el disco de backups. `docker-compose.yml` lo monta junto con el volumen `/backups`.

Para aplicar en un servidor nuevo:

```bash
docker compose down && docker compose up -d
```

---

## Backup manual

```sql
BACKUP DATABASE datawarehouse TO Disk('backups', 'datawarehouse_2024_01_15');
```

Verificar:

```sql
SELECT name, start_time, status, total_size FROM system.backups ORDER BY start_time DESC LIMIT 5;
```

---

## Restaurar

```sql
RESTORE DATABASE datawarehouse FROM Disk('backups', 'datawarehouse_2024_01_15');
```

---

## Backup automático (cron)

El script `scripts/backup.sh` hace el backup diario y elimina los que tienen más de 7 días. Necesita la variable `CLICKHOUSE_PASSWORD`.

Programar (diario a las 2am):

```bash
crontab -e
```

```
0 2 * * * CLICKHOUSE_PASSWORD=tu_password /home/usuario/repos/clickhouse/scripts/backup.sh >> /var/log/clickhouse_backup.log 2>&1
```

---

## Copiar backups fuera del servidor

El volumen queda en el mismo disco — no protege contra fallo de hardware. Copiar a destino externo después de cada backup:

```bash
# rsync a otro servidor
rsync -av /var/lib/docker/volumes/clickhouse_clickhouse-backups/_data/ \
  usuario@servidor-backup:/backups/clickhouse/

# S3
aws s3 sync /var/lib/docker/volumes/clickhouse_clickhouse-backups/_data/ \
  s3://mi-bucket/clickhouse-backups/
```

---

## Notas

- Si se pierde ClickHouse pero Airbyte y el source Postgres están intactos, se puede re-sincronizar todo sin el backup (full re-sync desde Airbyte)
- El backup es crítico si hay transformaciones dbt que no están en el source original
