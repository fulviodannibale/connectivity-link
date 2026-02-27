# Observability (Cluster Observability Operator)

This ArgoCD Application deploys observability resources using the **Red Hat OpenShift Cluster Observability Operator (COO)**. All resources are deployed to **openshift-cluster-observability-operator** (consolidated with the COO operator namespace).

## Prerequisites

- **Cluster Observability Operator** must be installed (included in `operators` Helm values). The operator runs in `openshift-cluster-observability-operator` and provides the `MonitoringStack` CRD.

## What is deployed

- **Namespace**: `openshift-cluster-observability-operator`
- **MonitoringStack** (`connectivity-link-stack`): A monitoring stack that includes:
  - **Prometheus** for metrics collection
  - **Alertmanager** for alert routing (enabled)
  - **Thanos Querier** via `ThanosQuerier` CR for central querying
  - Configurable retention (default 7 days)
- **ServiceMonitor** (`kuadrant`): Discovers and scrapes Kuadrant/Authorino metrics from the `istio-system` namespace so the COO Prometheus can collect them. The Kuadrant CR in `rhcl-operator/kuadrant.yaml` has `components.observability.enable: true` so the controller exposes metrics.
- **ServiceMonitor** (`litemaas-gateway-metrics`): Scrapes Envoy metrics (port 15090) for the LiteMaaS gateway so request metrics (e.g. `istio_requests_total`) are available.
- **ServiceMonitor** (`neuralbank-gateway-metrics`): Same for the Neuralbank gateway so request metrics are available for both gateways.
- **ServiceMonitor** (`nfl-wallet-*-gateway-metrics`, `nfl-wallet-*-waypoint-metrics`): Scrapes Envoy metrics (port 15090) for NFL Wallet gateways and waypoints.
- **PodMonitor** (`nfl-wallet-*-gateway-pods`, `nfl-wallet-*-waypoint-pods`): Fallback when ServiceMonitor selector doesn't match; selects gateway/waypoint pods directly.

## Usage

1. Ensure the **operators** application has synced so the Cluster Observability Operator is installed.
2. Sync the **observability** application in ArgoCD.
3. Prometheus and related resources will be created in the `openshift-cluster-observability-operator` namespace by the COO.
4. To add dashboards or Grafana, deploy the [Grafana Operator](https://docs.openshift.com/container-platform/latest/monitoring/enabling-the-grafana-operator.html) and create a Grafana instance with Prometheus as a data source (e.g. the service exposed by the MonitoringStack).

## Operator versions

Observability depends on the **Cluster Observability Operator (COO)**. It is installed via the `operators` application (`operators/helm-values.yaml`):

- **cluster-observability-operator**: namespace `openshift-cluster-observability-operator`, channel `stable`, source `redhat-operators`.

The `MonitoringStack` CR uses API `monitoring.rhobs/v1alpha1`. Ensure the operators app has synced so COO is installed before syncing observability.

## Troubleshooting: no request metrics

**ServiceMonitors use `monitoring.rhobs/v1`** (COO). The MonitoringStack `resourceSelector` matches label `connectivity-link.redhat.com/monitor: "true"`.

If you don't see request metrics (e.g. `istio_requests_total`) for the gateways:

1. **COO and MonitoringStack**
   - Confirm the operator is installed: `oc get csv -n openshift-cluster-observability-operator`
   - Confirm the stack exists and Prometheus is running: `oc get monitoringstack -n openshift-cluster-observability-operator` and `oc get pods -n openshift-cluster-observability-operator`

2. **ServiceMonitors, PodMonitors and targets**
   - ServiceMonitors match Services; PodMonitors match Pods directly (fallback for NFL Wallet).
   - Check gateway Services: `oc get svc -n nfl-wallet-test -l gateway.networking.k8s.io/gateway-name` (same for nfl-wallet-prod).
   - Check gateway Pods: `oc get pods -n nfl-wallet-prod -l gateway.networking.k8s.io/gateway-name` (gateway and waypoint pods).
   - **See actual pod labels** (if no targets): `oc get pods -n nfl-wallet-prod --show-labels` and look for gateway/waypoint pods.
   - Verify metrics endpoint (container has no curl; use port-forward): `kubectl port-forward -n nfl-wallet-prod deploy/nfl-wallet-gateway-istio 15090:15090 15021:15021` then `curl localhost:15090/stats/prometheus | head -5`
   - In Prometheus (port-forward `connectivity-link-stack-prometheus` or OpenShift Observe), check **Status → Targets** and ensure `nfl-wallet-*` jobs show targets and are "UP".

3. **Grafana / dashboards**
   - If you use Grafana, ensure the datasource points to the Prometheus instance (e.g. `connectivity-link-stack-prometheus.openshift-cluster-observability-operator.svc.cluster.local:9090`). Request metrics will appear as `istio_requests_total` and similar when scraped from the gateway Envoy (port 15090).

## Links

- [Cluster Observability Operator documentation](https://docs.redhat.com/en/documentation/openshift_container_platform/latest/html-single/cluster_observability_operator/)
- [MonitoringStack CR reference](https://docs.redhat.com/en/documentation/openshift_container_platform/latest/html-single/cluster_observability_operator/#monitoring-stack-cr)
