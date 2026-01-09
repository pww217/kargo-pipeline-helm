# Promotions

This document explains Kargo's promotion model and how to design a modular, flexible chart architecture that leverages PromotionTasks.

## Kargo Promotion Concepts

Kargo uses three related concepts to define and execute promotions:

```mermaid
flowchart TB
    subgraph design_time [Design Time - User Defines]
        PT[PromotionTask CRD]
        CPT[ClusterPromotionTask CRD]
        STAGE[Stage with promotionTemplate]
        
        PT & CPT -.->|referenced by| STAGE
    end
    
    subgraph runtime [Runtime - Kargo Creates]
        STAGE -->|triggers| PROMO[Promotion CRD]
        PROMO -->|inflates tasks| EXEC[Step Execution]
    end
    
    subgraph steps [Available Steps]
        EXEC --> GIT[Git Operations]
        EXEC --> HELM[Helm Updates]
        EXEC --> ARGO[ArgoCD Sync]
        EXEC --> CI[CI Integration]
        EXEC --> NOTIFY[Notifications]
    end

    style PT fill:#7c3aed,stroke:#a78bfa,color:#fff
    style CPT fill:#7c3aed,stroke:#a78bfa,color:#fff
    style STAGE fill:#065f46,stroke:#34d399,color:#fff
    style PROMO fill:#7c3aed,stroke:#a78bfa,color:#fff
    style EXEC fill:#7c3aed,stroke:#a78bfa,color:#fff
    style GIT fill:#1e40af,stroke:#60a5fa,color:#fff
    style HELM fill:#1e40af,stroke:#60a5fa,color:#fff
    style ARGO fill:#92400e,stroke:#fbbf24,color:#fff
    style CI fill:#92400e,stroke:#fbbf24,color:#fff
    style NOTIFY fill:#92400e,stroke:#fbbf24,color:#fff
```

### PromotionTemplate

A `promotionTemplate` is **part of the Stage spec** (not a separate CRD). It defines what steps run when Freight is promoted to that Stage. This field is likely still in use for legacy compatibility, but the modern and more flexible approach is to reference a `PromotionTask` instead. Using `PromotionTask` enables greater reuse and modularity, and is generally the recommended pattern for making your chart adaptable to different workflows.

```yaml
apiVersion: kargo.akuity.io/v1alpha1
kind: Stage
metadata:
  name: staging
spec:
  promotionTemplate:
    spec:
      steps:
        - uses: git-clone
          config:
            repoURL: https://github.com/my-org/my-app.git
        # ... more steps
```

### PromotionTask / ClusterPromotionTask

These are **standalone CRDs** that define reusable sequences of promotion steps. Think of them as functions you can call from your promotion templates.

- `PromotionTask` - Scoped to a single Project (namespace)
- `ClusterPromotionTask` - Available across all Projects

```yaml
apiVersion: kargo.akuity.io/v1alpha1
kind: PromotionTask
metadata:
  name: helm-argocd-deploy
  namespace: my-project
spec:
  vars:
    - name: repoURL
    - name: appName
  steps:
    - uses: git-clone
      config:
        repoURL: ${{ vars.repoURL }}
    # ... more steps
```

### Promotion

A `Promotion` is a **runtime CRD** created by Kargo (or manually by users) when Freight needs to be promoted to a Stage. You don't template these—Kargo manages them.

When a Promotion is created, Kargo **inflates** any referenced PromotionTasks by substituting their steps inline with variables resolved.

### How Inflation Works

```
Stage.promotionTemplate          →    Promotion (inflated)
─────────────────────                 ────────────────────
steps:                                steps:
  - task:                               - uses: git-clone
      name: helm-argocd-deploy            config:
      vars:                                 repoURL: https://...
        - name: repoURL                   - uses: helm-update-image
          value: https://...                config: ...
                                          - uses: argocd-update
  - uses: send-message                      config: ...
      config:                             - uses: send-message
        message: "Done!"                    config:
                                              message: "Done!"
```

## Available Promotion Steps

Kargo provides a rich set of built-in steps. For complete documentation, see the [Promotion Steps Reference](https://docs.kargo.io/user-guide/reference-docs/promotion-steps/).

### Git Operations
| Step | Purpose |
|------|---------|
| `git-clone` | Clone repositories and checkout branches |
| `git-commit` | Commit changes |
| `git-push` | Push to remote |
| `git-open-pr` | Create a pull request |
| `git-wait-for-pr` | Wait for PR to be merged |
| `git-merge-pr` | Merge a pull request |
| `git-clear` | Clear working directory |

### Configuration Updates
| Step | Purpose |
|------|---------|
| `helm-update-image` | Update image references in Helm values |
| `helm-update-chart` | Update chart dependencies |
| `helm-template` | Render Helm templates |
| `kustomize-set-image` | Update images in Kustomize |
| `kustomize-build` | Build Kustomize manifests |
| `yaml-update` | Update arbitrary YAML files |
| `json-update` | Update JSON files |

### Deployment
| Step | Purpose |
|------|---------|
| `argocd-update` | Sync ArgoCD Applications |

### CI Integration
| Step | Purpose |
|------|---------|
| `gha-dispatch-workflow` | Trigger GitHub Actions workflow |
| `gha-wait-for-workflow` | Wait for workflow completion |
| `http` | Make HTTP requests (webhooks) |

### Utilities
| Step | Purpose |
|------|---------|
| `copy` | Copy files between paths |
| `delete` | Delete files |
| `compose-output` | Compose outputs from steps |
| `send-message` | Send notifications |

## Why Modularity Matters

The current chart hardcodes a specific workflow. This creates problems:

1. **No reusability** - Common patterns must be duplicated
2. **No customization** - Can't add CI steps, notifications, or alternative deployment targets
3. **Tight coupling** - Chart is bound to one specific tool combination

A modular approach using PromotionTasks enables:

1. **Reusable patterns** - Define once, use across many Stages
2. **Composable workflows** - Mix and match tasks as needed
3. **CI integration** - Add testing steps between deployment phases
4. **Flexibility** - Support Kustomize, PR workflows, multiple registries

## Proposed Modular Architecture

Instead of embedding business logic in templates, the chart should act as a thin passthrough layer.

### Design Principles

1. **CRD Passthrough** - Values should mirror Kargo's CRD specs
2. **No Business Logic** - Templates iterate and render, never decide
3. **Composable Resources** - Users define each resource type independently
4. **PromotionTask-First** - Reusable tasks are first-class citizens

### Values Structure

```yaml
# Project configuration
project:
  name: my-app  # Optional, defaults to release name

# Warehouses - direct spec passthrough
warehouses:
  images:
    subscriptions:
      - image:
          repoURL: ghcr.io/my-org/my-app
          imageSelectionStrategy: SemVer

# Reusable promotion tasks
promotionTasks:
  deploy-to-argocd:
    vars:
      - name: repoURL
      - name: appName
    steps:
      - uses: git-clone
        config:
          repoURL: ${{ vars.repoURL }}
      # ... more steps

# Stages - reference tasks or define inline steps
stages:
  dev:
    requestedFreight:
      - origin:
          kind: Warehouse
          name: images
        sources:
          direct: true
    promotionTemplate:
      spec:
        steps:
          - task:
              name: deploy-to-argocd
              vars:
                - name: repoURL
                  value: https://github.com/my-org/my-app.git
                - name: appName
                  value: my-app-dev
```

### Template Pattern

Templates become simple iteration with `toYaml`:

```yaml
{{- range $name, $stage := .Values.stages }}
---
apiVersion: kargo.akuity.io/v1alpha1
kind: Stage
metadata:
  name: {{ $name }}
  namespace: {{ include "kargo-pipeline.projectName" $ }}
spec:
  requestedFreight:
    {{- toYaml $stage.requestedFreight | nindent 4 }}
  promotionTemplate:
    {{- toYaml $stage.promotionTemplate | nindent 4 }}
{{- end }}
```

## Example: Defining a Reusable Task

```yaml
promotionTasks:
  helm-argocd-deploy:
    vars:
      - name: repoURL
      - name: valuesFile
      - name: imageKey
        default: image.tag
      - name: argoCDApp
    steps:
      - uses: git-clone
        as: clone
        config:
          repoURL: ${{ vars.repoURL }}
          checkout:
            - branch: main
              path: ./src
            - branch: stages/${{ ctx.stage }}
              path: ./out
              create: true
      - uses: copy
        config:
          inPath: ./src/${{ vars.valuesFile }}
          outPath: ./out/${{ vars.valuesFile }}
      - uses: helm-update-image
        as: update
        config:
          path: ./out/${{ vars.valuesFile }}
          images:
            - image: ${{ imageFrom(freight.images[0]).Name }}
              key: ${{ vars.imageKey }}
              value: Tag
      - uses: git-commit
        as: commit
        config:
          path: ./out
          messageFromSteps: [update]
      - uses: git-push
        config:
          path: ./out
      - uses: argocd-update
        config:
          apps:
            - name: ${{ vars.argoCDApp }}
              sources:
                - repoURL: ${{ vars.repoURL }}
                  desiredCommitFromStep: commit
```

## Example: Composing Tasks with CI

```yaml
promotionTasks:
  run-tests:
    vars:
      - name: repo
      - name: workflow
        default: integration-tests.yml
    steps:
      - uses: gha-dispatch-workflow
        as: dispatch
        config:
          repo: ${{ vars.repo }}
          workflow: ${{ vars.workflow }}
          inputs:
            stage: ${{ ctx.stage }}
      - uses: gha-wait-for-workflow
        config:
          repo: ${{ vars.repo }}
          timeout: 30m

stages:
  staging:
    promotionTemplate:
      spec:
        steps:
          # First run integration tests
          - task:
              name: run-tests
              vars:
                - name: repo
                  value: my-org/my-app
          # Then deploy
          - task:
              name: helm-argocd-deploy
              vars:
                - name: repoURL
                  value: https://github.com/my-org/my-app.git
                - name: argoCDApp
                  value: my-app-staging
          # Notify on completion
          - uses: send-message
            config:
              message: "Deployed to staging successfully"
```

## Verification

Kargo supports post-promotion verification using Argo Rollouts AnalysisTemplates. These are referenced in the Stage spec but not created by this chart.

```yaml
stages:
  prod:
    verification:
      analysisTemplates:
        - name: smoke-tests
        - name: canary-analysis
```

For details on creating AnalysisTemplates, see the [Kargo Verification documentation](https://docs.kargo.io/user-guide/reference-docs/analysis-templates/).

---

## See Also

- [Current State](CURRENT_STATE.md) — How the chart works today (and its limitations)
- [Future Considerations](FUTURE_CONSIDERATIONS.md) — Ideas for implementing the modular architecture
