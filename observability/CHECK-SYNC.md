# Observability sync checklist

If `kubectl get servicemonitor,podmonitor -n openshift-cluster-observability-operator -l connectivity-link.redhat.com/monitor=true` returns "No resources found":

## 1. Verify changes are in Git
```bash
git status
git log -1 --oneline observability/
```
Ensure observability/ changes are committed and pushed to `main`.

## 2. Check Argo CD observability app
```bash
# App status
argocd app get observability 2>/dev/null || oc get application observability -n openshift-gitops -o yaml

# Force refresh and sync
argocd app get observability --refresh
argocd app sync observability
```

## 3. Check CRD exists (Cluster Observability Operator)
```bash
kubectl get crd servicemonitors.monitoring.rhobs.io
kubectl get crd podmonitors.monitoring.rhobs.io
```

## 4. List ALL ServiceMonitors (no label filter)
```bash
kubectl get servicemonitor -n openshift-cluster-observability-operator
kubectl get servicemonitor -A
```

## 5. Manual apply (for testing)
```bash
cd observability
kubectl apply -k .
```
