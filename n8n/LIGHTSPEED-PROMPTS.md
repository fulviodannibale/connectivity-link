# OpenShift Lightspeed + MCP Server — Prompts de Prueba

## Arquitectura completa

```
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │                              CLIENTES EXTERNOS                                       │
 │                                                                                      │
 │  ┌──────────────────┐   ┌──────────────┐   ┌──────────────────┐   ┌──────────────┐  │
 │  │ OpenShift Console │   │   n8n :443    │   │  MCP Inspector   │   │  curl / SDK  │  │
 │  │ Lightspeed Plugin │   │  Workflows   │   │                  │   │              │  │
 │  └────────┬─────────┘   └──────┬───────┘   └───────┬──────────┘   └──────┬───────┘  │
 └───────────┼────────────────────┼────────────────────┼─────────────────────┼──────────┘
             │                    │                    │                     │
 ════════════╪════════════════════╪════════════════════╪═════════════════════╪══════════
             │                    │                    │                     │
 ┌───────────┼────────────────────┼────────────────────┼─────────────────────┼──────────┐
 │ NAMESPACE │ openshift-lightsp. │                    │                     │          │
 │           ▼                    │                    │                     │          │
 │ ┌─────────────────────┐       │                    │                     │          │
 │ │ lightspeed-app-svr  │       │                    │                     │          │
 │ │  (OLS v1.0.10)      │       │                    │                     │          │
 │ │  featureGate: MCP   │       │                    │                     │          │
 │ └──┬──────────────┬───┘       │                    │                     │          │
 │    │ OpenAI API   │ MCP Proto │                    │                     │          │
 │    │              │ (direct)  │                    │                     │          │
 │    ▼              │           │                    │                     │          │
 │ ┌──────────────┐  │           │                    │                     │          │
 │ │tool-choice-  │  │           │                    │                     │          │
 │ │proxy :4001   │  │           │                    │                     │          │
 │ │┄┄┄┄┄┄┄┄┄┄┄┄┄┄│  │           │                    │                     │          │
 │ │• model remap │  │           │                    │                     │          │
 │ │  llama→deep- │  │           │                    │                     │          │
 │ │  seek-r1     │  │           │                    │                     │          │
 │ │• tool_choice │  │           │                    │                     │          │
 │ │  injection   │  │           │                    │                     │          │
 │ │• SSE bridge  │  │           │                    │                     │          │
 │ │• budget fail │  │           │                    │                     │          │
 │ │  → fallback  │  │           │                    │                     │          │
 │ │  qwen-cpu    │  │           │                    │                     │          │
 │ └──────┬───────┘  │           │                    │                     │          │
 │        │          │           │                    │                     │          │
 │        ▼          │           │                    │                     │          │
 │ ┌──────────────┐  │           ▼                    │                     │          │
 │ │ LiteLLM :4000│  │    ┌──────────────┐            │                     │          │
 │ │ ┄┄┄┄┄┄┄┄┄┄┄┄ │◄─┼───│  n8n :5678   │            │                     │          │
 │ │ models DB:   │  │    │ 17 workflows │            │                     │          │
 │ │ • deepseek   │  │    │ + Mailpit    │            │                     │          │
 │ │ • llama-scout│  │    └──────────────┘            │                     │          │
 │ │ • qwen-cpu   │  │                                │                     │          │
 │ │ PostgreSQL   │  │           ┌─────────────────────────────────┐        │          │
 │ └──────┬───────┘  │           │                                 │        │          │
 │        │          │           │                                 │        │          │
 │   ┌────┴────┐     │    ┌──────▼──────────┐     ┌───────────────▼──┐     │          │
 │   │ budget  │     ├───▶│ openshift-mcp   │     │ kubernetes-mcp   │     │          │
 │   │ ok?     │     │    │ server :8080    │     │ server :8085     │     │          │
 │   └──┬──┬──┘     │    │ Quarkus (19 t.) │     │ Go (19 tools)    │     │          │
 │   yes│  │no      │    │ ocp_* prefix    │     │ k8s_* prefix     │     │          │
 │      │  │        │    └────────┬─────────┘     └────────┬─────────┘     │          │
 │      ▼  ▼        │            │                         │               │          │
 │ ┌────────────┐   │            │    cluster-admin        │               │          │
 │ │            │   │            ▼                         ▼               │          │
 └─┤────────────┼───┘     ┌──────────────────────────────────────┐        │          │
   │            │         │         Kubernetes API Server        │        │          │
   │            │         └──────────────────────────────────────┘        │          │
   │            │                                                         │          │
 ┌─┤────────────┼─────────────────────────────────────────────────────────┼──────────┘
 │ │            │  NAMESPACE: mcp-system                                  │
 │ │            │                                                         │
 │ │            │  ┌───────────────────────────────────────────┐          │
 │ │            │  │         MCP Gateway (Kuadrant/Envoy)      │◄─────────┘
 │ │            │  │  mcp-controller + mcp-gateway + istio     │
 │ │            │  │  ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄ │
 │ │            │  │  Agrega MCP servers con prefijos:         │
 │ │            │  │  • ocp_* → openshift-mcp-server           │
 │ │            │  │  • k8s_* → kubernetes-mcp-server          │
 │ │            │  │  38 tools federados en /mcp               │
 │ │            │  └───────────────────────────────────────────┘
 │ │            │
 └─┤────────────┼──────────────────────────────────────────────────────────────────────┐
   │            │  NAMESPACE: openshift-ai-models                                      │
   │            │                                                                      │
   │  ┌────────▼────────┐                                                              │
   │  │  MaaS LiteLLM   │    ┌─────────────────────────────────────┐                   │
   │  │ deepseek-r1 /   │    │  vLLM CPU (KServe InferenceService) │                   │
   │  │ llama-scout     │    │  Qwen2.5-7B-Instruct :8080          │                   │
   │  │ (EXTERNO)       │    │  served-model: qwen-2.5-7b-cpu      │                   │
   │  └─────────────────┘    │  RHOAI + Serverless operators       │                   │
   │                         │  ~170s/respuesta en CPU              │                   │
   │                         └─────────────────────────────────────┘                   │
   └───────────────────────────────────────────────────────────────────────────────────┘
```

### Flujo de datos (OLS → Tool Call → Respuesta)

```
1. Usuario pregunta en Lightspeed Console
2. OLS recibe la pregunta + descubre tools via MCP (directo a los MCP servers)
3. OLS envía chat/completions al proxy :4001
4. Proxy: remap modelo (llama→deepseek), inyecta tool_choice, stream=false
5. LiteLLM envía a MaaS (deepseek-r1-distill-qwen-14b)
   └─ Si budget error → proxy reintenta con qwen-2.5-7b-cpu (local)
6. Modelo responde con tool_call (ej: checkClusterHealth)
7. Proxy convierte respuesta a SSE stream para OLS
8. OLS ejecuta la tool via MCP server directo
9. OLS envía resultado al modelo para generar respuesta final
```

### Por qué existe cada componente

| Componente | Propósito | Necesario? |
|-----------|-----------|:----------:|
| **tool-choice-proxy** | Arregla bugs de OLS: streaming, tool_choice, model remap, fallback CPU | ✅ Sí (bug OLS v1.0.10) |
| **MCP Gateway** | Endpoint unificado para clientes externos (n8n, curl, SDK) | ✅ Para externos |
| **LiteLLM** | Proxy multi-modelo con PostgreSQL, API keys, rate limiting | ✅ Gestión modelos |
| **vLLM CPU** | Modelo local fallback cuando MaaS no disponible | ✅ Resiliencia |
| **openshift-mcp-server** | Tools Quarkus para OpenShift (ocp_*) | ✅ Core |
| **kubernetes-mcp-server** | Tools Go para Kubernetes (k8s_*) | ✅ Core |

**Modelo activo**: `deepseek-r1-distill-qwen-14b` via MaaS (remapeado por proxy desde `llama-scout-17b`)
**Modelo fallback**: `qwen-2.5-7b-cpu` local via OpenShift AI (vLLM CPU, ~170s/respuesta)

| Canal | Tool calling | URL |
|-------|:-----------:|-----|
| Console Lightspeed plugin | ✅ | `https://console-openshift-console.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| n8n workflows (LiteLLM) | ✅ | `https://n8n.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| MCP Gateway (38 tools) | ✅ | `https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp` |
| RHOAI Dashboard | ✅ | `https://rhods-dashboard-redhat-ods-applications.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |

---

## MCP Servers

### openshift-mcp-server (Quarkus · 19 tools · prefix `ocp_`)
- URL interna: `http://openshift-mcp-server.openshift-lightspeed.svc.cluster.local:8080/mcp`
- Permisos: `cluster-admin`

### kubernetes-mcp-server (Go · 19 tools · prefix `k8s_`)
- URL interna: `http://kubernetes-mcp-server.openshift-lightspeed.svc.cluster.local:8085/mcp`
- Permisos: `cluster-admin`

### MCP Gateway (Kuadrant · 38 tools federados)
- URL interna: `http://mcp-gateway.mcp-system.svc.cluster.local:8080/mcp`
- URL externa: `https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp`
- Agrega ambos servidores con prefijos `ocp_` y `k8s_`

---

## Referencia completa de tools (38)

### kubernetes-mcp-server — Lectura

| Tool | Descripción |
|------|-------------|
| `pods_list` | Lista todos los pods del clúster (todas las namespaces) |
| `pods_list_in_namespace` | Lista pods en un namespace específico |
| `pods_get` | Obtiene detalle de un pod por nombre |
| `pods_log` | Obtiene logs de un pod (con tail y container) |
| `pods_top` | Uso de CPU/memoria de pods (metrics-server) |
| `nodes_top` | Uso de CPU/memoria de nodos |
| `nodes_log` | Logs de un nodo (kubelet, kube-proxy, journals) |
| `nodes_stats_summary` | Estadísticas detalladas de un nodo vía kubelet Summary API |
| `events_list` | Eventos K8s (warnings, errores, cambios de estado) |
| `namespaces_list` | Lista todos los namespaces |
| `projects_list` | Lista todos los Projects de OpenShift |
| `resources_list` | Lista recursos por tipo (deployments, services, PVCs, CRDs, etc.) |
| `resources_get` | Obtiene un recurso específico por apiVersion/kind/name |

### kubernetes-mcp-server — Escritura

| Tool | Descripción |
|------|-------------|
| `resources_create_or_update` | Crea o actualiza un recurso con YAML |
| `resources_delete` | Elimina un recurso por apiVersion/kind/name |
| `resources_scale` | Escala replicas de un Deployment/StatefulSet/ReplicaSet |
| `pods_delete` | Elimina un pod (force restart) |
| `pods_exec` | Ejecuta un comando dentro de un pod |
| `pods_run` | Crea un pod efímero con una imagen |

### openshift-mcp-server — Observabilidad

| Tool | Descripción |
|------|-------------|
| `checkClusterHealth` | Estado general del clúster (nodos, pods, control plane) |
| `checkNodeConditions` | Condiciones de nodos (disk/memory/PID pressure, NotReady) |
| `detectResourceIssues` | Detecta pods/nodos con CPU/memoria alta o restarts excesivos |
| `getPerformanceMetrics` | Métricas de rendimiento por namespace (kubectl top) |
| `monitorDeployments` | Estado de rollout y réplicas de deployments |
| `analyzePodDisruptions` | Analiza disrupciones: evictions, OOM kills, restarts |
| `checkKubeletStatus` | Estado del kubelet y logs de error en nodos |
| `checkCrioStatus` | Estado del runtime CRI-O y logs recientes |
| `analyzeJournalctlPodErrors` | Analiza logs de journalctl por errores de pods y sistema |

### openshift-mcp-server — Provisionamiento

| Tool | Descripción |
|------|-------------|
| `createDeployment` | Crea un Deployment con imagen, réplicas, resources, ports |
| `createService` | Crea un Service (ClusterIP/NodePort/LoadBalancer) |
| `createHpa` | Crea HorizontalPodAutoscaler con targets de CPU/memoria |
| `createNetworkPolicy` | Crea NetworkPolicy (deny-all, allow-same-namespace, custom) |
| `deployDatabase` | Despliega DB efímera (postgresql, mysql, mongodb, redis) |

### openshift-mcp-server — Benchmarks (requieren kubectl en el pod)

| Tool | Descripción |
|------|-------------|
| `runCpuStressTest` | Stress test de CPU/memoria con stress-ng |
| `runStorageBenchmark` | Benchmark de storage con FIO |
| `runNetworkTest` | Test de red con iperf3 (throughput, latencia, packet loss) |
| `runDatabaseBenchmark` | Benchmark de DB con pgbench/sysbench |
| `runKubeBurner` | Test de densidad de clúster con kube-burner |

---

## Prompts por categoría

### Observabilidad del clúster

#### 1. `checkClusterHealth`
```
Check the overall health of the cluster with detailed information. Show node status, pod health, and any issues found.
```

#### 2. `checkNodeConditions`
```
Check all node conditions in the cluster. Are there any nodes with memory pressure, disk pressure, PID pressure, or not ready?
```

#### 3. `detectResourceIssues`
```
Detect resource issues in the cluster using CPU threshold 80%, memory threshold 85%, and restart threshold 5. Report any problematic pods.
```

#### 4. `getPerformanceMetrics`
```
Get performance metrics for the openshift-lightspeed namespace. Show me CPU and memory usage for all pods.
```

#### 5. `analyzePodDisruptions`
```
Analyze pod disruptions in namespace openshift-lightspeed for the last 24 hours. Were there any unexpected restarts, evictions, or OOM kills?
```

#### 6. `checkKubeletStatus`
```
Check kubelet status on all cluster nodes. Look back 24 hours and include system errors. Show me any nodes where kubelet is unhealthy.
```

#### 7. `checkCrioStatus`
```
Check CRI-O container runtime status on all nodes. Show recent logs and report any runtime failures.
```

#### 8. `analyzeJournalctlPodErrors`
```
Analyze journalctl logs for pod-related errors across the cluster. Look for OOM kills, CrashLoopBackOff, and image pull failures.
```

#### 9. `monitorDeployments`
```
Monitor all deployments in the openshift-lightspeed namespace. Show their rollout status, ready replicas, and any unavailable pods.
```

#### 10. `monitorDeployments` (otro namespace)
```
Check deployment status in the n8n-test namespace. Are all deployments healthy with all replicas ready?
```

---

### Nodos y métricas

#### 11. `nodes_top`
```
Show me the current CPU and memory usage for all nodes in the cluster. Which node is under the most load?
```

#### 12. `nodes_log`
```
Get the last 50 lines of kubelet logs from node ip-10-0-1-100. Are there any error messages?
```

#### 13. `nodes_stats_summary`
```
Get detailed resource usage statistics for node ip-10-0-1-100 including CPU, memory, filesystem, network, and PSI metrics.
```

---

### Pods

#### 14. `pods_list_in_namespace`
```
List all pods in the openshift-lightspeed namespace. Show their status, node, and restart count.
```

#### 15. `pods_list`
```
List all pods across the entire cluster. Filter by status to show only pods that are NOT in Running or Succeeded state.
```

#### 16. `pods_get`
```
Get the full details of the pod openshift-mcp-server in namespace openshift-lightspeed. Show me its container images, resource limits, and environment variables.
```

#### 17. `pods_log`
```
Get the last 100 lines of logs from the lightspeed-app-server pod in openshift-lightspeed namespace. Look for any errors or warnings.
```

#### 18. `pods_top`
```
Show me the CPU and memory consumption of all pods in openshift-lightspeed namespace. Which pods are consuming the most resources?
```

#### 19. `pods_exec`
```
Execute the command ["cat", "/etc/os-release"] in the openshift-mcp-server pod in namespace openshift-lightspeed. What OS is the container running?
```

#### 20. `pods_run`
```
Run a temporary pod using the image busybox in namespace n8n-test. Name it debug-pod.
```

---

### Namespaces y Projects

#### 21. `namespaces_list`
```
List all namespaces in the cluster. Which ones were created by ArgoCD and which are system namespaces?
```

#### 22. `projects_list`
```
List all OpenShift projects in the cluster. How many user projects vs system projects exist?
```

---

### Recursos genéricos (resources_*)

#### 23. `resources_list` — Deployments
```
List all deployments in the openshift-lightspeed namespace. Show their replicas and available counts.
```

#### 24. `resources_list` — Services
```
List all services in namespace openshift-lightspeed. Show their types and cluster IPs.
```

#### 25. `resources_list` — Routes
```
List all routes in namespace openshift-lightspeed. Show hostnames and TLS configuration.
```

#### 26. `resources_list` — PVCs
```
List all PersistentVolumeClaims in namespace openshift-lightspeed. Show their status, capacity, and storage class.
```

#### 27. `resources_list` — NetworkPolicies
```
List all NetworkPolicies in namespace openshift-lightspeed. Explain what traffic is allowed or blocked.
```

#### 28. `resources_list` — ResourceQuotas
```
List all ResourceQuotas in namespace openshift-lightspeed. How close are we to reaching the CPU and memory limits?
```

#### 29. `resources_list` — ConfigMaps
```
List all ConfigMaps in namespace openshift-lightspeed. How many are there and what are their names?
```

#### 30. `resources_list` — Secrets
```
List all Secrets in namespace openshift-lightspeed. Show their types (Opaque, kubernetes.io/tls, etc).
```

#### 31. `resources_list` — HPA
```
List all HorizontalPodAutoscalers in namespace openshift-lightspeed. Show current vs desired replicas and scaling metrics.
```

#### 32. `resources_list` — Operator Subscriptions
```
List all Subscriptions in namespace openshift-operators with API group operators.coreos.com. Show installed CSV versions and update channels.
```

#### 33. `resources_list` — MCPServerRegistrations
```
List all MCPServerRegistrations with API group mcp.kuadrant.io in namespace openshift-lightspeed. Show their Ready status and discovered tools count.
```

#### 34. `resources_get` — Recurso específico
```
Get the OLSConfig resource named "cluster" with apiVersion ols.openshift.io/v1alpha1. Show the configured MCP servers and LLM provider.
```

#### 35. `resources_scale` — Escalar
```
Scale the deployment n8n in namespace openshift-lightspeed to 2 replicas.
```

---

### Eventos

#### 36. `events_list`
```
List all events in the openshift-lightspeed namespace. Are there any Warning events related to image pull failures, OOM kills, or CrashLoopBackOff?
```

#### 37. `events_list` (cluster-wide)
```
List all Warning events across all namespaces from the last few minutes. Summarize what went wrong.
```

---

### Provisionamiento de recursos

#### 38. `createDeployment`
```
Create a new deployment called httpd-test in namespace n8n-test using image image-registry.openshift-image-registry.svc:5000/openshift/httpd:latest with 2 replicas.
```

#### 39. `createService`
```
Create a ClusterIP service called httpd-test-svc in namespace n8n-test that targets pods with label app=httpd-test, exposing port 8080 to target port 8080.
```

#### 40. `createHpa`
```
Create a HorizontalPodAutoscaler for deployment httpd-test in namespace n8n-test. Min 1 replica, max 5, scale at 70% CPU and 80% memory.
```

#### 41. `createNetworkPolicy`
```
Create a deny-all NetworkPolicy in namespace n8n-test for pods with label app=httpd-test. Then create another allowing ingress only from pods with label app=n8n.
```

#### 42. `deployDatabase`
```
Deploy a PostgreSQL database called test-db in namespace n8n-test for testing purposes.
```

#### 43. `resources_create_or_update` — YAML directo
```
Create a ConfigMap in namespace n8n-test with the following YAML:
apiVersion: v1
kind: ConfigMap
metadata:
  name: test-config
  namespace: n8n-test
data:
  APP_MODE: "production"
  LOG_LEVEL: "info"
```

---

### Limpieza

#### 44. `resources_delete`
```
Delete the deployment called httpd-test in namespace n8n-test. Then verify no pods remain.
```

#### 45. `pods_delete`
```
Delete the pod openshift-mcp-server-0 in namespace openshift-lightspeed to force a restart. Verify the new pod comes up healthy.
```

---

### Benchmarks (requieren kubectl en el pod MCP)

> **Nota**: Estas herramientas requieren `kubectl` en el pod MCP.
> No disponibles en Developer Sandbox.

#### 46. `runCpuStressTest`
```
Run a CPU stress test of type load for 30 seconds using 2 cores and 256MB of memory. Show results.
```

#### 47. `runStorageBenchmark`
```
Run a sequential-read storage benchmark with block size 4k for 30 seconds on a 1Gi volume using the default storage class.
```

#### 48. `runNetworkTest`
```
Run a network bandwidth test using TCP protocol for 30 seconds with 2 parallel streams. Measure throughput.
```

#### 49. `runDatabaseBenchmark`
```
Run a PostgreSQL oltp_read_write benchmark with 4 threads for 60 seconds on a table with 100000 rows.
```

#### 50. `runKubeBurner`
```
Run a cluster-density-v2 kube-burner test with 5 iterations in namespace kube-burner-test. Create resources and then clean up.
```

---

### Prompts multi-tool

#### 51. Análisis completo de namespace
```
Give me a complete health report for the openshift-lightspeed namespace:
1. List all running pods and their resource usage
2. Check for any Warning events
3. Monitor deployment rollout status
4. List all routes and services
```

#### 52. Diagnóstico de problemas
```
Something seems wrong in the cluster. Check node conditions, detect resource issues with default thresholds, list recent Warning events across all namespaces, and analyze pod disruptions. Summarize findings.
```

#### 53. Inventario del clúster
```
Give me a full cluster inventory:
1. How many namespaces/projects exist?
2. List all nodes with their CPU/memory usage
3. Check overall cluster health
4. List all Operator Subscriptions and their status
```

#### 54. Auditoría de seguridad
```
Perform a security audit of namespace openshift-lightspeed:
1. List all NetworkPolicies
2. List all Secrets and their types
3. Check if any pods are running as root
4. List all ServiceAccounts
```

#### 55. Provisioning completo de app
```
In namespace n8n-test:
1. Create a deployment called myapp using image nginx:latest with 2 replicas
2. Create a ClusterIP service for it on port 80
3. Create a HPA with min 1 max 5 replicas at 70% CPU
4. Verify everything is running
```

#### 56. MCP Gateway status
```
Check the MCP Gateway infrastructure:
1. List MCPServerRegistrations in openshift-lightspeed namespace (group mcp.kuadrant.io)
2. List MCPGatewayExtensions in mcp-system namespace (group mcp.kuadrant.io)
3. List pods in mcp-system namespace
4. Are all components healthy?
```

---

## Workflows n8n (17)

| # | Workflow | MCP Tool | Servidor |
|---|----------|----------|----------|
| 1 | Pod Status (Agent) | `pods_list_in_namespace` | kubernetes-mcp |
| 2 | Pod Status (Granite) | `pods_list_in_namespace` | kubernetes-mcp |
| 3 | Deployment Rollout Status | `monitorDeployments` | openshift-mcp |
| 4 | Resource Quota Monitor | `resources_list` | kubernetes-mcp |
| 5 | Helm Releases Audit | `helm_list` | kubernetes-mcp |
| 6 | Route TLS Expiry | `resources_list` (routes) | kubernetes-mcp |
| 7 | Event Anomaly Detector | `events_list` | kubernetes-mcp |
| 8 | Cluster Test Suite | Multi-tool (7 tools) | ambos |
| 9 | Cluster Revert | `resources_delete` | kubernetes-mcp |
| 10 | Health Dashboard | Multi-tool (4 tools) | ambos |
| 11 | Resource Provisioner | `createDeployment` + `deployDatabase` | openshift-mcp |
| 12 | Node Capacity Monitor | `nodes_top` | kubernetes-mcp |
| 13 | Pod Resource Usage (Top) | `pods_top` | kubernetes-mcp |
| 14 | Namespace Inventory | `projects_list` | kubernetes-mcp |
| 15 | PVC Storage Monitor | `resources_list` (PVCs) | kubernetes-mcp |
| 16 | Operator Health Check | `resources_list` (Subscriptions) | kubernetes-mcp |
| 17 | MCP Gateway Status | Multi-tool (3 tools) | kubernetes-mcp |

Todos siguen: **Manual Trigger → Set Parameters → MCP Call → AI Analysis (LiteLLM) → Email Report (Mailpit)**

---

## URLs del entorno

| Servicio | URL |
|----------|-----|
| OpenShift Console | `https://console-openshift-console.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| n8n | `https://n8n.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| Mailpit | `https://n8n-mailpit.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| MCP Gateway | `https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp` |
| MCP Inspector | `https://openshift-mcp-server-inspector-openshift-lightspeed.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| LiteLLM UI | `https://openshift-mcp-server-litellm-openshift-lightspeed.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/ui` |

---

## Test con MCP Gateway (curl)

```bash
# 1. Initialize session
SESSION=$(curl -sk -X POST \
  https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test","version":"1.0"}}}' \
  -D - 2>/dev/null | grep -i mcp-session-id | tr -d '\r' | awk -F': ' '{print $2}')

# 2. Send initialized notification
curl -sk -X POST \
  https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -H "Mcp-Session-Id: $SESSION" \
  -d '{"jsonrpc":"2.0","method":"notifications/initialized"}'

# 3. List all 38 federated tools
curl -sk -X POST \
  https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -H "Mcp-Session-Id: $SESSION" \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'

# 4. Call a tool (e.g. list pods in openshift-lightspeed)
curl -sk -X POST \
  https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -H "Mcp-Session-Id: $SESSION" \
  -d '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"k8s_pods_list_in_namespace","arguments":{"namespace":"openshift-lightspeed"}}}'
```

## Test con LiteLLM directo (curl)

```bash
curl -sk https://openshift-mcp-server-litellm-openshift-lightspeed.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/v1/chat/completions \
  -H "Authorization: Bearer sk-openshift-mcp-1234" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "llama-scout-17b",
    "messages": [{"role": "user", "content": "List all pods in openshift-lightspeed"}],
    "tools": [{"type":"function","function":{"name":"pods_list_in_namespace","description":"List pods in namespace","parameters":{"type":"object","properties":{"namespace":{"type":"string"}},"required":["namespace"]}}}],
    "tool_choice": "auto",
    "max_tokens": 200
  }'
```
