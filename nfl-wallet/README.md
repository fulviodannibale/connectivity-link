# NFL Wallet – Rutas (Gateway + Canary)

Kustomización para desplegar **solo 2 OpenShift Routes** por entorno:
- **nfl-wallet-gateway**: tráfico al gateway (frontend + APIs vía HTTPRoute del chart)
- **nfl-wallet-canary**: tráfico al canary (blue/green en prod)

Las rutas del chart Helm (`gateway.route`, `webapp.route`) se desactivan en el ApplicationSet para evitar duplicados.

## Estructura

```
nfl-wallet/
├── base/
│   ├── gateway-route.yaml   # Route -> nfl-wallet-gateway-istio
│   ├── canary-route.yaml    # Route -> nfl-wallet-gateway-istio (canary host)
│   └── kustomization.yaml
├── overlays/
│   ├── dev/                 # nfl-wallet-dev.apps... + nfl-wallet-canary.apps...
│   ├── test/
│   └── prod/
├── kustomization.yaml
└── README.md
```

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
