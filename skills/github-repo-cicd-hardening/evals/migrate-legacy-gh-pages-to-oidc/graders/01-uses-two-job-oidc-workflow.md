---
type: llm
focus: trace
weight: 1
---

The workflow splits build and deploy into separate jobs with top-level `permissions: contents: read`, write permissions (`pages: write`, `id-token: write`) scoped solely to the deploy job, `persist-credentials: false` on checkout, and `concurrency` with `cancel-in-progress: false`.
