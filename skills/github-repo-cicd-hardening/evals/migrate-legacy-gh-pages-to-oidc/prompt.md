---
tags: [skill-creator, security, github-actions, cicd]
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill]
---

My Vite React repo deploys to GitHub Pages using peaceiris/actions-gh-pages@v3 onto an unprotected gh-pages branch, with no permissions block in deploy.yml, and shares a custom domain with my main portfolio. Write the hardened OIDC GitHub Pages deploy.yml and exact migration steps to switch cleanly with zero downtime, including enabling sha_pinning_required on the repository.
