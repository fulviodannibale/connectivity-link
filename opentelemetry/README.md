# OpenTelemetry (Red Hat build)

This ArgoCD Application deploys OpenTelemetry resources using the **Red Hat build of OpenTelemetry Operator**.

## Prerequisites

- **OpenTelemetry Operator** must be installed (included in `operators/templates/opentelemetry-operator.yaml`). The operator runs in `openshift-opentelemetry-operator` and watches all namespaces.

## Resources

- **Namespace**: `openshift-opentelemetry`
- **OpenTelemetryCollector**: `connectivity-link-collector` – base deployment with OTLP receiver (gRPC 4317, HTTP 4318).

## Configuration

The base collector receives OTLP (traces, metrics, logs) and exports to logging. Extend `spec.config` to add exporters for:

- **Prometheus**: `prometheus` exporter for metrics
- **Jaeger**: `jaeger` or `otlp` exporter for traces
- **Loki**: `loki` exporter for logs

## Verification

```bash
oc get opentelemetrycollector -n openshift-opentelemetry
oc get pods -n openshift-opentelemetry
```
