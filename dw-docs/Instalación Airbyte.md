# Airbyte — Guía de instalación y operación

Documentación para levantar Airbyte desde cero, tanto en local como en producción.

---

## Stack técnico

Cuando instalás Airbyte con `abctl`, el stack que se levanta es:

```
Docker → kind (Kubernetes local) → Helm (gestor de paquetes) → Airbyte
```

| Componente | Qué es | Por qué se usa |
|---|---|---|
| **Docker** | Motor de contenedores | Corre todo el stack en contenedores aislados |
| **kind** | Kubernetes in Docker | Crea un cluster Kubernetes local dentro de Docker |
| **Helm** | Gestor de paquetes para Kubernetes | Instala todos los componentes de Airbyte con un solo comando (en lugar de aplicar decenas de YAMLs manualmente) |
| **abctl** | CLI oficial de Airbyte | Orquesta todo lo anterior; es el único comando que necesitás correr |

---

## Instalación local (Ubuntu)

### Requisitos previos

| Recurso | Mínimo recomendado |
|---|---|
| CPU | 4 cores |
| RAM | 8 GB libres |
| Disco | 30 GB libres |
| Docker | v24+ instalado y corriendo |

---

### Paso 1 — Instalar `abctl`

`abctl` (Airbyte Control Tool) es el CLI oficial para gestionar instalaciones de Airbyte. Internamente usa `kind` y `Helm`, pero abstrae toda esa complejidad.

```bash
curl -LsfS https://get.airbyte.com | bash
```

Si el binario no queda en el PATH automáticamente:

```bash
export PATH=$PATH:/home/$USER/.local/bin
```

Para que persista entre sesiones, agregar esa línea al final de `~/.bashrc`:

```bash
echo 'export PATH=$PATH:/home/$USER/.local/bin' >> ~/.bashrc
source ~/.bashrc
```

Verificar instalación:

```bash
abctl version
```

---

### Paso 2 — Instalar Airbyte

Este comando levanta el cluster Kubernetes local y despliega Airbyte en él. La primera vez tarda varios minutos porque descarga las imágenes Docker.

```bash
abctl local install
```

Lo que hace internamente:
1. Instala `kind` si no está disponible
2. Crea un cluster Kubernetes local dentro de Docker
3. Usa Helm para desplegar todos los servicios de Airbyte en el cluster

---

### Paso 3 — Obtener credenciales

```bash
abctl local credentials
```

Devuelve el usuario y contraseña generados automáticamente para acceder a la UI.

---

### Paso 4 — Acceder a la UI

Abrir en el navegador:

```
http://localhost:8000
```

Ingresar con las credenciales obtenidas en el paso anterior.

---

## Comandos útiles

```bash
abctl local install       # Instalar o actualizar Airbyte
abctl local uninstall     # Desinstalar Airbyte
abctl local status        # Ver estado del cluster
abctl local credentials   # Ver usuario y contraseña
```
