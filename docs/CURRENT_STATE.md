# Current State

This document describes the current architecture and implementation of the kargo-pipeline Helm chart.

## Historical Context

This chart was originally created approximately 1.5 years ago, before Kargo introduced the `PromotionTask` Custom Resource Definition. At that time, promotion steps had to be defined inline within each Stage's `promotionTemplate`. The chart was designed around a specific use case: promoting container images through environments using Helm values files and ArgoCD.

As a result, the current implementation has a hardcoded promotion workflow that cannot be customized without modifying the chart templates directly.

## Architecture Overview

The chart uses a **service-centric** data model where each service definition contains both its artifact sources (Warehouses) and deployment targets (Stages).

```mermaid
flowchart TB
    subgraph values [values.yaml]
        SVC[services map]
        SVC -->|per service| IMG[sourceImages]
        SVC -->|per service| STG[stages]
    end
    
    subgraph templates [Rendered Resources]
        PRJ[Project]
        SVC --> PRJ
        
        IMG --> WH[Warehouse per service]
        STG --> ST[Stage per service-stage]
        
        ST -->|hardcoded| PROMO[Promotion Template]
    end
    
    subgraph promo_steps [Hardcoded Steps]
        PROMO --> GC[git-clone]
        GC --> CP[copy]
        CP --> HU[helm-update-image]
        HU --> CM[git-commit]
        CM --> GP[git-push]
        GP --> AU[argocd-update]
    end

    style SVC fill:#374151,stroke:#6b7280,color:#fff
    style IMG fill:#374151,stroke:#6b7280,color:#fff
    style STG fill:#374151,stroke:#6b7280,color:#fff
    style PRJ fill:#374151,stroke:#6b7280,color:#fff
    style WH fill:#1e40af,stroke:#60a5fa,color:#fff
    style ST fill:#065f46,stroke:#34d399,color:#fff
    style PROMO fill:#7c3aed,stroke:#a78bfa,color:#fff
    style GC fill:#7c3aed,stroke:#a78bfa,color:#fff
    style CP fill:#7c3aed,stroke:#a78bfa,color:#fff
    style HU fill:#7c3aed,stroke:#a78bfa,color:#fff
    style CM fill:#7c3aed,stroke:#a78bfa,color:#fff
    style GP fill:#7c3aed,stroke:#a78bfa,color:#fff
    style AU fill:#92400e,stroke:#fbbf24,color:#fff
```

## Template Files

### `templates/project.yaml`

Creates a single Kargo Project resource. The Project name is derived from the Helm release name with a `kargo-` prefix.

**Key behaviors:**
- Automatically generates `promotionPolicies` by iterating over all services and their stages
- Stage names follow the pattern `{serviceName}-{stageName}`
- `autoPromotionEnabled` defaults to `false` if not specified

### `templates/warehouses.yaml`

Creates one Warehouse per service defined in values.

**Key behaviors:**
- Warehouse name follows the pattern `{serviceName}-warehouse`
- Only supports **image subscriptions** (no git or chart subscriptions)
- Supports `imageSelectionStrategy` and `tagFilter` (via `allowTags`)

### `templates/stages.yaml`

Creates Stages for each service-stage combination with a **hardcoded 6-step promotion template**.

**The hardcoded promotion workflow:**

1. **git-clone** - Clones the main branch and creates/checks out a stage-specific branch (`stage/{serviceName}-{stageName}`)
2. **copy** - Copies values files from the main branch to the stage branch
3. **helm-update-image** - Updates image tags in the Helm values file
4. **git-commit** - Commits the changes
5. **git-push** - Pushes the stage branch
6. **argocd-update** - Triggers ArgoCD to sync from the new commit

**Key behaviors:**
- Supports `direct` source (from Warehouse) or upstream stages
- References `analysisTemplates` for verification (but doesn't create them)
- Each stage gets its own orphan branch in the git repository

### `templates/_helpers.tpl`

Defines naming conventions and labels:

- `kargo-pipeline.name` - Project name with `kargo-` prefix
- `kargo-pipeline.labels` - Standard Helm labels plus optional owner
- `kargo-pipeline.selectorLabels` - App name and part-of labels

## Values Schema

```yaml
# Optional owner label
owner: string

# Override the release name for naming conventions  
nameOverride: string

# Service definitions (the core data structure)
services:
  <serviceName>:
    # Required: Git repository for the application
    gitRepoURL: string
    
    # Image sources for this service
    sourceImages:
      - imageURL: string          # Required: container registry URL
        imageSelectionStrategy: string  # Default: NewestBuild
        tagFilter: string         # Optional: regex for tag filtering
        valuesFilePath: string    # Path to values directory
        imageValueFile: string    # YAML file containing image reference
        versionKeys:              # Helm value keys to update
          - string
    
    # Stage definitions for this service
    stages:
      <stageName>:
        autoPromotionEnabled: boolean  # Default: false
        sources:                       # "direct" or list of upstream stages
          - string
        argoCDAppName: string          # Required: ArgoCD Application name
        analysisTemplates:             # Optional: verification templates
          - string
```

## Current Limitations

| Limitation | Description |
|------------|-------------|
| **Image-only subscriptions** | Warehouses can only watch container registries, not git repositories or Helm chart repositories |
| **Hardcoded promotion steps** | The 6-step workflow cannot be customized without forking the chart |
| **No PromotionTask support** | Cannot define reusable promotion step sequences |
| **ArgoCD-only deployment** | The promotion workflow assumes ArgoCD as the deployment mechanism |
| **Helm-only configuration** | Updates are made to Helm values files specifically |
| **Single branch strategy** | Always uses orphan stage branches, no PR-based workflows |
| **No CI integration** | Cannot trigger or wait for CI pipelines during promotion |

## Example Usage

```yaml
services:
  nginx:
    gitRepoURL: https://github.com/my-org/nginx-app.git
    sourceImages:
      - imageURL: docker.io/library/nginx
        imageSelectionStrategy: NewestBuild
        valuesFilePath: deploy/values
        imageValueFile: version.yaml
        versionKeys:
          - image.tag

    stages:
      dev:
        autoPromotionEnabled: true
        sources:
          - direct
        argoCDAppName: nginx-dev
        analysisTemplates: []
        
      prod:
        autoPromotionEnabled: false
        sources:
          - dev
        argoCDAppName: nginx-prod
        analysisTemplates:
          - smoke-test
```

This configuration creates:
- 1 Project (`kargo-{releaseName}`)
- 1 Warehouse (`nginx-warehouse`)
- 2 Stages (`nginx-dev`, `nginx-prod`)

Each Stage has the same hardcoded promotion template that updates the Helm values and syncs ArgoCD.

---

## See Also

- [Promotions](PROMOTIONS.md) — Details on promotion steps and the PromotionTask model
- [Future Considerations](FUTURE_CONSIDERATIONS.md) — Ideas for a modular rewrite
