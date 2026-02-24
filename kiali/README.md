# Kiali

Observability console for the Istio service mesh. Provides topology, metrics, traces, and configuration validation.

## Prerequisites

- **kiali-ossm** operator installed (in `operators` Helm values)
- **Istio** control plane running in `istio-system` (servicemeshoperator3)
- **Prometheus** for metrics (connectivity-link observability stack)

## What is deployed

- **Kiali CR** (`kiali`): Custom resource that the Kiali Operator watches to deploy Kiali in `openshift-cluster-observability-operator`

## Configuration

- **Prometheus**: `prometheus-operated` in `openshift-cluster-observability-operator`
- **Grafana**: NFL Wallet Grafana instance (optional link from Kiali UI)
- **cluster_wide_access**: true — view all namespaces in the mesh

## Usage

1. Ensure the **operators** application has synced (kiali-ossm installed).
2. Sync the **kiali** application in ArgoCD.
3. Access Kiali via the Route created by the operator, or: `istioctl dashboard kiali`

## Links

- [Kiali Documentation](https://kiali.io/docs/)
- [Kiali CR Reference](https://kiali.io/docs/configuration/kialis.kiali.io/)
