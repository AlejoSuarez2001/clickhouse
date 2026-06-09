# ClickHouse — Instalación y configuración

ClickHouse corre en Docker Compose en un servidor de DB dedicado (`db-m...`).
El repo con la configuración es `clickhouse-infra`.

---

## Paso 1 — Configurar el usuario

El usuario `airbyte` está definido en `config/users.xml`. El nombre del usuario es el tag XML (`<airbyte>`).

Antes de levantar, generar el hash SHA256 de la password y pegarlo en el campo `<password_sha256_hex>`:

```bash
echo -n "tu_password" | sha256sum | cut -d' ' -f1
```

La password en texto plano va también en el `.env` (la usa Airbyte para conectarse).

---

## Paso 2 — Crear el .env

```bash
cp .env.example .env
# editar .env con CLICKHOUSE_DB
```

El `.env` solo define la base de datos a crear. El usuario se define únicamente en `users.xml`.

---

## Paso 3 — Levantar ClickHouse

```bash
docker compose up -d
```

Verificar que levantó:

```bash
curl http://localhost:8123/ping
# debe responder: Ok.
```

---

## Paso 4 — Verificar conexión

```bash
docker exec -it clickhouse-infra-clickhouse-1 \
  clickhouse-client --user airbyte --password tu_password \
  --query "SHOW DATABASES"
```

Debe aparecer `datawarehouse`.

---

## Puertos

| Puerto | Protocolo | Usado por |
|---|---|---|
| `8123` | HTTP | Airbyte, dbt, UI web |
| `9000` | TCP nativo | cliente `clickhouse-client` |

---

## Restricción de IP (producción)

Por defecto `users.xml` permite conexiones desde cualquier IP (`::/0`).
En producción restringir a la IP del servidor de Airbyte:

```xml
<networks>
    <ip>192.168.X.X</ip>  <!-- IP del servidor de Airbyte -->
</networks>
```

Después de editar el XML, reiniciar el contenedor:

```bash
docker compose restart clickhouse
```

---

## Notas

- A futuro, dbt se conecta también por el puerto `8123` con el mismo usuario o uno dedicado.
- No definir `CLICKHOUSE_USER` ni `CLICKHOUSE_PASSWORD` en el `.env` — el usuario se gestiona exclusivamente desde `users.xml` para evitar conflictos.
