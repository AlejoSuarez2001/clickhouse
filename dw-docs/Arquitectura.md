### Diagrama de Arquitectura

![[Data Architecture.png]]

### Modelo Dimensional

La forma estándar de diseñar un DW para analytics/BI. Separa los datos en dos tipos de tablas:

**FACT** → "Qué pasó" — eventos medibles  
**DIMENSION** → "Quién / cuándo / dónde / cómo" — contexto descriptivo

#### Ejemplo universitario

> "Juan aprobó Matemática el 12/03/2026 con nota 8"

```
fact_notas
alumno_id | materia_id | fecha_id | nota
14        | 5          | 20260312 | 8
```

```
dim_alumno            dim_materia       dim_fecha
id | nombre | carrera  id | nombre       id       | día | mes   | año
14 | Juan   | Sistemas 5  | Matemática   20260312 | 12  | marzo | 2026
```

**La FACT guarda:** IDs + métricas (números)  
**Las DIM guardan:** contexto, atributos, categorías

#### ¿Cómo saber si algo es FACT?

Preguntate: *"¿esto ocurrió?"*

→ inscripción, pago, asistencia, examen, login → **FACT**

#### ¿Cómo saber si algo es DIMENSION?

Preguntate: *"¿esto describe algo?"*

→ alumno, carrera, sede, materia, docente → **DIM**

---

### Star Schema

La FACT en el centro, las DIM alrededor — visualmente como una estrella.

```
           dim_fecha
                |
dim_alumno -- fact_notas -- dim_materia
                |
          dim_docente
```

#### ¿Por qué no usar tablas normalizadas (OLTP)?

Los sistemas operativos como Guaraní están MUY normalizados:

```
persona → alumno → historia_academica → comision → plan → actividad → periodo_lectivo
```

Para analytics eso complica queries, genera joins enormes y empeora performance. El DW **desnormaliza** para hacer todo más entendible, rápido y analítico.

---

### Granularidad

Define **qué representa UNA fila del fact**. Definirla bien es crítico.

| Fact | Granularidad |
|------|-------------|
| `fact_inscripciones` | 1 fila = 1 inscripción de alumno a materia |
| `fact_asistencia` | 1 fila = 1 asistencia de alumno a clase |
| `fact_notas` | 1 fila = 1 examen rendido |

---

### Surrogate Keys (SK)

Los DW crean IDs internos en lugar de depender de IDs de los sistemas fuente, porque esos IDs pueden cambiar, venir de distintos sistemas o colisionar.

```
dim_alumno
sk_alumno | alumno_guarani_id | nombre
1         | 48392             | Juan
```

---

### Slowly Changing Dimensions (SCD)

Cuando un atributo de una dimensión cambia (ej: alumno cambia de carrera), el DW guarda historial en lugar de pisar el dato.

```
alumno | carrera     | fecha_desde | fecha_hasta
Juan   | Sistemas    | 2024        | 2026
Juan   | Industrial  | 2026        | null
```

Esto permite análisis históricos reales.

---

## Arquitectura por Capas

```
Fuentes (Guaraní, Biblioteca, Bolsa)
   ↓
RAW       → datos crudos, sin transformar, incluso con errores
   ↓
STAGING   → limpieza: fechas, strings, tipos
   ↓
CORE DW   → modelo dimensional (facts + dims)
   ↓
DATA MARTS → vistas por área de negocio
   ↓
Dashboards (Power BI / Metabase)
```

### RAW

Copia exacta de los datos fuente. No se transforma nada.

```
raw_guarani.alumnos
raw_biblioteca.usuarios
raw_bolsa.postulaciones
```

**¿Por qué existe?** Si mañana descubrís que una transformación estaba mal, podés reprocesar desde RAW sin volver a consultar los sistemas fuente.

### STAGING

Primera limpieza:

```
JUAN PEREZ        → Juan Perez
01/05/2026        → 2026-05-01
JUAN@MAIL.COM     → juan@mail.com
```

Tablas: `stg_guarani_alumnos`, `stg_biblioteca_usuarios`, `stg_bolsa_usuarios`

### CORE DW

El corazón del warehouse. Acá viven las dims y facts consolidadas.

### DATA MARTS

Conjunto de tablas orientado a un área de negocio específica. El usuario de Power BI no quiere hacer 5 JOINs — quiere hacer `SELECT * FROM mart_academico` y empezar a graficar.

```
mart_academico     → carrera, año, inscriptos, aprobados, promedio
mart_biblioteca    → préstamos, libros más solicitados
mart_insercion     → postulaciones, empresas, carreras
```

---

## Diseño para la Universidad

### Sistemas Fuente

```
Guaraní DB         Biblioteca DB       BolsaTrabajo DB
├── alumnos        ├── usuarios        ├── usuarios
├── materias       ├── prestamos       ├── postulaciones
├── inscripciones  └── libros          └── empresas
└── notas
```

### Clave de Integración

El campo `username` existe en los tres sistemas → permite consolidar en una sola `dim_usuario`.

En proyectos donde no existe clave común, hay que hacer matching por DNI, email, legajo, nombre/apellido → eso es **MDM (Master Data Management)**, significativamente más complejo.

### Modelo Dimensional de Ejemplo

#### Dimensions

| Tabla | Descripción |
|-------|-------------|
| `dim_usuario` | Alumno consolidado de todos los sistemas |
| `dim_carrera` | Carreras disponibles |
| `dim_materia` | Materias del plan de estudios |
| `dim_libro` | Catálogo de biblioteca |
| `dim_empresa` | Empresas de bolsa de trabajo |
| `dim_fecha` | Dimensión calendario (ver abajo) |

#### Facts

| Tabla | Granularidad |
|-------|-------------|
| `fact_inscripciones` | 1 fila = 1 inscripción a materia |
| `fact_notas` | 1 fila = 1 examen rendido |
| `fact_asistencia` | 1 fila = 1 asistencia a clase |
| `fact_prestamos` | 1 fila = 1 préstamo de biblioteca |
| `fact_postulaciones` | 1 fila = 1 postulación a empresa |

#### dim_fecha (imprescindible para BI)

| fecha_sk | fecha      | anio | mes | nombre_mes | trimestre | semana | dia_semana | es_fin_de_semana |
|----------|------------|------|-----|------------|-----------|--------|------------|------------------|
| 20260601 | 2026-06-01 | 2026 | 6   | Junio      | 2         | 23     | Lunes      | false            |

#### Diagrama Star Schema

```
                    dim_fecha
                        |
dim_usuario --- fact_inscripciones --- dim_materia --- dim_carrera

dim_usuario --- fact_prestamos --- dim_libro

dim_usuario --- fact_postulaciones --- dim_empresa
```

`dim_usuario` es una **dimensión conformada**: la comparten todos los facts, lo que permite cruzar datos entre sistemas.

### Queries habilitadas por el DW

```sql
-- ¿Los alumnos que usan más la biblioteca aprueban más materias?
SELECT ...
FROM fact_prestamos fp
JOIN fact_notas fn ON fp.usuario_sk = fn.usuario_sk

-- ¿Qué carreras consiguen trabajo más rápido?
SELECT ...
FROM fact_notas fn
JOIN fact_postulaciones fp ON fn.usuario_sk = fp.usuario_sk
JOIN dim_carrera dc ON ...

-- Promedio de aprobación por carrera y año
SELECT carrera, anio, AVG(nota)
FROM fact_notas f
JOIN dim_usuario u ON ...
JOIN dim_fecha d ON ...
GROUP BY carrera, anio
```

---

## Otras Convenciones Importantes

### Snapshot Tables

Foto del estado en un momento dado. Permite ver evolución temporal.

```
snapshot_alumnos_activos
fecha       | alumnos_activos
2026-06-01  | 15.000
2026-06-02  | 15.100
```

### Aggregate Tables

Tablas precalculadas para acelerar dashboards.

```
agg_aprobados_mes
anio | mes | aprobados
2026 | 5   | 1230
```

---

## Herramientas

### Airbyte — Extracción

Airbyte es la herramienta elegida para la extracción de datos. Se encarga de mover datos desde los sistemas fuente hacia la capa RAW del DW de forma estandarizada, con interfaz visual y sin necesidad de escribir scripts por cada fuente.

Airbyte define **conectores** (source + destination). Cada conector sabe cómo hablar con un sistema específico y carga los datos en el destino elegido (en este caso, PostgreSQL).

```
Guaraní (Postgres)  ──┐
Biblioteca (Postgres/MySQL) ──┼──→  Airbyte  ──→  raw_guarani.*
Bolsa de Trabajo (API/DB)  ──┘                     raw_biblioteca.*
                                                    raw_bolsa.*
```

**Modos de sincronización disponibles:**

| Modo | Descripción |
|------|-------------|
| Full Refresh | Borra y recarga toda la tabla en cada sync |
| Incremental | Solo trae registros nuevos o modificados (más eficiente) |
| CDC (Change Data Capture) | Captura cambios en tiempo real desde el log de la base |

---

### dbt — Transformaciones

Se enfoca en **transformar datos dentro de la base**. Escribís SQL, dbt genera las tablas y maneja dependencias automáticamente.

```
raw_alumnos → stg_alumnos → dim_usuario → fact_notas → mart_academico
```

Además:
- Documenta el DW
- Valida calidad de datos (`unique`, `not_null`, `accepted_values`, `relationships`)
- Genera linaje de datos visual

### Airflow — Orquestación

Decide **qué tarea corre, cuándo y en qué orden**. No transforma datos.

```
02:00 → Extraer Guaraní
02:05 → Extraer Biblioteca
02:10 → Extraer Bolsa
02:15 → Ejecutar dbt
02:30 → Actualizar dashboards
```

Con reintentos automáticos, alertas, logs y monitoreo.

---

## Paso a Paso

### 1. Explorar las fuentes

Antes de escribir una sola línea de pipeline, entender qué hay en cada sistema.

- Conseguir acceso de solo lectura a Guaraní, Biblioteca y Bolsa
- Explorar tablas, columnas y tipos de datos
- Identificar la clave de integración (`username`, `legajo`, DNI)
- Detectar problemas: nulos, duplicados, formatos inconsistentes

**Resultado:** mapa de tablas fuente con sus problemas conocidos.

---

### 2. Crear el DW en PostgreSQL

```sql
CREATE DATABASE universidad_dw;

CREATE SCHEMA raw_guarani;
CREATE SCHEMA raw_biblioteca;
CREATE SCHEMA raw_bolsa;
CREATE SCHEMA staging;
CREATE SCHEMA dw;
CREATE SCHEMA mart;
```

---

### 3. Extraer a RAW (Python)

Copiar los datos tal cual vienen. Sin transformar nada.

- Un script por sistema fuente
- Se copian todas las tablas relevantes a `raw_*`
- Si los datos vienen sucios, se guardan sucios igual

**Resultado:** `raw_guarani.alumnos`, `raw_biblioteca.usuarios`, etc.

---

### 4. Limpiar en Staging

Transformar los datos crudos para dejarlos consistentes.

- Normalizar strings (`JUAN PEREZ` → `Juan Perez`)
- Estandarizar fechas (`01/05/2026` → `2026-05-01`)
- Lowercase en emails y usernames
- Castear tipos correctos
- Filtrar filas inválidas

**Resultado:** `staging.stg_guarani_alumnos`, `staging.stg_biblioteca_usuarios`, etc.

---

### 5. Construir las Dimensions

Con los datos limpios, armar las dims del Core DW.

Orden sugerido:
1. `dim_fecha` — generarla para el rango de años completo de una sola vez
2. `dim_usuario` — consolidar alumnos de los tres sistemas usando la clave común
3. `dim_carrera`, `dim_materia` — desde Guaraní staging
4. `dim_libro`, `dim_empresa` — desde Biblioteca y Bolsa staging

Cada dim asigna una `surrogate key` propia (`usuario_sk`, `materia_sk`, etc.).

**Resultado:** `dw.dim_usuario`, `dw.dim_fecha`, `dw.dim_carrera`, etc.

---

### 6. Construir las Facts

Con las dims listas, construir los hechos. Cada fact reemplaza los IDs de origen por las surrogate keys de las dims.

Orden sugerido:
1. `fact_inscripciones`
2. `fact_notas`
3. `fact_prestamos`
4. `fact_postulaciones`

**Resultado:** `dw.fact_*` con IDs limpios y granularidad definida.

---

### 7. Construir los Data Marts

Tablas o vistas precalculadas orientadas a cada área. Sin JOINs del lado del usuario.

- `mart.academico` → inscriptos, aprobados, promedio por carrera y año
- `mart.biblioteca` → préstamos, libros más solicitados
- `mart.insercion_laboral` → postulaciones, empresas, relación con promedio académico

**Resultado:** tablas listas para conectar Power BI o Metabase directamente.

---

### 8. Conectar BI

Apuntar Power BI o Metabase al schema `mart.*` y construir los dashboards.

---

### Flujo completo

```
Guaraní / Biblioteca / Bolsa
           ↓  (Python)
         RAW
           ↓  (dbt / SQL)
        Staging
           ↓  (dbt / SQL)
    dims + facts (Core DW)
           ↓  (dbt / SQL)
       Data Marts
           ↓
  Power BI / Metabase
```

---

## Referencias Rápidas

| Prefijo     | Capa       | Ejemplo                    |
| ----------- | ---------- | -------------------------- |
| `raw_`      | Raw        | `raw_guarani_alumnos`      |
| `stg_`      | Staging    | `stg_guarani_alumnos`      |
| `dim_`      | Core DW    | `dim_usuario`              |
| `fact_`     | Core DW    | `fact_notas`               |
| `mart_`     | Data Marts | `mart_academico`           |
| `agg_`      | Agregados  | `agg_aprobados_mes`        |
| `snapshot_` | Snapshots  | `snapshot_alumnos_activos` |
