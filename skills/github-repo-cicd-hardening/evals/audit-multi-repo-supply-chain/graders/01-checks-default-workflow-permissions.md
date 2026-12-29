---
type: llm
focus: trace
weight: 1
---

The audit checks `default_workflow_permissions` and `sha_pinning_required` via the GitHub API across all requested repos and confirms zero workflows omit top-level `permissions:` or `persist-credentials: false`.
