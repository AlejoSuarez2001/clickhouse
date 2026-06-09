## Diseño

- [[Arquitectura]] — modelo dimensional, star schema, capas RAW→Staging→Core→Marts, paso a paso de construcción

---

## Setup — orden

1. [[Instalación Airbyte]] — instalar `abctl`, levantar en `localhost:8000`
2. [[Instalación ClickHouse]] — Docker Compose, usuario via `users.xml`
3. [[Conexión PostgreSQL como fuente]] — CDC, replication slot, publication
4. [[Conexión ClickHouse como destino]] — HTTP port 8123, namespace por fuente

---

## Producción

- Acceso web: [[Autenticacion de Airbyte con VPN]] — Traefik + login nativo
- Acceso web con SSO: [[Autenticación con Keycloak]] — si se necesita login con cuenta UTN

---

## Backup

- [[Backup ClickHouse DW]] — backup nativo + cron + copiar a storage externo
- [[Backup configuración Airbyte (Terraform)]] — versionar conexiones como código
