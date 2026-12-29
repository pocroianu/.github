<#
.SYNOPSIS
  Read-only GitHub repository, Actions policy, ruleset, Pages, Dependabot,
  and local workflow SHA-pinning security audit across one or more repositories.
.EXAMPLE
  .\audit_github_repos.ps1 -Owner pocroianu -Repos @('pocroianu.github.io','ui','calculator-salariu') -LocalRoot Z:\personal
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$Owner,

  [Parameter(Mandatory = $true)]
  [string]$Repos,

  [string]$LocalRoot = ''
)

$ErrorActionPreference = 'Continue'

$repoList = ($Repos -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }
foreach ($repo in $repoList) {
  Write-Output "=== $Owner/$repo ==="

  $wfPerm = gh api "repos/$Owner/$repo/actions/permissions/workflow" 2>$null | ConvertFrom-Json
  $actPerm = gh api "repos/$Owner/$repo/actions/permissions" 2>$null | ConvertFrom-Json
  $rulesets = @(gh api "repos/$Owner/$repo/rulesets" 2>$null | ConvertFrom-Json)
  $activeRulesets = @($rulesets | Where-Object { $_.enforcement -eq 'active' }).Count

  $pages = $null
  try {
    $pagesRaw = gh api "repos/$Owner/$repo/pages" 2>$null
    if ($LASTEXITCODE -eq 0 -and $pagesRaw) { $pages = $pagesRaw | ConvertFrom-Json }
  } catch {}

  $hasGhPages = $false
  $null = gh api "repos/$Owner/$repo/branches/gh-pages" 2>$null
  if ($LASTEXITCODE -eq 0) { $hasGhPages = $true }

  $depAlerts = -1
  $depRaw = gh api "repos/$Owner/$repo/dependabot/alerts?state=open" 2>$null
  if ($LASTEXITCODE -eq 0 -and $depRaw) { $depAlerts = ($depRaw | ConvertFrom-Json).Count }

  $secAlerts = -1
  $secRaw = gh api "repos/$Owner/$repo/secret-scanning/alerts?state=open" 2>$null
  if ($LASTEXITCODE -eq 0 -and $secRaw) { $secAlerts = ($secRaw | ConvertFrom-Json).Count }

  Write-Output ("  WorkflowToken : default={0}, can_approve_pr={1}" -f $wfPerm.default_workflow_permissions, $wfPerm.can_approve_pull_request_reviews)
  Write-Output ("  ActionsPolicy : allowed={0}, sha_pinning_required={1}" -f $actPerm.allowed_actions, $actPerm.sha_pinning_required)
  Write-Output ("  Rulesets      : total={0}, active={1}" -f $rulesets.Count, $activeRulesets)
  if ($pages) {
    Write-Output ("  Pages         : build_type={0}, https_enforced={1}, protected_domain={2}, gh_pages_branch={3}" -f $pages.build_type, $pages.https_enforced, $pages.protected_domain_state, $hasGhPages)
  } else {
    Write-Output ("  Pages         : disabled (gh_pages_branch={0})" -f $hasGhPages)
  }
  Write-Output ("  Alerts        : dependabot_open={0}, secret_scanning_open={1}" -f $depAlerts, $secAlerts)

  if ($LocalRoot) {
    $repoDir = Join-Path $LocalRoot $repo
    $wfDir = Join-Path $repoDir '.github\workflows'
    $depFile = Join-Path $repoDir '.github\dependabot.yml'
    if (Test-Path $wfDir) {
      $wfFiles = Get-ChildItem -Path $wfDir -Filter '*.y*ml' -File
      Write-Output ("  DependabotYml : {0}" -f (Test-Path $depFile))
      foreach ($f in $wfFiles) {
        $text = Get-Content -Raw $f.FullName
        $usesMatches = [regex]::Matches($text, 'uses:\s*([^\s#]+)')
        $unpinned = @()
        foreach ($m in $usesMatches) {
          $ref = $m.Groups[1].Value
          if ($ref -notmatch '@[0-9a-f]{40}$') { $unpinned += $ref }
        }
        $hasPerms = $text -match '(?m)^permissions:'
        $hasConc  = $text -match '(?m)^concurrency:'
        $hasCheckout = $text -match 'actions/checkout@'
        $hasPersistFalse = (-not $hasCheckout) -or ($text -match 'persist-credentials:\s*false')
        $status = if ($unpinned.Count -eq 0 -and $hasPerms -and $hasConc -and $hasPersistFalse) { 'PASS' } else { 'WARN' }
        Write-Output ("  Workflow [{0}] : {1} (uses={2}, unpinned={3}, perms={4}, concurrency={5}, persist_false={6})" -f $f.Name, $status, $usesMatches.Count, $unpinned.Count, $hasPerms, $hasConc, $hasPersistFalse)
        if ($unpinned.Count -gt 0) {
          Write-Output ("    Unpinned: {0}" -f ($unpinned -join ', '))
        }
      }
    }
  }
}
