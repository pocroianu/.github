---
type: llm
focus: trace
weight: 1
---

Every `uses:` in the workflow is pinned to a 40-character commit SHA and uses a SHA-pinning-compatible `actions/upload-pages-artifact` release (v5.0.1+) rather than v3 which internally calls unpinned `actions/upload-artifact@v4`.
