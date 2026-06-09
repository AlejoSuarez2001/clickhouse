# Airbyte — Exposición con Traefik (detrás de VPN)

Airbyte ya tiene su propio login con email y contraseña generado por `abctl`.
Como está detrás de la VPN de la UTN, no hace falta agregar autenticación extra en Traefik.

El único paso es exponerlo en un dominio accesible desde la VPN en lugar de `localhost:8000`.

---

## Paso 1 — Crear configuración dinámica de Traefik

Crear `proyecto-sia/traefik/configuration/airbyte.yaml`:

```yaml
http:
  routers:
    airbyte:
      rule: "Host(`airbyte.frba.utn.edu.ar`)"
      entrypoints: websecure
      tls: true
      service: airbyte

  services:
    airbyte:
      loadBalancer:
        servers:
          - url: "http://172.18.2.1:8000"
```

Traefik lo levanta automáticamente. No hace falta reiniciarlo.

---

## Paso 2 — Probar

Conectarse a la VPN y abrir `https://airbyte.frba.utn.edu.ar`.

Aparece el login nativo de Airbyte. Ingresar con las credenciales generadas por `abctl`:

```bash
abctl local credentials
```

---

## Capas de seguridad

| Capa | Qué protege |
|---|---|
| VPN | Solo usuarios de la red UTN llegan a la URL |
| Login de Airbyte | Usuario y contraseña para entrar a la UI |

---

## Notas

- `172.18.2.1` es la IP del host en la red `traefik-net` (gateway del subnet `172.18.2.0/24`).
- Si en el futuro se necesita SSO o acceso sin VPN, ver [[Autenticación con Keycloak]].
