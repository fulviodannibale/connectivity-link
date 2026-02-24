# Patch requerido en nfl-wallet-gitops

El chart de nfl-wallet-gitops crea un AuthPolicy **sin condiciones** que exige API key para todas las rutas (incluyendo Swagger). Eso sobrescribe o compite con el AuthPolicy de connectivity-link que permite acceso anónimo a Swagger.

El ApplicationSet en connectivity-link ya pasa `authPolicy.enabled: "false"` para deshabilitar el AuthPolicy del chart. Para que funcione, debes aplicar este cambio en el repo **nfl-wallet-gitops**:

## Archivos a modificar

Envolver el contenido de los templates de AuthPolicy con una condición en:

- `nfl-wallet-prod/templates/auth-policy.yaml`
- `nfl-wallet-test/templates/auth-policy.yaml`

## Cambio

**Antes** (inicio del archivo):
```yaml
# AuthPolicy: restricts access to prod APIs...
apiVersion: kuadrant.io/v1
kind: AuthPolicy
metadata:
  ...
```

**Después**:
```yaml
{{- if .Values.authPolicy.enabled | default true }}
# AuthPolicy: restricts access to prod APIs...
apiVersion: kuadrant.io/v1
kind: AuthPolicy
metadata:
  ...
```

Y al **final del archivo**, añadir:
```yaml
{{- end }}
```

## Ejemplo completo (nfl-wallet-prod)

```yaml
{{- if .Values.authPolicy.enabled | default true }}
apiVersion: kuadrant.io/v1
kind: AuthPolicy
metadata:
  name: nfl-wallet-prod-auth
  namespace: {{ .Release.Namespace }}
  # ... resto igual ...
spec:
  targetRef:
    # ...
  rules:
    authentication:
      "api-key":
        # ...
{{- end }}
```

Con `authPolicy.enabled: "false"` en el ApplicationSet, el chart no creará su AuthPolicy y solo se usará el de connectivity-link (con bypass para Swagger).

---

## PodMonitor: puerto de métricas (15090)

El chart crea un PodMonitor para el gateway con puerto 15020, pero las métricas de Istio están en **15090** (`/stats/prometheus`). El ApplicationSet ya pasa `nfl-wallet.observability.gatewayPodMonitor.port: "15090"`.

Para que funcione, el template del PodMonitor en nfl-wallet-gitops debe usar el valor:

```yaml
# En el template del PodMonitor (ej. podmonitor-gateway-rhobs.yaml)
podMetricsEndpoints:
  - port: {{ .Values.observability.gatewayPodMonitor.port | default "15020" }}
    path: /stats/prometheus
    interval: 30s
```

Y en `values.yaml` o `helm-values.yaml`:
```yaml
observability:
  gatewayPodMonitor:
    port: "15020"  # default; ApplicationSet override: 15090
```
