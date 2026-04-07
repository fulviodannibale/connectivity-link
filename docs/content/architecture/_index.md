---
title: "Architecture AI/MCP"
description: "Complete architecture diagram of the AI and MCP integration with OpenShift Lightspeed, LiteLLM, MCP Gateway, and vLLM CPU fallback"
---

## Complete Architecture

```
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │                              EXTERNAL CLIENTS                                       │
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
 │ │            │  │  Aggregates MCP servers with prefixes:    │
 │ │            │  │  • ocp_* → openshift-mcp-server           │
 │ │            │  │  • k8s_* → kubernetes-mcp-server          │
 │ │            │  │  38 federated tools on /mcp               │
 │ │            │  └───────────────────────────────────────────┘
 │ │            │
 └─┤────────────┼──────────────────────────────────────────────────────────────────────┐
   │            │  NAMESPACE: openshift-ai-models                                      │
   │            │                                                                      │
   │  ┌────────▼────────┐                                                              │
   │  │  MaaS LiteLLM   │    ┌─────────────────────────────────────┐                   │
   │  │ deepseek-r1 /   │    │  vLLM CPU (KServe InferenceService) │                   │
   │  │ llama-scout     │    │  Qwen2.5-7B-Instruct :8080          │                   │
   │  │ (EXTERNAL)      │    │  served-model: qwen-2.5-7b-cpu      │                   │
   │  └─────────────────┘    │  RHOAI + Serverless operators       │                   │
   │                         │  ~170s/response on CPU               │                   │
   │                         └─────────────────────────────────────┘                   │
   └───────────────────────────────────────────────────────────────────────────────────┘
```

## Data Flow (OLS → Tool Call → Response)

```
1. User asks a question in Lightspeed Console
2. OLS receives the question + discovers tools via MCP (direct to MCP servers)
3. OLS sends chat/completions to proxy :4001
4. Proxy: remap model (llama→deepseek), inject tool_choice, stream=false
5. LiteLLM sends to MaaS (deepseek-r1-distill-qwen-14b)
   └─ If budget error → proxy retries with qwen-2.5-7b-cpu (local)
6. Model responds with tool_call (e.g.: checkClusterHealth)
7. Proxy converts response to SSE stream for OLS
8. OLS executes the tool via direct MCP server
9. OLS sends result to model to generate final response
```

## Component Reference

| Component | Purpose | Required? |
|-----------|---------|:---------:|
| **tool-choice-proxy** | Fixes OLS bugs: streaming, tool_choice, model remap, CPU fallback | Yes (OLS v1.0.10 bug) |
| **MCP Gateway** | Unified endpoint for external clients (n8n, curl, SDK) | Yes, for external access |
| **LiteLLM** | Multi-model proxy with PostgreSQL, API keys, rate limiting | Yes, model management |
| **vLLM CPU** | Local fallback model when MaaS is unavailable | Yes, resilience |
| **openshift-mcp-server** | Quarkus tools for OpenShift (ocp_*) | Yes, core |
| **kubernetes-mcp-server** | Go tools for Kubernetes (k8s_*) | Yes, core |

**Active model**: `deepseek-r1-distill-qwen-14b` via MaaS (remapped by proxy from `llama-scout-17b`)
**Fallback model**: `qwen-2.5-7b-cpu` local via OpenShift AI (vLLM CPU, ~170s/response)

## Access Channels

| Channel | Tool calling | URL |
|---------|:-----------:|-----|
| Console Lightspeed plugin | Yes | `https://console-openshift-console.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| n8n workflows (LiteLLM) | Yes | `https://n8n.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |
| MCP Gateway (38 tools) | Yes | `https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp` |
| RHOAI Dashboard | Yes | `https://rhods-dashboard-redhat-ods-applications.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` |

---

## MCP Servers

### openshift-mcp-server (Quarkus · 19 tools · prefix `ocp_`)
- Internal URL: `http://openshift-mcp-server.openshift-lightspeed.svc.cluster.local:8080/mcp`
- Permissions: `cluster-admin`

### kubernetes-mcp-server (Go · 19 tools · prefix `k8s_`)
- Internal URL: `http://kubernetes-mcp-server.openshift-lightspeed.svc.cluster.local:8085/mcp`
- Permissions: `cluster-admin`

### MCP Gateway (Kuadrant · 38 federated tools)
- Internal URL: `http://mcp-gateway.mcp-system.svc.cluster.local:8080/mcp`
- External URL: `https://mcp-gateway.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/mcp`
- Aggregates both servers with `ocp_` and `k8s_` prefixes

---

## Complete Tool Reference (38)

### kubernetes-mcp-server — Read Operations

| Tool | Description |
|------|-------------|
| `pods_list` | List all pods in the cluster (all namespaces) |
| `pods_list_in_namespace` | List pods in a specific namespace |
| `pods_get` | Get pod details by name |
| `pods_log` | Get pod logs (with tail and container) |
| `pods_top` | CPU/memory usage of pods (metrics-server) |
| `nodes_top` | CPU/memory usage of nodes |
| `nodes_log` | Logs from a node (kubelet, kube-proxy, journals) |
| `nodes_stats_summary` | Detailed node statistics via kubelet Summary API |
| `events_list` | K8s events (warnings, errors, state changes) |
| `namespaces_list` | List all namespaces |
| `projects_list` | List all OpenShift Projects |
| `resources_list` | List resources by type (deployments, services, PVCs, CRDs, etc.) |
| `resources_get` | Get a specific resource by apiVersion/kind/name |

### kubernetes-mcp-server — Write Operations

| Tool | Description |
|------|-------------|
| `resources_create_or_update` | Create or update a resource with YAML |
| `resources_delete` | Delete a resource by apiVersion/kind/name |
| `resources_scale` | Scale replicas of a Deployment/StatefulSet/ReplicaSet |
| `pods_delete` | Delete a pod (force restart) |
| `pods_exec` | Execute a command inside a pod |
| `pods_run` | Create an ephemeral pod with an image |

### openshift-mcp-server — Observability

| Tool | Description |
|------|-------------|
| `checkClusterHealth` | Overall cluster status (nodes, pods, control plane) |
| `checkNodeConditions` | Node conditions (disk/memory/PID pressure, NotReady) |
| `detectResourceIssues` | Detect pods/nodes with high CPU/memory or excessive restarts |
| `getPerformanceMetrics` | Performance metrics by namespace (kubectl top) |
| `monitorDeployments` | Rollout status and replicas of deployments |
| `analyzePodDisruptions` | Analyze disruptions: evictions, OOM kills, restarts |
| `checkKubeletStatus` | Kubelet status and error logs on nodes |
| `checkCrioStatus` | CRI-O runtime status and recent logs |
| `analyzeJournalctlPodErrors` | Analyze journalctl logs for pod and system errors |

### openshift-mcp-server — Provisioning

| Tool | Description |
|------|-------------|
| `createDeployment` | Create a Deployment with image, replicas, resources, ports |
| `createService` | Create a Service (ClusterIP/NodePort/LoadBalancer) |
| `createHpa` | Create HorizontalPodAutoscaler with CPU/memory targets |
| `createNetworkPolicy` | Create NetworkPolicy (deny-all, allow-same-namespace, custom) |
| `deployDatabase` | Deploy ephemeral DB (postgresql, mysql, mongodb, redis) |

### openshift-mcp-server — Benchmarks

| Tool | Description |
|------|-------------|
| `runCpuStressTest` | CPU/memory stress test with stress-ng |
| `runStorageBenchmark` | Storage benchmark with FIO |
| `runNetworkTest` | Network test with iperf3 (throughput, latency, packet loss) |
| `runDatabaseBenchmark` | DB benchmark with pgbench/sysbench |
| `runKubeBurner` | Cluster density test with kube-burner |

---

## Testing with MCP Gateway (curl)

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

## n8n Workflows (17)

| # | Workflow | MCP Tool | Server |
|---|----------|----------|--------|
| 1 | Pod Status (Agent) | `pods_list_in_namespace` | kubernetes-mcp |
| 2 | Pod Status (Granite) | `pods_list_in_namespace` | kubernetes-mcp |
| 3 | Deployment Rollout Status | `monitorDeployments` | openshift-mcp |
| 4 | Resource Quota Monitor | `resources_list` | kubernetes-mcp |
| 5 | Helm Releases Audit | `helm_list` | kubernetes-mcp |
| 6 | Route TLS Expiry | `resources_list` (routes) | kubernetes-mcp |
| 7 | Event Anomaly Detector | `events_list` | kubernetes-mcp |
| 8 | Cluster Test Suite | Multi-tool (7 tools) | both |
| 9 | Cluster Revert | `resources_delete` | kubernetes-mcp |
| 10 | Health Dashboard | Multi-tool (4 tools) | both |
| 11 | Resource Provisioner | `createDeployment` + `deployDatabase` | openshift-mcp |
| 12 | Node Capacity Monitor | `nodes_top` | kubernetes-mcp |
| 13 | Pod Resource Usage (Top) | `pods_top` | kubernetes-mcp |
| 14 | Namespace Inventory | `projects_list` | kubernetes-mcp |
| 15 | PVC Storage Monitor | `resources_list` (PVCs) | kubernetes-mcp |
| 16 | Operator Health Check | `resources_list` (Subscriptions) | kubernetes-mcp |
| 17 | MCP Gateway Status | Multi-tool (3 tools) | kubernetes-mcp |

All follow: **Manual Trigger → Set Parameters → MCP Call → AI Analysis (LiteLLM) → Email Report (Mailpit)**
