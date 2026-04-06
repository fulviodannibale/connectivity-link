# OpenShift Lightspeed + MCP Server — Prompts de Prueba

## Contexto: ¿Cómo funcionan las tools?

OpenShift Lightspeed v1.0.10 descubre las tools de los MCP Servers, las envía como
`tools=[]` en la API OpenAI, y ejecuta un **loop agéntico** (máx. 10 rounds) donde:

1. El modelo retorna `tool_calls` estructurados
2. OLS ejecuta las tools vía MCP
3. OLS envía los resultados de vuelta al modelo
4. El modelo genera la respuesta final con datos reales

**Problema resuelto**: OLS envía `tool_choice=None` por defecto, lo que causa que
algunos modelos ignoren las tools. Se desplegó un **tool-choice-proxy** entre OLS
y LiteLLM que inyecta `tool_choice=auto` cuando hay tools en el request (los health
checks sin tools pasan sin modificación). El `querySystemPrompt` en OLSConfig instruye
explícitamente al modelo a llamar tools para consultas sobre recursos live del clúster,
priorizándolas sobre la documentación RAG.

**Nota**: Para mejores resultados, usar prompts que pidan **recursos específicos**
(pods, deployments, services, nodes, etc.) con un namespace explícito. Ejemplo:
"list all pods in openshift-lightspeed" invoca `pods_list` correctamente.
Queries vagos como "cluster health" pueden caer en RAG en vez de tools.

| Capa | Tool calling real | Cómo usarlo |
|------|:-----------------:|-------------|
| OpenShift Console → Lightspeed plugin | ✅ Sí | Chat en el ícono `?` del Console |
| API `/v1/streaming_query` (vía proxy) | ✅ Sí | `curl` con `media_type: application/json` |
| n8n workflows (LiteLLM directo) | ✅ Sí | Ejecutar workflows en n8n |

**Modelo activo**: `llama-scout-17b` vía `https://litellm-prod.apps.maas.redhatworkshops.io/v1`

**Arquitectura**: `OLS → tool-choice-proxy:4001 → LiteLLM:4000 → MaaS`

---

## MCP Servers disponibles

### openshift-mcp-server (Quarkus · puerto 8080)
URL interna: `http://openshift-mcp-server.openshift-lightspeed.svc.cluster.local:8080/mcp`

### kubernetes-mcp-server (K8s MCP · puerto 8085)
URL interna: `http://kubernetes-mcp-server.openshift-lightspeed.svc.cluster.local:8085/mcp`

---

## 20+ Prompts por tool

### 🔍 Observabilidad y Salud del Clúster

#### 1. `checkClusterHealth` — Estado general del clúster
```
Check the overall health of the cluster and show me detailed information about any issues found.
```

#### 2. `checkNodeConditions` — Condiciones de los nodos
```
Check all node conditions in the cluster. Are there any nodes with memory pressure, disk pressure, or not ready?
```

#### 3. `detectResourceIssues` — Detección de recursos al límite
```
Detect resource issues in the cluster using CPU threshold 80%, memory threshold 85%, and restart threshold 5. Report any pods that are problematic.
```

#### 4. `getPerformanceMetrics` — Métricas de rendimiento por namespace
```
Get performance metrics for the openshift-lightspeed namespace. Show me CPU and memory usage.
```

#### 5. `analyzePodDisruptions` — Análisis de disrupciones de pods
```
Analyze pod disruptions in namespace openshift-lightspeed for the last 24 hours. Were there any unexpected restarts?
```

#### 6. `nodes_top` — Top de uso de recursos en nodos (K8s MCP)
```
Show me the current CPU and memory usage for all nodes in the cluster. Which node is under the most load?
```

---

### 📦 Deployments y Workloads

#### 7. `monitorDeployments` — Monitor de deployments
```
Monitor all deployments in the openshift-lightspeed namespace. Show their rollout status and how many pods are ready.
```

#### 8. `monitorDeployments` — Deploy específico fuera de namespace
```
Check the deployment status of all pods in the n8n-test namespace. Are all deployments healthy?
```

#### 9. `pods_list_in_namespace` — Listar pods (K8s MCP)
```
List all pods in the openshift-lightspeed namespace. Show their status and which node they are running on.
```

#### 10. `pods_list_in_namespace` — Pods con problemas
```
List all pods in namespace n8n-test. Identify any pods that are not in Running or Completed state.
```

---

### 🌐 Networking y Rutas

#### 11. `getOpenShiftRoutes` — Rutas OpenShift
```
List all OpenShift routes in the openshift-lightspeed namespace. Show their hostnames, TLS configuration, and which service they point to.
```

#### 12. `getNetworkPolicies` — Políticas de red
```
Get all network policies in the openshift-lightspeed namespace. Explain what traffic is allowed or blocked.
```

#### 13. `getOpenShiftRoutes` — Verificar TLS
```
Show me all routes in openshift-lightspeed. Which ones have TLS edge termination configured and which ones are plain HTTP?
```

---

### 📊 Recursos y Cuotas

#### 14. `getResourceQuotas` — Cuotas de recursos
```
Get the resource quotas for the openshift-lightspeed namespace. How close are we to reaching the CPU and memory limits?
```

#### 15. `getHelmReleases` — Releases de Helm
```
List all Helm releases deployed in the cluster. Show their version, status, and namespace.
```

#### 16. `namespaces_list` — Listado de namespaces (K8s MCP)
```
List all namespaces in the cluster. Which ones were created by ArgoCD and which ones are system namespaces?
```

---

### ⚡ Eventos y Diagnóstico

#### 17. `events_list` — Eventos del namespace (K8s MCP)
```
List all events in the openshift-lightspeed namespace. Are there any Warning events related to image pull failures or OOM kills?
```

#### 18. `events_list` — Eventos de error recientes
```
Show me Warning and Error events in namespace n8n-test from the last few minutes. What went wrong?
```

---

### 🏗️ Provisionamiento de Recursos

#### 19. `createDeployment` — Crear deployment de prueba
```
Create a new deployment called httpd-test in namespace n8n-test using image image-registry.openshift-image-registry.svc:5000/openshift/httpd:latest with 2 replicas.
```

#### 20. `createService` — Crear servicio
```
Create a ClusterIP service called httpd-test-svc in namespace n8n-test that exposes port 80 targeting port 8080.
```

#### 21. `createHpa` — Crear autoscaler
```
Create a HorizontalPodAutoscaler for deployment httpd-test in namespace n8n-test. Set minimum replicas to 1, maximum to 5, and scale when CPU exceeds 70%.
```

#### 22. `createNetworkPolicy` — Crear política de red
```
Create a NetworkPolicy in namespace n8n-test that only allows ingress traffic from pods with the label app=n8n.
```

#### 23. `deployDatabase` — Deploy de base de datos
```
Deploy a PostgreSQL database called test-db in namespace n8n-test for testing purposes.
```

---

### 🧹 Limpieza de Recursos

#### 24. `resources_delete` — Eliminar recursos (K8s MCP)
```
Delete the deployment called httpd-test in namespace n8n-test. Then verify no pods from that deployment remain running.
```

#### 25. `pods_delete` — Forzar restart de pod (K8s MCP)
```
Delete the pod with name starting with n8n- in the openshift-lightspeed namespace to force a restart. Then check the new pod comes up healthy.
```

---

### 🔬 Benchmarks de Rendimiento (requieren kubectl en el pod MCP)

> **Nota**: Las herramientas de stress test requieren `kubectl` en el pod MCP.
> Actualmente no disponible en el entorno Developer Sandbox.

#### 26. `runCpuStressTest` *(referencia)*
```
Run a CPU stress test of type load for 30 seconds using 2 cores and 256MB of memory. Show the results.
```

#### 27. `runStorageBenchmark` *(referencia)*
```
Run a sequential storage benchmark with block size 4k for 30 seconds on a 1Gi volume.
```

---

### 🔗 Prompts multi-tool (combinan varias tools)

#### 28. Análisis completo de namespace
```
Give me a complete health report for the openshift-lightspeed namespace:
1. List all running pods
2. Check for any Warning events
3. Show resource quota usage
4. List all routes and their TLS status
```

#### 29. Diagnóstico de problema
```
Something seems wrong in namespace openshift-lightspeed. Check node conditions, detect resource issues with default thresholds, and list recent Warning events. Summarize what you find.
```

#### 30. Inventario del clúster
```
Give me a full inventory of the cluster:
1. How many namespaces exist?
2. What Helm releases are deployed?
3. What is the current CPU/memory usage per node?
4. Is the cluster overall healthy?
```

---

## Cómo ejecutar en el OpenShift Console

1. Abrir la URL del Console:
   `https://console-openshift-console.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com`
2. Hacer clic en el ícono `?` (Lightspeed) en la esquina superior derecha
3. Pegar cualquiera de los prompts anteriores
4. El plugin del Console gestiona el loop agéntico: llama la tool, procesa el resultado y responde

## Cómo ejecutar con n8n (tool calling garantizado)

1. Abrir n8n: `https://n8n.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com`
2. Ir al workflow correspondiente (ej: `OpenShift Health Dashboard`)
3. Hacer clic en **Execute Workflow**
4. Ver el reporte por email en Mailpit: `https://n8n-mailpit.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com`

## Verificar la conexión directa con LiteLLM

```bash
curl -sk https://openshift-mcp-server-litellm-openshift-lightspeed.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com/v1/chat/completions \
  -H "Authorization: Bearer sk-openshift-mcp-1234" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "deepseek-r1-distill-qwen-14b",
    "messages": [{"role": "user", "content": "List all pods in openshift-lightspeed"}],
    "tools": [{"type":"function","function":{"name":"pods_list_in_namespace","description":"List pods","parameters":{"type":"object","properties":{"namespace":{"type":"string"}},"required":["namespace"]}}}],
    "tool_choice": "auto",
    "max_tokens": 200
  }' | python3 -m json.tool
```
