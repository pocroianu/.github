---
name: github-repo-cicd-hardening
description: >-
  Audit and harden GitHub repositories, GitHub Actions workflows, OIDC GitHub Pages deployments,
  branch rulesets, Dependabot configuration, and Node.js dependency supply chains. Use whenever
  the user wants to audit GitHub Actions security, pin actions to 40-char commit SHAs, enforce
  sha_pinning_required without breaking composite actions, migrate legacy gh-pages branch deploys
  (such as peaceiris/actions-gh-pages) to OIDC workflow Pages, lock down GITHUB_TOKEN permissions
  and persist-credentials, configure active main-branch rulesets, add Dependabot, fix transitive
  npm audit advisories, or harden Vite production CSP headers.
license: MIT
compatibility: Requires gh CLI (authenticated with repo scope), git, Node/npm (for JS/TS repos), and PowerShell or bash.
---

# GitHub Repository & CI/CD Supply-Chain Hardening

Use this skill to **audit** or **harden** GitHub repositories and CI/CD pipelines—especially multi-repo GitHub Pages setups that share a single custom-domain origin (where a CI compromise in any one project repo becomes a same-origin compromise for the entire domain).

## Core Principles (Why Each Control Matters)

1. **Same-origin blast radius on shared GitHub Pages domains:** Every project repo published under `https://<domain>/<repo>/` executes on the same web origin as the apex site. Leaving `default_workflow_permissions: write` or an unprotected `gh-pages` branch on even one small project repo undermines the security of the entire domain.
2. **Enforce least-privilege `GITHUB_TOKEN` everywhere:**
   - Set repo `default_workflow_permissions: read` and `can_approve_pull_request_reviews: false`.
   - Declare top-level `permissions: contents: read` in every workflow file.
   - Keep `build` jobs read-only (`contents: read`) and grant `pages: write` + `id-token: write` exclusively on the separate `deploy` job.
   - Set `persist-credentials: false` on every `actions/checkout` step so third-party `npm ci` install/build scripts cannot read a persisted token from `.git/config`.
3. **40-char SHA pinning + the composite-action gotcha:**
   - Pin every `uses:` reference to a full 40-char commit SHA with an inline version comment (`# vX.Y.Z`) so Dependabot can still propose updates.
   - **Critical gotcha:** When you enable `sha_pinning_required: true` on a repository, GitHub also enforces SHA pinning on nested `uses:` calls *inside composite actions*. Older releases such as `actions/upload-pages-artifact@v3` internally invoke `actions/upload-artifact@v4` by mutable tag and fail immediately under `sha_pinning_required: true`. Always verify composite action `action.yml` internals (for example, `actions/upload-pages-artifact@v5.0.1+` pins its internal `actions/upload-artifact` to a full SHA and runs on Node 24).
4. **Migrate legacy `gh-pages` deploys to OIDC workflow Pages safely:**
   - Never delete a `gh-pages` branch before the new OIDC workflow deploy (`build_type: "workflow"`) has succeeded end-to-end.
   - Ensure the `github-pages` environment has a deployment branch policy restricted strictly to `main` (remove stray policies like `gh-pages` or `None`).
   - Use `concurrency: { group: pages, cancel-in-progress: false }` on Pages workflows so an in-flight deployment is never interrupted mid-publish.
5. **Admin-enforced `~DEFAULT_BRANCH` rulesets:** Classic branch protection with `enforce_admins: false` still allows accidental force-pushes or deletions. Add active rulesets targeting `~DEFAULT_BRANCH` with `deletion` + `non_fast_forward` and `bypass_actors: []` (plus `required_status_checks` on repos with PR CI).
6. **Dependency & Vite CSP hygiene:**
   - Add `.github/dependabot.yml` for both `github-actions` and `npm` (note: GitHub does **not** inherit `dependabot.yml` from `<owner>/.github`).
   - Pin any Git-hosted dependency (`github:owner/repo`) to an exact 40-char commit SHA via `git+https://...#<sha>` rather than a floating branch.
   - For transitive dev-dependency advisories that `npm audit fix` leaves pinned under a single dev package, prefer a narrowly scoped `overrides` block in `package.json` over global overrides, then verify `npm audit` = 0 and re-run the full test suite.
   - For Vite + React apps, inject `<meta http-equiv="Content-Security-Policy">` via a `transformIndexHtml` plugin with `apply: 'build'` so production builds enforce `script-src 'self'` while local `vite dev` HMR remains unbroken.

## Workflows

### A. Read-Only Multi-Repo Audit

Run the bundled PowerShell audit script first:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>/scripts/audit_github_repos.ps1" `
  -Owner pocroianu `
  -Repos "pocroianu.github.io,ui,calculator-salariu,calculator-pensie,eu-salaries-gross-to-net,pocroianu,.github" `
  -LocalRoot Z:\personal
```

Report a per-repo pass/fail matrix and prioritized findings (**Critical / High / Medium / Low / Info**).

### B. End-to-End Hardening Sequence

Consult `references/workflow-templates.md` for verified SHA-pinned workflow and Dependabot templates:

1. **Resolve latest action commit SHAs** via `gh api repos/<action>/git/ref/tags/<tag>` (dereferencing annotated tags) and inspect `action.yml` for composite actions like `actions/upload-pages-artifact`.
2. **Update workflows & Dependabot:** Rewrite legacy `gh-pages` workflows to 2-job OIDC Pages workflows, pin all actions to 40-char SHAs, add `persist-credentials: false`, least-privilege `permissions:`, `concurrency:`, and `.github/dependabot.yml`.
3. **Switch Pages API & environment policies** (`build_type: "workflow"`, restrict `github-pages` environment strictly to `main`), set `default_workflow_permissions: read`, `allowed_actions: selected`, and `sha_pinning_required: true`.
4. **Fix dependency advisories & lockfiles**, run local tests + builds + `npm audit`, then push.
5. **Verify every CI & Pages workflow run passes** under `sha_pinning_required: true`.
6. **Clean up legacy branches & enforce rulesets:** Only after the new OIDC Pages deploys pass, delete obsolete `gh-pages` branches and `gh-pages` deployment branch policies, and enable active `~DEFAULT_BRANCH` rulesets (`deletion` + `non_fast_forward`).

## Bundled Resources

- `scripts/audit_github_repos.ps1` — Deterministic read-only multi-repo GitHub API + local workflow audit script.
- `references/workflow-templates.md` — Hardened SHA-pinned workflow templates (static Pages, Node/Vite OIDC Pages, Node CI, Dependabot) and SHA resolution commands.
