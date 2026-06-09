# Airbyte — Conexión ClickHouse como destino

Guía para configurar ClickHouse como destino en Airbyte.

Ver [[Instalación ClickHouse]] para tener el servidor corriendo antes de este paso.

---

## Permisos requeridos

El usuario `airbyte` necesita los siguientes permisos en ClickHouse:

| Permiso | Para qué |
|---|---|
| `SELECT` | Verificar datos existentes |
| `INSERT` | Escribir los datos sincronizados |
| `CREATE TABLE` | Crear las tablas de destino |
| `DROP TABLE` | Borrar tablas en sync mode Full Refresh |
| `ALTER TABLE` | Adaptar el schema cuando cambia la fuente |

Estos grants están definidos en `config/users.xml` del repo `clickhouse-infra` y ClickHouse los aplica al iniciar.

---

## Configurar el destino en Airbyte

Ir a **Destinations → New destination → ClickHouse** y completar:

| Campo            | Valor                               |
| ---------------- | ----------------------------------- |
| Destination name | `ClickHouse DW`                     |
| Hostname         | IP del servidor (ej: `192.168.X.X`) |
| Port             | `8123`                              |
| Protocol         | `http`                              |
| Database         | `datawarehouse`                     |
| Username         | `airbyte`                           |
| Password         | password del `.env`                 |
| SSH Tunnel       | No Tunnel                           |

> El default de Airbyte es puerto `8443` con `https` (para ClickHouse Cloud). Para instancia local sin TLS usar siempre `8123` + `http`.

---

## Namespace al crear una conexión

Al configurar una conexión en Airbyte (source → destination), se pide el **Namespace**. Elegir **Custom format** y poner el nombre de la fuente (ej: `universidad`).

| Opción | Cuándo usarla |
|---|---|
| Custom format | Cuando hay múltiples sources — cada uno en su propio namespace |
| Destination-defined | Una sola fuente, usar la DB del destino directamente |
| Source-defined | Hereda el schema de origen (ej: `public`) — no recomendado para DW |

Con **Custom format** las tablas quedan organizadas así en ClickHouse:

```
datawarehouse.universidad.alumnos
datawarehouse.universidad.facultades
datawarehouse.otra_fuente.tabla_x
```

Esto facilita agregar nuevas fuentes sin mezclar tablas.
