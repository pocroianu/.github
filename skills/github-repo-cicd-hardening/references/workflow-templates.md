# Hardened GitHub Actions & Dependabot Templates

## 1. Resolve Exact 40-Char SHAs (Dereferencing Annotated Tags)

Run this before pinning or bumping actions so every `uses:` points to the commit SHA rather than a tag object SHA:

```powershell
foreach ($a in @(
  @{ repo='actions/checkout'; tag='v7.0.1' }
  @{ repo='actions/setup-node'; tag='v7.2.0' }
  @{ repo='actions/configure-pages'; tag='v6.0.0' }
  @{ repo='actions/upload-pages-artifact'; tag='v5.0.1' }
  @{ repo='actions/deploy-pages'; tag='v5.0.1' }
)) {
  $ref = gh api "repos/$($a.repo)/git/ref/tags/$($a.tag)" | ConvertFrom-Json
  $sha = $ref.object.sha
  if ($ref.object.type -eq 'tag') {
    $sha = (gh api "repos/$($a.repo)/git/tags/$sha" | ConvertFrom-Json).object.sha
  }
  Write-Output "$($a.repo)@$sha # $($a.tag)"
}
```

For composite actions (such as `actions/upload-pages-artifact`), also verify that nested `uses:` inside `action.yml` are SHA-pinned before enabling `sha_pinning_required: true`:

```powershell
gh api repos/actions/upload-pages-artifact/contents/action.yml?ref=v5.0.1 --jq '.content' |
  ForEach-Object { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }
```

## 2. Two-Job OIDC GitHub Pages Workflow (Node / Vite App)

```yaml
name: Deploy to GitHub Pages

on:
  push:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: pages
  cancel-in-progress: false

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false

      - name: Set up Node.js
        uses: actions/setup-node@8fccf151e3ba8038c300f83b40c8fd1e94f9c5ce # v7.2.0
        with:
          node-version-file: '.nvmrc'
          cache: 'npm'

      - name: Install dependencies
        run: npm ci

      - name: Run tests
        run: npm test

      - name: Setup Pages
        uses: actions/configure-pages@45bfe0192ca1faeb007ade9deae92b16b8254a0d # v6.0.0

      - name: Build
        run: npm run build

      - name: Upload Pages artifact
        uses: actions/upload-pages-artifact@184611a949513b20f61dfa428290541c8711cfdf # v5.0.1
        with:
          path: ./dist

  deploy:
    needs: build
    runs-on: ubuntu-latest
    permissions:
      pages: write
      id-token: write
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - name: Deploy to GitHub Pages
        id: deployment
        uses: actions/deploy-pages@368f82528645a54fb793d4d04e342629a3f51346 # v5.0.1
```

## 3. Dependabot Configuration (`.github/dependabot.yml`)

```yaml
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
  - package-ecosystem: "npm"
    directory: "/"
    schedule:
      interval: "weekly"
```

## 4. Repository API Hardening Commands

```powershell
# Least-privilege Actions & SHA pinning
gh api -X PUT "repos/$Owner/$Repo/actions/permissions/workflow" -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false
gh api -X PUT "repos/$Owner/$Repo/actions/permissions" -F enabled=true -f allowed_actions=selected -F sha_pinning_required=true
gh api -X PUT "repos/$Owner/$Repo/actions/permissions/selected-actions" -F github_owned_allowed=true -F verified_allowed=false

# Switch Pages to OIDC workflow mode
gh api -X PUT "repos/$Owner/$Repo/pages" -f build_type=workflow

# Active ~DEFAULT_BRANCH ruleset (deletion + non_fast_forward, no admin bypass)
@'
{
  "name": "protect-main",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [{ "type": "deletion" }, { "type": "non_fast_forward" }],
  "bypass_actors": []
}
'@ | gh api -X POST "repos/$Owner/$Repo/rulesets" --input -
```
