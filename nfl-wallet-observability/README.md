# NFL Wallet Observability

Grafana Operator, dashboard, and datasource for NFL Wallet (dev, test, prod), from [nfl-wallet-gitops/observability](https://github.com/maximilianoPizarro/nfl-wallet-gitops/tree/main/observability).

The Grafana Route host is overridden with the connectivity-link cluster domain (`cluster-l29wg.dynamic.redhatworkshops.io`).

## Deployment

The ApplicationSet `nfl-wallet-observability` deploys this app to the `observability` namespace.

To change the cluster domain, edit the patch in `kustomization.yaml` (Route `/spec/host` path).

## Requirements

- Grafana Operator installed
- **Observability** app synced (MonitoringStack + ServiceMonitors for nfl-wallet-test/prod gateways)
- The datasource is patched to use `connectivity-link-stack-prometheus` (in-cluster) instead of the default Promxy/ACM URL
- The dashboard is patched for single-cluster (removed `cluster` filter; metrics may not have that label)

## Troubleshooting: no data in dashboard

1. **Verify Prometheus targets** – In Prometheus UI (port-forward or route), check Status → Targets. Ensure `nfl-wallet-test-gateway-metrics` and `nfl-wallet-prod-gateway-metrics` show UP.
2. **Generate traffic** – Send requests to the gateways so metrics exist:
   ```bash
   curl -H "X-Api-Key: nfl-wallet-customers-key" https://nfl-wallet-test.apps.cluster-l29wg.dynamic.redhatworkshops.io/api-customers/Customers
   curl -H "X-Api-Key: nfl-wallet-customers-key" https://nfl-wallet-prod.apps.cluster-l29wg.dynamic.redhatworkshops.io/api-customers/Customers
   ```
3. **Check metric names in Grafana Explore** – Run `istio_requests_total` to confirm metrics exist and inspect labels.
