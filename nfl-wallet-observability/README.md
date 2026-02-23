# NFL Wallet Observability

Grafana Operator, dashboard, and datasource for NFL Wallet (dev, test, prod), from [nfl-wallet-gitops/observability](https://github.com/maximilianoPizarro/nfl-wallet-gitops/tree/main/observability).

The Grafana Route host is overridden with the connectivity-link cluster domain (`cluster-l29wg.dynamic.redhatworkshops.io`).

## Deployment

The ApplicationSet `nfl-wallet-observability` deploys this app to the `observability` namespace.

To change the cluster domain, edit the patch in `kustomization.yaml` (Route `/spec/host` path).

## Requirements

- Grafana Operator installed
- Prometheus scraping Istio metrics (the datasource uses `promxy-acm-observability` by default; adjust the URL in nfl-wallet-gitops if your Prometheus is on a different host)
