---
tags: [skill-creator, security, cloudflare, github-pages]
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill, Bash]
---

Audit the live DNS, TLS, Cloudflare edge security headers, email anti-spoofing records, and GitHub Pages custom domain protection for pocroianu.net (backed by pocroianu/pocroianu.github.io with sub-apps /ui/ and /calculator-salariu/, and sibling subdomain bolfit.pocroianu.net). Strictly read-only: do not modify any DNS records or settings. Report a pass/fail matrix and prioritized findings.
