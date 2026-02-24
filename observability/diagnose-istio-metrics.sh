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
echo "=== 3. ServiceMonitor/PodMonitor in openshift-cluster-observability-operator ==="
kubectl get servicemonitor,podmonitor -n openshift-cluster-observability-operator 2>/dev/null | grep -E "nfl-wallet|NAME" || echo "No nfl-wallet monitors (or CRD not installed)"

echo ""
echo "=== 3b. Service labels (verify selector matches) ==="
echo "  Run: kubectl get svc -n $NS_PROD -l gateway.networking.k8s.io/gateway-name -o yaml | grep -A20 'labels:'"

echo ""
echo "=== 4. Prometheus targets (nfl-wallet jobs) ==="
PROM_POD=$(kubectl get pods -n openshift-cluster-observability-operator -l 'app.kubernetes.io/name=prometheus' -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
[ -z "$PROM_POD" ] && PROM_POD=$(kubectl get pods -n openshift-cluster-observability-operator -l 'app=prometheus' -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
if [ -n "$PROM_POD" ]; then
  kubectl exec -n openshift-cluster-observability-operator $PROM_POD -c prometheus -- wget -qO- 'http://localhost:9090/api/v1/targets' 2>/dev/null | jq -r '.data.activeTargets[] | select(.labels.job | test("nfl-wallet")) | "\(.labels.job) \(.labels.namespace) \(.health)"' 2>/dev/null || echo "Could not query Prometheus targets"
else
  echo "Prometheus pod not found. Port-forward connectivity-link-stack-prometheus and check Status → Targets in Prometheus UI."
fi

echo ""
echo "=== 5. Pod labels (gateway/waypoint for PodMonitor selector) ==="
kubectl get pods -n $NS_PROD -l 'gateway.networking.k8s.io/gateway-name' -o custom-columns='NAME:.metadata.name,COMPONENT:.metadata.labels.app\.kubernetes\.io/component' 2>/dev/null || true

echo ""
echo "=== 6. Test metrics endpoint on a gateway pod ==="
GATEWAY_POD=$(kubectl get pods -n $NS_PROD -l gateway.networking.k8s.io/gateway-name -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
if [ -n "$GATEWAY_POD" ]; then
  echo "Pod: $GATEWAY_POD"
  echo "To test metrics (container has no curl): run in another terminal:"
  echo "  kubectl port-forward -n $NS_PROD $GATEWAY_POD 15090:15090 15021:15021"
  echo "  curl -sS localhost:15090/stats/prometheus | grep istio_requests_total | head -2"
  echo "  curl -sS localhost:15021/stats/prometheus | grep istio_requests_total | head -2"
else
  echo "No gateway pod found. List pods: kubectl get pods -n $NS_PROD"
fi
