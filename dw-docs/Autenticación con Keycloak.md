# Airbyte — Autenticación con Keycloak

Airbyte corre en Kubernetes local (via `abctl`/`kind`) y queda expuesto en el host en el puerto `8000`.
Como no es un contenedor Docker Compose, no puede tener labels de Traefik directamente.
La solución es exponerlo como upstream estático en la configuración dinámica de Traefik,
protegido por oauth2-proxy que delega la autenticación a Keycloak.

```
Usuario
  ↓
Traefik (websecure)
  ↓
oauth2-proxy  ←→  Keycloak (auth.frba.utn.edu.ar/realms/FRBA)
  ↓
Airbyte (172.18.2.1:8000)
```

---

## Contexto de red

| Host | IP en traefik-net |
|---|---|
| Traefik | 172.18.2.2 |
| Host (gateway) | 172.18.2.1 |

Airbyte escucha en `localhost:8000` del host. Traefik lo alcanza en `http://172.18.2.1:8000` a través de la red `traefik-net`.

---

## Paso 1 — Crear cliente OIDC en Keycloak

Entrar a `https://auth.frba.utn.edu.ar` como admin.

```
Clients → Create client
  Client ID:   oauth2-proxy
  Client type: OpenID Connect
```

En la pestaña **Settings**:

```
Root URL:             https://airbyte.frba.utn.edu.ar
Valid redirect URIs:  https://airbyte.frba.utn.edu.ar/oauth2/callback
Web Origins:          https://airbyte.frba.utn.edu.ar
```

En la pestaña **Credentials**, copiar el `Client Secret`.

---

## Paso 2 — Crear grupo de acceso en Keycloak

```
Groups → Create group
  Nombre: data-platform
```

Agregar usuarios al grupo:

```
Users → <usuario> → Groups → Join → data-platform
```

---

## Paso 3 — Exponer grupos en el JWT

```
Clients → oauth2-proxy → Client Scopes → Add mapper → By configuration
  Name:             groups
  Mapper Type:      Group Membership
  Token Claim Name: groups
  Add to ID token:  ON
```

Esto hace que el token incluya:

```json
{
  "groups": ["/data-platform"]
}
```

---

## Paso 4 — Generar COOKIE_SECRET

El `COOKIE_SECRET` es la clave con la que oauth2-proxy firma las cookies de sesión del navegador. Si cambia, todas las sesiones activas se invalidan.

```bash
openssl rand -base64 32
```

---

## Paso 5 — Crear el .env

Crear `proyecto-sia/airbyte/.env`:

```env
CLIENT_SECRET=<secret copiado del paso 1>
COOKIE_SECRET=<generado en el paso 4>
```

---

## Paso 6 — Crear docker-compose de oauth2-proxy

Crear `proyecto-sia/airbyte/docker-compose.yml`:

```yaml
services:
  oauth2-proxy:
    image: quay.io/oauth2-proxy/oauth2-proxy:v7.12.0
    restart: unless-stopped
    command:
      - --provider=oidc
      - --oidc-issuer-url=https://auth.frba.utn.edu.ar/realms/FRBA
      - --client-id=oauth2-proxy
      - --client-secret=${CLIENT_SECRET}
      - --cookie-secret=${COOKIE_SECRET}
      - --http-address=0.0.0.0:4180
      - --reverse-proxy=true
      - --email-domain=*
    labels:
      - traefik.enable=true
      - traefik.http.routers.oauth.rule=Host(`airbyte.frba.utn.edu.ar`) && PathPrefix(`/oauth2`)
      - traefik.http.routers.oauth.entrypoints=websecure
      - traefik.http.routers.oauth.tls=true
      - traefik.http.services.oauth.loadbalancer.server.port=4180
    networks:
      - traefik

networks:
  traefik:
    external: true
    name: traefik-net
```

Levantar:

```bash
cd proyecto-sia/airbyte
docker compose up -d
```

---

## Paso 7 — Crear configuración dinámica de Traefik

Crear `proyecto-sia/traefik/configuration/airbyte.yaml`:

```yaml
http:
  routers:
    airbyte:
      rule: "Host(`airbyte.frba.utn.edu.ar`)"
      entrypoints: websecure
      tls: true
      middlewares:
        - keycloak-auth
      service: airbyte

  services:
    airbyte:
      loadBalancer:
        servers:
          - url: "http://172.18.2.1:8000"

  middlewares:
    keycloak-auth:
      forwardAuth:
        address: "http://oauth2-proxy:4180/oauth2/auth"
        trustForwardHeader: true
```

Traefik lo levanta automáticamente (tiene `watch: true` en esa carpeta). No hace falta reiniciarlo.

---

## Paso 8 — Probar

Abrir `https://airbyte.frba.utn.edu.ar`.

Flujo esperado:

1. Traefik recibe la request
2. ForwardAuth la manda a oauth2-proxy
3. oauth2-proxy redirige a Keycloak
4. El usuario se loguea con su cuenta FRBA
5. Keycloak redirige de vuelta con el token
6. oauth2-proxy valida y deja pasar
7. Traefik enruta a Airbyte en `172.18.2.1:8000`

---

## Paso 9 — Restringir por grupo (opcional)

Una vez que el flujo básico funcione, agregar en el `docker-compose.yml` de oauth2-proxy:

```yaml
- --allowed-group=/data-platform
```

Así solo entran usuarios del grupo `data-platform`. El resto recibe `403 Forbidden`.

---

## Dev vs Producción

| | Dev | Producción |
|---|---|---|
| Keycloak issuer | `auth-dev.frba.utn.edu.ar/realms/frba` | `auth.frba.utn.edu.ar/realms/FRBA` |
| Airbyte URL | `airbyte-dev.frba.utn.edu.ar` | `airbyte.frba.utn.edu.ar` |
| abctl puerto | `localhost:8000` | `localhost:8000` |
