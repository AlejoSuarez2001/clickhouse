# Airbyte — Conexión PostgreSQL como fuente (CDC)

Guía para conectar una base de datos PostgreSQL como fuente en Airbyte usando CDC (Change Data Capture).

CDC usa el WAL (Write-Ahead Log) de Postgres para capturar cada cambio en tiempo real, incluyendo deletes.

---

## Paso 1 — Crear usuario con permisos de replicación en la DB

```sql
CREATE USER airbyte PASSWORD 'password_segura';

GRANT USAGE ON SCHEMA public TO airbyte;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO airbyte;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO airbyte;

ALTER USER airbyte REPLICATION;
```

---

## Paso 2 — Habilitar logical replication en el servidor

En `postgresql.conf` del servidor:

```conf
wal_level = logical
max_wal_senders = 1
max_replication_slots = 1
```

Reiniciar PostgreSQL para que tome efecto y verificar:

```sql
SHOW wal_level;  -- debe devolver "logical"
```

---

## Paso 3 — Crear el replication slot

```sql
SELECT pg_create_logical_replication_slot('airbyte_slot', 'pgoutput');
```

---

## Paso 4 — Configurar replica identity y publication

Para cada tabla que querés replicar:

```sql
ALTER TABLE tabla1 REPLICA IDENTITY DEFAULT;
ALTER TABLE tabla2 REPLICA IDENTITY DEFAULT;
-- repetir para cada tabla
```

Crear la publication:

```sql
CREATE PUBLICATION airbyte_publication FOR TABLE tabla1, tabla2, tabla3;
```

Para incluir todas las tablas del schema:

```sql
CREATE PUBLICATION airbyte_publication FOR ALL TABLES;
```

---

## Paso 5 — Configurar la fuente en Airbyte

Ir a **Sources → New source → Postgres** y completar:

| Campo | Valor |
|---|---|
| Source name | Nombre descriptivo (ej: `DB Universidad PRD`) |
| Host | IP o hostname del servidor (ej: `db-m21.tic`) |
| Port | `5432` |
| Database Name | nombre de la DB |
| Username | `airbyte` |
| Password | password del paso 1 |
| **SSL Mode** | `prefer` |
| **SSH Tunnel Method** | `No Tunnel` |
| Check Table and Column Access | activado |
| Checkpoint Target Time Interval | `300` |
| Max Concurrent Queries | vacío |
| **Update Method** | `Read Changes using Change Data Capture (CDC)` |
| **Replication Slot** | `airbyte_slot` |
| **Publication** | `airbyte_publication` |

---

## Monitoreo del replication slot

El replication slot retiene el WAL hasta que Airbyte lo lea. Si Airbyte se detiene por mucho tiempo el WAL puede crecer y consumir disco del servidor. Monitorear con:

```sql
SELECT slot_name,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS lag
FROM pg_replication_slots;
```

---

## Agregar tablas nuevas en el futuro

Si se agregan tablas a la DB y se quieren replicar, agregarlas a la publication:

```sql
ALTER PUBLICATION airbyte_publication ADD TABLE nueva_tabla;
```
