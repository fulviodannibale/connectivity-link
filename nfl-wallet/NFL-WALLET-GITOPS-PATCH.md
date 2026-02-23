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
