# Future Considerations

This document describes ideas for how kargo-pipeline could evolve from its current service-centric, hardcoded architecture to a fully modular chart. These are suggestions for contributors, not commitments.

## Potential Evolution

```mermaid
flowchart LR
    subgraph current [Current v0.3]
        C1[Service-centric]
        C2[Hardcoded steps]
        C3[Image-only]
    end
    
    subgraph phase1 [Phase 1: Modular Core]
        P1[Resource-centric values]
        P2[Passthrough templates]
        P3[PromotionTask support]
    end
    
    subgraph phase2 [Phase 2: Extended Sources]
        P4[Git subscriptions]
        P5[Chart subscriptions]
        P6[Webhook receivers]
    end
    
    subgraph phase3 [Phase 3: Ecosystem]
        P7[Task library]
        P8[Multi-cluster patterns]
        P9[Tooling]
    end
    
    current --> phase1 --> phase2 --> phase3

    style C1 fill:#374151,stroke:#6b7280,color:#fff
    style C2 fill:#374151,stroke:#6b7280,color:#fff
    style C3 fill:#374151,stroke:#6b7280,color:#fff
    style P1 fill:#1e40af,stroke:#60a5fa,color:#fff
    style P2 fill:#1e40af,stroke:#60a5fa,color:#fff
    style P3 fill:#7c3aed,stroke:#a78bfa,color:#fff
    style P4 fill:#065f46,stroke:#34d399,color:#fff
    style P5 fill:#065f46,stroke:#34d399,color:#fff
    style P6 fill:#065f46,stroke:#34d399,color:#fff
    style P7 fill:#92400e,stroke:#fbbf24,color:#fff
    style P8 fill:#92400e,stroke:#fbbf24,color:#fff
    style P9 fill:#92400e,stroke:#fbbf24,color:#fff
```

---

## Phase 1: Modular Core (v1.0)

A logical first step would be restructuring the chart to be fully modular and forward-compatible with Kargo's evolving feature set.

### New Values Structure

Replace the service-centric model with a resource-centric model that mirrors Kargo's CRDs:

```yaml
# Before (current)
services:
  nginx:
    gitRepoURL: ...
    sourceImages: [...]
    stages:
      dev: {...}

# After (proposed)
project:
  name: my-app

warehouses:
  images:
    subscriptions: [...]

stages:
  dev:
    requestedFreight: [...]
    promotionTemplate: {...}

promotionTasks:
  deploy:
    vars: [...]
    steps: [...]
```

### Template Changes

Templates become thin passthrough layers using `toYaml`:

| Template | Current Behavior | New Behavior |
|----------|-----------------|--------------|
| `project.yaml` | Auto-generates policies from services | Direct spec passthrough |
| `warehouses.yaml` | Creates one per service, image-only | Iterate `warehouses` map, any subscription type |
| `stages.yaml` | Hardcoded 6-step template | Direct `promotionTemplate` passthrough |
| `promotion-tasks.yaml` | N/A | New template for PromotionTask CRDs |

### New Templates

```
templates/
├── _helpers.tpl              # Simplified helpers
├── project.yaml              # Project resource
├── warehouses.yaml           # Warehouse resources
├── stages.yaml               # Stage resources
├── promotion-tasks.yaml      # PromotionTask resources (NEW)
└── cluster-promotion-tasks.yaml  # ClusterPromotionTask resources (NEW)
```

### Breaking Changes

This is a **complete restructure** with no backward compatibility:

- `services` key is removed
- All resources defined independently
- Users must rewrite their values files
- Chart version should jump to 1.0.0 to signal breaking change

---

## Phase 2: Extended Sources (v1.x)

With the modular core in place, extend support for all Kargo subscription types and features.

### Multi-Source Warehouses

Support all three subscription types:

```yaml
warehouses:
  all-sources:
    subscriptions:
      # Container images
      - image:
          repoURL: ghcr.io/my-org/my-app
          imageSelectionStrategy: SemVer
      
      # Git commits
      - git:
          repoURL: https://github.com/my-org/config.git
          branch: main
      
      # Helm charts
      - chart:
          repoURL: oci://ghcr.io/my-org/charts
          name: my-chart
          semverConstraint: "^2.0.0"
```

### ClusterPromotionTask Support

Enable org-wide reusable tasks:

```yaml
clusterPromotionTasks:
  standard-deploy:
    vars:
      - name: repoURL
      - name: appName
    steps:
      - uses: git-clone
        config: {...}
      # ... standard deployment steps
```

### Webhook Receivers

Support external event triggers:

```yaml
webhookReceivers:
  github-webhook:
    spec:
      event:
        github:
          types: [push, pull_request]
          repo: my-org/my-app
      target:
        warehouse: images
```

---

## Phase 3: Ecosystem (v2.x)

Long-term vision for making kargo-pipeline a comprehensive solution.

### Pre-Built Task Library

Provide a collection of ready-to-use PromotionTasks as a subchart or external resource:

```yaml
# Reference community tasks
promotionTasks:
  deploy:
    # Import from library
    extends: library/helm-argocd-deploy
    vars:
      - name: repoURL
        value: https://github.com/my-org/my-app.git
```

Potential library tasks:
- `helm-argocd-deploy` - Standard Helm + ArgoCD workflow
- `kustomize-argocd-deploy` - Kustomize + ArgoCD workflow
- `pr-based-deploy` - Create PR, wait for merge, deploy
- `github-actions-ci` - Dispatch and wait for GHA
- `slack-notify` - Send Slack notifications

### Multi-Cluster Promotion Patterns

Support patterns for promoting across clusters:

```yaml
stages:
  prod-us-east:
    cluster: us-east-1
    # ...
  
  prod-eu-west:
    cluster: eu-west-1
    requestedFreight:
      - origin:
          kind: Stage
          name: prod-us-east
        sources:
          stages: [prod-us-east]
```

### Secret Management Integration

Integrate with external secret management:

```yaml
project:
  credentials:
    git:
      secretRef: git-credentials
    argocd:
      secretRef: argocd-token
    registry:
      secretRef: registry-pull-secret
```

### Tooling

Potential CLI/UI tooling to assist with chart usage:

- **Values generator** - Interactive CLI to build values.yaml
- **Migration tool** - Convert v0.x values to v1.x format
- **Validation** - Pre-install checks for common configuration errors
- **Visualization** - Generate pipeline diagrams from values

---

## Migration Strategy

### From v0.x to v1.0

Since there's no backward compatibility requirement, migration is a clean break:

1. **Document the mapping** - Show how old `services` structure maps to new resources
2. **Provide examples** - Convert the nginx/httpd examples to new format
3. **Changelog** - Clear documentation of all breaking changes

Example migration:

```yaml
# Old (v0.x)
services:
  nginx:
    gitRepoURL: https://github.com/my-org/nginx.git
    sourceImages:
      - imageURL: docker.io/library/nginx
        valuesFilePath: deploy/values
        imageValueFile: version.yaml
        versionKeys: [image.tag]
    stages:
      dev:
        autoPromotionEnabled: true
        sources: [direct]
        argoCDAppName: nginx-dev

# New (v1.0)
warehouses:
  nginx-images:
    subscriptions:
      - image:
          repoURL: docker.io/library/nginx

promotionTasks:
  nginx-deploy:
    vars:
      - name: appName
    steps:
      - uses: git-clone
        config:
          repoURL: https://github.com/my-org/nginx.git
          checkout:
            - branch: main
              path: ./src
            - branch: stages/${{ ctx.stage }}
              path: ./out
              create: true
      # ... remaining steps

stages:
  dev:
    autoPromotionEnabled: true
    requestedFreight:
      - origin:
          kind: Warehouse
          name: nginx-images
        sources:
          direct: true
    promotionTemplate:
      spec:
        steps:
          - task:
              name: nginx-deploy
              vars:
                - name: appName
                  value: nginx-dev
```

---

## Suggested Versioning

If someone were to implement these phases, a sensible versioning approach might be:

| Version | Focus |
|---------|-------|
| **1.0.0** | Modular core rewrite (Phase 1) |
| **1.1.0** | Git/Chart subscriptions (Phase 2) |
| **1.2.0** | Webhook receivers (Phase 2) |
| **2.0.0** | Task library, ecosystem (Phase 3) |

---

## Contributing

If you'd like to contribute to this vision:

1. Open an issue to discuss proposed changes
2. Reference this document in your PR
3. Update this document as features are implemented

For Kargo-specific questions, consult the [official Kargo documentation](https://docs.kargo.io/) or join the [Kargo Discord community](https://discord.gg/kargo).

---

## See Also

- [Current State](CURRENT_STATE.md) — How the chart works today (and its limitations)
- [Promotions](PROMOTIONS.md) — Deep dive into promotion concepts and task design patterns
