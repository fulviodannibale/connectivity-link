#!/bin/bash
# Diagnose why Istio metrics (istio_requests_total) are not visible in Prometheus/Grafana.
# Run from connectivity-link repo root.

set -e
NS_PROD=nfl-wallet-prod
NS_TEST=nfl-wallet-test

echo "=== 1. Gateway Services (ServiceMonitor selector) ==="
kubectl get svc -n $NS_PROD -l gateway.networking.k8s.io/gateway-name 2>/dev/null || echo "No services found"
kubectl get svc -n $NS_TEST -l gateway.networking.k8s.io/gateway-name 2>/dev/null || echo "No services found"

echo ""
echo "=== 2. Gateway/Waypoint Pods (PodMonitor selector) ==="
kubectl get pods -n $NS_PROD -l gateway.networking.k8s.io/gateway-name 2>/dev/null || echo "No pods found"
kubectl get pods -n $NS_TEST -l gateway.networking.k8s.io/gateway-name 2>/dev/null || echo "No pods found"

echo ""
echo "=== 3. ServiceMonitor/PodMonitor in observability ==="
kubectl get servicemonitor,podmonitor -n observability -l connectivity-link.redhat.com/monitor=true 2>/dev/null | grep -E "nfl-wallet|NAME" || true

echo ""
echo "=== 4. Prometheus targets (nfl-wallet jobs) ==="
PROM_POD=$(kubectl get pods -n observability -l app.kubernetes.io/name=prometheus -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
if [ -n "$PROM_POD" ]; then
  kubectl exec -n observability $PROM_POD -c prometheus -- wget -qO- 'http://localhost:9090/api/v1/targets' 2>/dev/null | jq -r '.data.activeTargets[] | select(.labels.job | test("nfl-wallet")) | "\(.labels.job) \(.labels.namespace) \(.health)"' 2>/dev/null || echo "Could not query Prometheus targets"
else
  echo "Prometheus pod not found. Port-forward and check Status → Targets in Prometheus UI."
fi

echo ""
echo "=== 5. Pod labels (to verify ServiceMonitor/PodMonitor selectors) ==="
kubectl get pods -n $NS_PROD -o custom-columns='NAME:.metadata.name,LABELS:.metadata.labels' 2>/dev/null | head -10 || true

echo ""
echo "=== 6. Test metrics endpoint on a gateway pod ==="
GATEWAY_POD=$(kubectl get pods -n $NS_PROD -l gateway.networking.k8s.io/gateway-name -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
if [ -n "$GATEWAY_POD" ]; then
  echo "Pod: $GATEWAY_POD"
  echo "Testing port 15090 (Envoy stats):"
  kubectl exec -n $NS_PROD $GATEWAY_POD -- curl -sS 'localhost:15090/stats/prometheus' 2>/dev/null | grep -E "istio_requests_total|envoy_" | head -2 || echo "  No metrics on 15090"
  echo "Testing port 15021 (Service exposes this):"
  kubectl exec -n $NS_PROD $GATEWAY_POD -- curl -sS 'localhost:15021/stats/prometheus' 2>/dev/null | grep -E "istio_requests_total|envoy_" | head -2 || echo "  No metrics on 15021"
else
  echo "No gateway pod found. List pods: kubectl get pods -n $NS_PROD"
fi
