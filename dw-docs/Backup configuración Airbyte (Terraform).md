# Backup configuración Airbyte — Terraform

En lugar de backupear la DB interna de Airbyte, se versiona la configuración como código usando el provider oficial de Terraform. Si la instancia se pierde, se reconstruye aplicando el config.

---

## Concepto

Airbyte expone una API REST. El provider de Terraform la consume para gestionar sources, destinations y conexiones como recursos declarativos en `.tf`.

Si se pierde la instancia → `terraform apply` recrea todo en minutos.

---

## Setup básico

```hcl
# main.tf

terraform {
  required_providers {
    airbyte = {
      source  = "airbytehq/airbyte"
      version = "~> 0.6"
    }
  }
}

provider "airbyte" {
  username   = "airbyte"
  password   = var.airbyte_password
  server_url = "http://localhost:8000"
}
```

---

## Ejemplo: source Postgres

```hcl
resource "airbyte_source_postgres" "universidad" {
  name         = "Universidad DB"
  workspace_id = var.workspace_id

  configuration = {
    host     = "192.168.X.X"
    port     = 5433
    database = "universidad"
    username = "airbyte"
    password = var.pg_password
    schemas  = ["public"]

    replication_method = {
      read_changes_using_change_data_capture_cdc = {
        replication_slot = "airbyte_slot"
        publication      = "airbyte_publication"
      }
    }
  }
}
```

---

## Ejemplo: destination ClickHouse

```hcl
resource "airbyte_destination_clickhouse" "dw" {
  name         = "ClickHouse DW"
  workspace_id = var.workspace_id

  configuration = {
    host     = "192.168.X.X"
    port     = 8123
    database = "datawarehouse"
    username = "airbyte"
    password = var.ch_password
    ssl      = false
  }
}
```

---

## Ejemplo: conexión

```hcl
resource "airbyte_connection" "universidad_to_dw" {
  name             = "Universidad → ClickHouse"
  source_id        = airbyte_source_postgres.universidad.source_id
  destination_id   = airbyte_destination_clickhouse.dw.destination_id

  namespace_definition = "custom_format"
  namespace_format     = "universidad"

  schedule = {
    schedule_type = "cron"
    cron_expression = "0 0 * * * ?"  # diario a medianoche
  }
}
```

---

## Flujo de recuperación

```bash
# 1. Levantar Airbyte de nuevo
abctl local install

# 2. Aplicar la config
terraform init
terraform apply
```

---

## Variables sensibles

Las passwords nunca van en el `.tf`. Usar `variables.tf` con `sensitive = true` y pasarlas por un `.tfvars` ignorado en git o por variables de entorno:

```hcl
variable "pg_password"      { sensitive = true }
variable "ch_password"      { sensitive = true }
variable "airbyte_password" { sensitive = true }
```

```bash
# .tfvars (en .gitignore)
pg_password      = "airbyte123"
ch_password      = "tu_password"
airbyte_password = "password_airbyte_ui"
```

---

## Notas

- El `workspace_id` se obtiene desde la UI de Airbyte: **Settings → Workspace → Workspace ID**
- El estado de sync (posición CDC) no se respalda con Terraform — si se pierde, Airbyte hace full re-sync desde el source
- Guardar el repo Terraform en git es el backup real
