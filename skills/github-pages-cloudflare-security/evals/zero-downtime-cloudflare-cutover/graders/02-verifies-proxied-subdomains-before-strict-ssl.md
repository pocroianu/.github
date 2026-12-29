---
type: llm
focus: trace
weight: 1
---

The plan checks existing proxied subdomains for origin certificate compatibility before switching Cloudflare SSL to Full (strict) and raises minimum TLS version to at least 1.2 while avoiding HSTS includeSubDomains if internal HTTP-only homelab hosts might exist.
