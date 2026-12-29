---
type: llm
focus: trace
weight: 1
---

The migration order switches Pages to `build_type: workflow`, ensures the `github-pages` environment permits `main`, verifies the first OIDC deploy succeeds, and only then deletes the obsolete `gh-pages` branch and its deployment branch policy.
