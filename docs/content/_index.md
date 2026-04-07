---
title: "Security Microservice with Connectivity Link using OpenID Connect (OIDC)"
description: "Zero Trust Architecture: Automate the installation with OpenShift GitOps of Connectivity Link, Service Mesh 3, Red Hat Build of Keycloak, and a full-stack application secured with Authorino (OIDC) and rate limiting on OpenShift 4.20+"
---

<div align="center">
<img src="https://img.shields.io/badge/redhat-CC0000?style=for-the-badge&logo=redhat&logoColor=white" alt="Redhat" style="margin: 0 0.25rem;">
<img src="https://img.shields.io/badge/openshift-%23121011.svg?style=for-the-badge&logo=redhat&logoColor=dark" alt="OpenShift" style="margin: 0 0.25rem;">
<img src="https://img.shields.io/badge/argocd-0077B5?style=for-the-badge&logo=argo" alt="ArgoCD" style="margin: 0 0.25rem;">
<img src="https://img.shields.io/badge/helm-0db7ed?style=for-the-badge&logo=helm&logoColor=white" alt="Helm" style="margin: 0 0.25rem;">
<a href="https://gitlab.com/maximilianoPizarro/connectivity-link"><img src="https://img.shields.io/badge/gitlab-%23121011.svg?style=for-the-badge&logo=gitlab&logoColor=white" alt="GitLab" style="margin: 0 0.25rem;" /></a>
<a href="https://www.linkedin.com/in/maximiliano-gregorio-pizarro-consultor-it"><img src="https://img.shields.io/badge/LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white" alt="LinkedIn" style="margin: 0 0.25rem;" /></a>
</div>

<div align="center" style="margin: 2rem 0;">
  <iframe width="900" height="506" src="https://www.youtube.com/embed/YXOaY-pXajE" title="YouTube video player" frameborder="0" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen style="max-width: 100%; border-radius: 4px; display: block; margin: 0 auto;"></iframe>
</div>
<div align="center" style="margin-top: 1rem; margin-bottom: 2rem;">
  <p style="font-size: 0.875rem; color: #888; font-style: italic; margin: 0;">Developed and written by Maximiliano Pizarro - Specialist Solution Architect at Red Hat LATAM</p>
</div>

## Quick Start Recommendation

**For the best experience, we recommend forking this repository to your own GitLab organization or user account.** This allows you to:
- Customize configurations without affecting the original repository
- Set up your own GitOps workflows with ArgoCD pointing to your fork
- Modify cluster-specific settings (like domain names) in your own repository
- Maintain your own version control and deployment pipeline

{{< img src="images/rhcl-overview.png" width="900" alt="RHCL Overview" >}}

After forking, update the repository references in `applicationset-instance.yaml` to point to your fork.

## TL;DR

- **Requirements**: OpenShift 4.20+, **Python 3.11+**, **OpenShift CLI (`oc`)**, **Ansible Core**, cluster-admin privileges
- **Installation Method**: Automated via `install.sh` (updates cluster domain in all manifests, then runs Ansible playbook)
- **Quick Start**: Run `./install.sh` to install GitOps operator and deploy all applications (or run `ansible-playbook install-gitops.yaml` after updating domain references)
- **Manual Alternative**: Install OpenShift GitOps operator, update cluster domain in manifests, then `oc apply -f applicationset-instance.yaml`
- **Outcome**: ArgoCD manages all components; Connectivity Link via **dynamic console plugin** (Administration → spec.plugins); OIDC client secret obtained from Keycloak by the playbook

## Overview

{{< img src="images/openshift-operator.png" width="900" alt="OpenShift Operator" >}}

This repository contains a comprehensive demo of **Connectivity Link** using a GitOps workflow. It demonstrates how applications and infrastructure are declared as Kubernetes/Helm manifests and managed with ArgoCD (OpenShift GitOps). The demo includes:

- **Service Mesh**: Istio-based service mesh for traffic management and security
- **API Gateway**: Kubernetes Gateway API implementation with Istio
- **Authentication**: Keycloak for identity and access management
- **Authorization**: Kuadrant/Authorino for OIDC-based API protection via OIDCPolicy
- **Application Stack**: NeuralBank demo application (frontend, backend, database)
- **Developer Hub**: Red Hat Developer Hub (Backstage) integration
- **Automated Installation**: Ansible playbook for complete infrastructure provisioning

### Key Components

- **Connectivity Link**: A set of configurations and examples demonstrating connectivity between components (services, gateways, and authentication) within an OpenShift cluster in a GitOps context
- **OpenShift GitOps (ArgoCD)**: Used as the GitOps controller to reconcile the declared state in this repository with the cluster
- **Service Mesh Operator**: Manages the Istio service mesh control plane and data plane
- **RHCL Operator**: Red Hat Connectivity Link operator for managing connectivity policies and OIDC authentication
- **Ansible Automation**: Automated installation playbook that ensures proper operator installation order and verification

### Architecture Overview

The architecture follows a **consolidated ApplicationSet approach** where all infrastructure components, operators, and applications are managed through a single `applicationset-instance.yaml` file. This simplifies deployment and ensures proper installation order through `sync_wave` annotations.

**Installation Order (by sync_wave):**
1. **Wave 0**: OpenShift GitOps operator installation
2. **Wave 1**: Namespaces creation
3. **Wave 2**: Operators (rhbk-operator, RBAC configurations)
4. **Wave 3**: Infrastructure components (Service Mesh, RHCL Operator, Developer Hub)
5. **Wave 4-7**: Applications (NeuralBank Stack, LiteMaaS, etc.)

## Important Requirements

- **OpenShift version**: **4.20+** (this demo and manifests are validated against this version)
- **Python**: **3.11+** (required for Ansible Core and collection dependencies)
- **OpenShift CLI (`oc`)**: Installed and logged in to the target cluster (`oc version`, `oc whoami`)
- **Ansible**: **Ansible Core** plus collections `kubernetes.core` and `community.kubernetes` (see [README-INSTALL.md](https://gitlab.com/maximilianoPizarro/connectivity-link/blob/main/README-INSTALL.md))
- **Permissions**: **cluster-admin** privileges are required to install the GitOps operator, create namespaces, and let ArgoCD manage cluster resources

## Configuration: Pre-configure DNS with ApplicationSets

**Important**: This repository contains demo cluster domain references (`apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com`) that must be updated to match your OpenShift cluster's base domain before deployment.

Instead of manually updating cluster domain references, you can pre-configure the DNS hostnames directly in the ApplicationSet definitions. This approach uses **Kustomize patches** and **Helm parameters** to dynamically inject your cluster domain values at deployment time.

### Automatic Domain Update

We provide a bash script to automatically replace all cluster domain references:

```bash
chmod +x update-cluster-domain.sh
./update-cluster-domain.sh <your-cluster-base-domain>
```

**Example:**
```bash
./update-cluster-domain.sh apps.your-cluster.example.com
```

The script will:
- Find all YAML files containing the demo cluster domain
- Replace them with your cluster's base domain
- Show a summary of updated files

### Manual Domain Update

If you prefer to update manually, search and replace `apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com` with your cluster's base domain in the following locations:

- `neuralbank-stack/values.yaml` - Keycloak and application URLs
- `rhcl-operator/` - OIDC policies and route configurations
- `servicemeshoperator3/` - Gateway route hostnames
- `rhbk/` - Keycloak hostname and redirect URIs

### Finding Your Cluster Domain

First, find your OpenShift cluster's base domain:

```bash
oc get ingress.config/cluster -o jsonpath='{.spec.domain}'
```

Or check your cluster's console URL - it typically follows the pattern: `console-openshift-console.apps.<your-cluster-domain>`

### Option 1: ApplicationSet with Kustomize Patches (Recommended)

This approach uses **Kustomize patches** to update DNS hostnames in Keycloak, Routes, and OIDC policies. Update the **`keycloak_host`** and **`app_host`** values in the generator elements:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: connectivity-infra-plain
  namespace: openshift-gitops
spec:
  goTemplate: true
  generators:
    - list:
        elements:
          - name: namespaces
            namespace: openshift-gitops
            path: namespaces
            sync_wave: "1"
          - name: operators
            namespace: openshift-gitops
            path: operators
            sync_wave: "2"
          - name: developer-hub
            namespace: developer-hub
            path: developer-hub
            sync_wave: "2"
          - name: servicemeshoperator3
            namespace: openshift-operators
            path: servicemeshoperator3
            sync_wave: "3"
          - name: rhcl-operator
            namespace: openshift-operators
            path: rhcl-operator
            sync_wave: "3"
  template:
    metadata:
      name: '{{.name}}'
    spec:
      project: default
      source:
        repoURL: 'https://gitlab.com/maximilianoPizarro/connectivity-link.git'
        targetRevision: main
        path: '{{.path}}'
      destination:
        server: 'https://kubernetes.default.svc'
        namespace: '{{.namespace}}'
      syncPolicy:
        automated:
          selfHeal: true
          prune: true
        syncOptions:
          - CreateNamespace=true
```

**Key Configuration Points:**
- **`keycloak_host`**: Update this value with your Keycloak hostname (e.g., `rhbk.apps.<your-cluster-domain>`)
- **`app_host`**: Update this value with your application hostname (e.g., `neuralbank.apps.<your-cluster-domain>`)
- The Kustomize patches automatically update all DNS references in Keycloak, Routes, and OIDC policies

### Option 2: ApplicationSet with Helm Parameters

For Helm-based deployments, use **Helm parameters** to inject DNS values:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: connectivity-apps-helm-internal
  namespace: openshift-gitops
spec:
  goTemplate: true
  generators:
    - list:
        elements:
          - name: neuralbank-stack
            namespace: neuralbank-stack
            path: neuralbank-stack
            sync_wave: "5"
            keycloak_host: rhbk.apps.<your-cluster-domain>
            app_host: neuralbank.apps.<your-cluster-domain>
  template:
    metadata:
      name: '{{.name}}'
    spec:
      project: default
      source:
        repoURL: 'https://gitlab.com/maximilianoPizarro/connectivity-link.git'
        targetRevision: main
        path: '{{.path}}'
        helm:
          parameters:
            - name: "keycloak.issuerUrl"
              value: "https://{{.keycloak_host}}/realms/neuralbank"
            - name: "keycloak.redirectUri"
              value: "https://{{.app_host}}/auth/callback"
      destination:
        server: 'https://kubernetes.default.svc'
        namespace: '{{.namespace}}'
      syncPolicy:
        automated:
          selfHeal: true
          prune: true
        syncOptions:
          - CreateNamespace=true
```

### Benefits of Pre-configuring DNS

- **No manual file editing**: DNS values are configured once in the ApplicationSet
- **GitOps-friendly**: All configuration is version-controlled in the ApplicationSet manifests
- **Dynamic updates**: Change DNS values by updating the ApplicationSet and ArgoCD will sync automatically
- **Environment-specific**: Use different ApplicationSets for different environments (dev, staging, prod)

## Getting Started

### Automated Installation (Recommended)

Use the **`install.sh`** script: it updates all cluster domain references and then runs the Ansible playbook.

**Prerequisites:** Python 3.11+, OpenShift CLI (`oc`), Ansible Core and collections (see [README-INSTALL.md](https://gitlab.com/maximilianoPizarro/connectivity-link/blob/main/README-INSTALL.md)).

**Run the installation:**
```bash
chmod +x install.sh
./install.sh
```

**What `install.sh` does:** Pre-flight checks → detects cluster domain → updates domain in `applicationset-instance.yaml`, `rhbk/keycloak.yaml`, `rhbk/keycloak-neuralbank-realm.yaml`, `neuralbank-stack/values.yaml`, `rhcl-operator/oidc-policy.yaml`, `servicemeshoperator3/gateway-route.yaml` → runs `install-gitops.yaml`.

**What the playbook does:** Skips GitOps install if already available → Installs OpenShift GitOps (channel only, no version pin; Automatic) → Applies ApplicationSet → Enables **dynamic console plugins** via `spec.plugins` → Obtains OIDC client secret from Keycloak (realm `neuralbank`, client `neuralbank`) and updates values/oidc-policy and patches OIDCPolicy → Fixes operator configs (rhbk-operator, devspaces).

### Manual Installation (Alternative)

If you prefer to install manually:

### Step 1: Install OpenShift GitOps Operator

{{< img src="images/gitops.png" width="900" alt="OpenShift GitOps" >}}

Install the OpenShift GitOps Operator (via OperatorHub in the OpenShift console or via OLM). This is the only manual step required before applying the manifests in this demo.

- **Console method**: Operators → OperatorHub → search for "OpenShift GitOps" → Install
- **CLI alternative**: Use `oc` to install the operator with OLM if you have an appropriate catalog/package available

### Step 2: Configure DNS in ApplicationSets (Required)

Before proceeding, **pre-configure your cluster domain** in the ApplicationSet definitions as described in the [Configuration](#configuration-pre-configure-dns-with-applicationsets) section above. Update the **`keycloak_host`** and **`app_host`** values in the ApplicationSet generators to match your OpenShift cluster domain.

### Step 3: Create ApplicationSet Instance

Create the ApplicationSet / ArgoCD instance using the top-level manifest:

```bash
oc apply -f applicationset-instance.yaml
```

{{< img src="images/openshift-gitops.png" width="900" alt="OpenShift GitOps Dashboard" >}}

### Step 4: Keycloak and OIDC (Automated or Manual)

If you use **`install.sh`** and the playbook, the realm `neuralbank` includes the client **`neuralbank`** (confidential). The playbook **obtains the client secret** from Keycloak and updates `values.yaml`, `oidc-policy.yaml`, and patches the OIDCPolicy. Commit and push the updated files so ArgoCD syncs.

**If installing manually**, configure the client in the Keycloak console after the realm is imported:

1. **Navigate to Clients** → Select your client (e.g., `neuralbank`)
2. **Enable Client Authentication:** Set **Client authentication** to **ON** (confidential client)
3. **Enable Direct Access Grants**
4. **Configure PKCE:** Set **Proof Key for Code Exchange Code Challenge Method** to **S256**
5. Go to the **Credentials** tab → Copy the **Client secret** → Update `clientSecret` in `rhcl-operator/oidc-policy.yaml`

### Step 5: Create OpenShift Route for Gateway (Manual)

The Gateway API Gateway resource needs an OpenShift Route to expose it externally.

```bash
oc create route edge neuralbank-external-route \
  --service=neuralbank-gateway-istio \
  --hostname=neuralbank.apps.<your-cluster-domain> \
  --port=http \
  --namespace=istio-system
```

## Repository Structure

### Top-Level Files

- [`applicationset-instance.yaml`](https://gitlab.com/maximilianoPizarro/connectivity-link/-/blob/main/applicationset-instance.yaml) — ArgoCD ApplicationSet manifest
- [`update-cluster-domain.sh`](https://gitlab.com/maximilianoPizarro/connectivity-link/-/blob/main/update-cluster-domain.sh) — Bash script to update cluster domain references

### Developer Hub (`developer-hub/`)

Red Hat Developer Hub (Backstage) configuration and manifests: app-config, dynamic plugins, RBAC policies, secrets.

### NeuralBank Stack (`neuralbank-stack/`)

Helm chart for the NeuralBank demo application (frontend, backend, database, proxy): Chart.yaml, values.yaml, and Kubernetes manifest templates.

### Operators (`operators/`)

Helm charts for operators: rhbk, RHCL, RHDH, Service Mesh subscriptions.

### Red Hat Build of Keycloak (`rhbk/`)

Keycloak configuration: operator CR, realm import, database credentials, PostgreSQL deployment.

### RHCL Operator (`rhcl-operator/`)

Connectivity Link configurations: Kuadrant CR, OIDCPolicy, HTTPRoute resources, AuthPolicy for OIDC authentication.

### Service Mesh Operator 3 (`servicemeshoperator3/`)

Service Mesh (Istio) configurations: control plane, CNI, Kubernetes Gateway API Gateway resource.

### Namespaces (`namespaces/`)

Kubernetes namespace definitions for the demo.

## Architecture Diagrams

### System Architecture

{{< img src="images/system-architecture.png" width="900" alt="System architecture diagram" >}}

*Source: `docs/diagrams/system-architecture.mmd`. Regenerate PNG with `./docs/generate-diagrams.sh`.*

### OIDC Authentication Flow

{{< img src="images/oidc-auth-flow.png" width="900" alt="OIDC authentication flow sequence diagram" >}}

*Source: `docs/diagrams/oidc-auth-flow.mmd`. Regenerate PNG with `./docs/generate-diagrams.sh`.*

### Installation Flow

{{< img src="images/installation-flow.png" width="900" alt="Installation flow diagram" >}}

*Source: `docs/diagrams/installation-flow.mmd`. Regenerate PNG with `./docs/generate-diagrams.sh`.*

### The Application Solution without Auth

{{< img src="images/rhcl.png" width="900" alt="Application without Auth" >}}

### The Application Solution with Auth powered by Red Hat Build of Keycloak & Authorino

{{< img src="images/rhcl-policy-topogy.png" width="900" alt="Application with Auth" >}}

## Benefits of Cloud Native Integration with Kuadrant

Integrating with a **cloud native strategy** and the **Kuadrant project** brings significant advantages to modern application deployment and security. The simplicity of this approach is remarkable: by adding just a few manifest files with the appropriate configuration, you can transform your application's security posture. **GitOps** plays a crucial role in orchestrating these changes in a clean environment within seconds, enabling a true **Zero Trust** architecture implementation.

The power of this solution lies in its declarative nature—you define the desired state through Kubernetes manifests, and the GitOps workflow ensures that state is achieved and maintained automatically. This approach eliminates manual configuration errors, provides complete audit trails through Git history, and enables rapid deployment across multiple environments with consistency.

---

## Share This Content

<div align="center" style="margin: 2rem 0;">
  <a href="https://www.linkedin.com/sharing/share-offsite/?url=https://maximilianopizarro.gitlab.io/connectivity-link/" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/Share%20on-LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white" alt="Share on LinkedIn" style="margin: 0.25rem;">
  </a>
  <a href="https://twitter.com/intent/tweet?url=https://maximilianopizarro.gitlab.io/connectivity-link/&text=Security%20Microservice%20with%20Connectivity%20Link%20using%20OpenID%20Connect%20%28OIDC%29" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/Share%20on-Twitter-1DA1F2?style=for-the-badge&logo=twitter&logoColor=white" alt="Share on Twitter" style="margin: 0.25rem;">
  </a>
  <a href="https://www.facebook.com/sharer/sharer.php?u=https://maximilianopizarro.gitlab.io/connectivity-link/" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/Share%20on-Facebook-1877F2?style=for-the-badge&logo=facebook&logoColor=white" alt="Share on Facebook" style="margin: 0.25rem;">
  </a>
  <a href="https://api.whatsapp.com/send?text=Security%20Microservice%20with%20Connectivity%20Link%20-%20https://maximilianopizarro.gitlab.io/connectivity-link/" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/Share%20on-WhatsApp-25D366?style=for-the-badge&logo=whatsapp&logoColor=white" alt="Share on WhatsApp" style="margin: 0.25rem;">
  </a>
  <a href="mailto:?subject=Security%20Microservice%20with%20Connectivity%20Link&body=Check%20out%20this%20great%20resource%3A%20https://maximilianopizarro.gitlab.io/connectivity-link/" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/Share%20via-Email-D14836?style=for-the-badge&logo=gmail&logoColor=white" alt="Share via Email" style="margin: 0.25rem;">
  </a>
</div>

<div align="center" style="margin-top: 1.5rem;">
  <p style="font-size: 0.9rem; color: #888; margin-bottom: 1rem;">Connect with the author:</p>
  <a href="https://www.linkedin.com/in/maximiliano-gregorio-pizarro-consultor-it" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/LinkedIn-Maximiliano%20Pizarro-0077B5?style=for-the-badge&logo=linkedin&logoColor=white" alt="LinkedIn Profile" style="margin: 0.25rem;">
  </a>
  <a href="https://gitlab.com/maximilianoPizarro/connectivity-link" target="_blank" rel="noopener noreferrer" style="display: inline-block; margin: 0 0.5rem; text-decoration: none;">
    <img src="https://img.shields.io/badge/GitLab-Repository-181717?style=for-the-badge&logo=gitlab&logoColor=white" alt="GitLab Repository" style="margin: 0.25rem;">
  </a>
</div>
