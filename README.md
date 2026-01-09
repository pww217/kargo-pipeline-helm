# kargo-pipeline

A Helm chart for bootstrapping complete [Kargo](https://kargo.io) promotion pipelines.

> **⚠️ Current State:** This chart is approximately 18 months old and predates Kargo's `PromotionTask` CRD. It was originally designed for a specific infrastructure stack and is **not expected to function without modification**. It is provided as a **framework and example** of how such a chart could be structured. Contributors are welcome to evolve it into a more flexible, modular chart. See the documentation below for the current implementation and ideas for future direction.

## Documentation

| Document | Description |
|----------|-------------|
| [Current State](docs/CURRENT_STATE.md) | How the chart works today (and its limitations) |
| [Promotions](docs/PROMOTIONS.md) | Understanding promotion concepts and modularity |
| [Future Considerations](docs/FUTURE_CONSIDERATIONS.md) | Ideas and vision for a modular rewrite |
| [Contributing](CONTRIBUTING.md) | How to contribute to this project |

## Contributing

This chart is open for anyone to use, fork, copy, or modify. Contributions are welcome:

- **Use it however you want** — fork it, adapt it, learn from it
- **Open a PR** — improvements, fixes, and new features are all welcome
- **Open an issue** — questions, ideas, and feedback are welcome
- **Kargo team** — if Akuity or the Kargo maintainers want to take over ownership or maintenance of this chart, I'd be happy to transfer it

Licensed under Apache 2.0.

---

## Kargo Concepts (Quick Primer)

Kargo orchestrates the promotion of artifacts (container images, Helm charts, Git commits) through a series of environments. Here's how the core resources work together:

```mermaid
flowchart LR
    subgraph external [External Systems]
        R[Registry/Git]
        A[ArgoCD]
        V[Verification]
    end

    subgraph kargo [Kargo Pipeline]
        W[Warehouse] -->|watches| R
        W -->|produces| F[Freight]
        F -->|promoted to| S1[Stage: Dev]
        S1 -->|verified, promoted to| S2[Stage: Staging]
        S2 -->|approved, promoted to| S3[Stage: Prod]
    end
    
    S1 & S2 & S3 -->|syncs| A
    S1 & S2 & S3 -->|runs| V

    style W fill:#1e40af,stroke:#60a5fa,color:#fff
    style F fill:#1e40af,stroke:#60a5fa,color:#fff
    style S1 fill:#065f46,stroke:#34d399,color:#fff
    style S2 fill:#065f46,stroke:#34d399,color:#fff
    style S3 fill:#065f46,stroke:#34d399,color:#fff
    style R fill:#92400e,stroke:#fbbf24,color:#fff
    style A fill:#92400e,stroke:#fbbf24,color:#fff
    style V fill:#92400e,stroke:#fbbf24,color:#fff
```

| Color | Represents |
|-------|------------|
| 🔵 Blue | Sources & Warehouses |
| 🟢 Green | Stages |
| 🟣 Purple | Promotions & Tasks |
| 🟠 Amber | External Systems |
| ⚫ Gray | Legacy/Current |

| Resource | Purpose |
|----------|---------|
| **Project** | A namespace boundary for a pipeline. Contains all other resources. |
| **Warehouse** | Watches for new artifacts (images, charts, git commits) and creates Freight. |
| **Freight** | An immutable collection of artifact versions ready for promotion. |
| **Stage** | A target environment (dev, staging, prod). Defines how promotions happen. |
| **PromotionTask** | A reusable set of promotion steps that can be shared across Stages. |
| **Promotion** | A runtime record of promoting Freight to a Stage (created by Kargo). |

For deeper understanding, see the [official Kargo documentation](https://docs.kargo.io/user-guide/core-concepts/).

## Example Values (Future Vision)

The following shows the **proposed modular structure** from [FUTURE_CONSIDERATIONS.md](docs/FUTURE_CONSIDERATIONS.md). For the current (legacy) values schema, see [values.yaml](values.yaml).

```yaml
# Proposed modular structure (not yet implemented)
warehouses:
  my-images:
    subscriptions:
      - image:
          repoURL: ghcr.io/my-org/my-app
          imageSelectionStrategy: SemVer

promotionTasks:
  deploy-to-argocd:
    vars:
      - name: repoURL
      - name: appName
    steps:
      - uses: git-clone
        config:
          repoURL: ${{ vars.repoURL }}
          checkout:
            - branch: main
              path: ./src
      - uses: argocd-update
        config:
          apps:
            - name: ${{ vars.appName }}

stages:
  dev:
    requestedFreight:
      - origin:
          kind: Warehouse
          name: my-images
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

## License

Apache 2.0
