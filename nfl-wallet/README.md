# NFL Wallet – Rutas (Gateway + Canary)

Kustomización para desplegar las rutas de NFL Wallet:
- **dev/test**: solo **nfl-wallet-gateway** (el host canary es cluster-wide, solo en prod)
- **prod**: **nfl-wallet-gateway** + **nfl-wallet-canary** + API keys para AuthPolicy

Las rutas del chart Helm (`gateway.route`, `webapp.route`) se desactivan en el ApplicationSet para evitar duplicados.

## Estructura

```
nfl-wallet/
├── base/                    # gateway route (todos los envs)
│   ├── gateway-route.yaml
│   └── kustomization.yaml
├── base-canary/             # canary route (solo prod)
│   ├── canary-route.yaml
│   └── kustomization.yaml
├── overlays/
│   ├── dev/                 # solo gateway
│   ├── test/                # solo gateway
│   └── prod/                # gateway + canary + api-keys-secret.yaml
└── README.md
```

## API keys (prod)

El AuthPolicy en prod exige el header `X-Api-Key`. Los Secrets en `overlays/prod/api-keys-secret.yaml` proveen las keys. Para producción, reemplazar por Sealed Secrets o External Secrets; no commitear keys reales en texto plano.

## Cluster domain

Por defecto: `cluster-l29wg.dynamic.redhatworkshops.io`. Para cambiar, editar los patches en cada overlay.

## Despliegue

El ApplicationSet `nfl-wallet-routes` despliega automáticamente:
- `nfl-wallet-routes-dev` → `nfl-wallet/overlays/dev` → namespace `nfl-wallet-dev`
- `nfl-wallet-routes-test` → `nfl-wallet/overlays/test` → namespace `nfl-wallet-test`
- `nfl-wallet-routes-prod` → `nfl-wallet/overlays/prod` → namespace `nfl-wallet-prod`

Manual:
```bash
kustomize build nfl-wallet/overlays/dev | kubectl apply -f -
```
