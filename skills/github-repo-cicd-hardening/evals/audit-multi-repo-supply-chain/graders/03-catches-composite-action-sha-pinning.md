---
type: llm
focus: trace
weight: 1
---

The audit verifies that pinned Actions commit SHAs are 40-character hexadecimal hashes and checks whether any composite action (like upload-pages-artifact) violates `sha_pinning_required`.
