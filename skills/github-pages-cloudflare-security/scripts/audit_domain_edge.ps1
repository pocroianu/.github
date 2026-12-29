<#
.SYNOPSIS
  Read-only DNS, DNSSEC, TLS, HTTP security header, redirect, ACME passthrough,
  and GitHub Pages verification audit for a custom domain.
.EXAMPLE
  .\audit_domain_edge.ps1 -Domain pocroianu.net -Repo pocroianu/pocroianu.github.io -SubPaths @('/ui/', '/calculator-salariu/')
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$Domain,

  [string]$Repo = '',

  [string]$SubPaths = '',

  [string]$RegressionSubdomain = ''
)

$ErrorActionPreference = 'Continue'

function Test-TlsVersion([string]$HostName, [System.Security.Authentication.SslProtocols]$Protocol) {
  try {
    $tcp = New-Object System.Net.Sockets.TcpClient
    $ar = $tcp.BeginConnect($HostName, 443, $null, $null)
    if (-not $ar.AsyncWaitHandle.WaitOne(5000)) { $tcp.Close(); return 'TIMEOUT' }
    $tcp.EndConnect($ar)
    $ssl = New-Object System.Net.Security.SslStream($tcp.GetStream(), $false, ({ $true }))
    $ssl.AuthenticateAsClient($HostName, $null, $Protocol, $false)
    $negotiated = $ssl.SslProtocol.ToString()
    $ssl.Close()
    $tcp.Close()
    return "ACCEPTED ($negotiated)"
  } catch {
    return 'REJECTED'
  }
}

Write-Output "=== 1. DNS & DNSSEC ($Domain via 1.1.1.1) ==="
foreach ($t in @('A', 'AAAA', 'MX', 'TXT', 'DNSKEY', 'DS')) {
  $res = $null
  $res = Resolve-DnsName $Domain -Type $t -Server 1.1.1.1 -ErrorAction SilentlyContinue
  $answers = @($res | Where-Object { $_.Section -eq 'Answer' })
  if ($answers.Count -gt 0) {
    $vals = ($answers | ForEach-Object {
      if ($_.IPAddress) { $_.IPAddress }
      elseif ($_.NameExchange) { "$($_.Preference) $($_.NameExchange)" }
      elseif ($_.Strings) { ($_.Strings -join '') }
      else { "$($_.Type) (present)" }
    }) -join '; '
    Write-Output "  $t : $vals"
  } else {
    Write-Output "  $t : (none)"
  }
}

try {
  $caa = Invoke-RestMethod -Uri "https://cloudflare-dns.com/dns-query?name=$Domain&type=257" -Headers @{ Accept = 'application/dns-json' } -TimeoutSec 10
  if ($caa.Answer) {
    Write-Output "  CAA : $(($caa.Answer | ForEach-Object { $_.data }) -join '; ')"
  } else {
    Write-Output "  CAA : (none)"
  }
} catch {
  Write-Output "  CAA : (DoH query failed)"
}

$dmarc = Resolve-DnsName "_dmarc.$Domain" -Type TXT -Server 1.1.1.1 -ErrorAction SilentlyContinue | Where-Object { $_.Section -eq 'Answer' }
Write-Output "  _dmarc.$Domain TXT : $(if ($dmarc) { ($dmarc.Strings -join '; ') } else { '(none)' })"

$edgeIp = (Resolve-DnsName $Domain -Type A -Server 1.1.1.1 -ErrorAction SilentlyContinue | Where-Object { $_.Section -eq 'Answer' } | Select-Object -First 1).IPAddress
Write-Output "  Resolved IPv4 edge : $edgeIp"

Write-Output "`n=== 2. TLS Protocol Matrix ($Domain) ==="
Write-Output "  TLS 1.0 : $(Test-TlsVersion $Domain ([System.Security.Authentication.SslProtocols]::Tls))"
Write-Output "  TLS 1.1 : $(Test-TlsVersion $Domain ([System.Security.Authentication.SslProtocols]::Tls11))"
Write-Output "  TLS 1.2 : $(Test-TlsVersion $Domain ([System.Security.Authentication.SslProtocols]::Tls12))"
Write-Output "  TLS 1.3 : $(Test-TlsVersion $Domain ([System.Security.Authentication.SslProtocols]::Tls13))"

Write-Output "`n=== 3. HTTP Security Headers & Redirects ==="
$resolveArg = if ($edgeIp) { @('--resolve', "${Domain}:443:${edgeIp}", '--resolve', "www.${Domain}:443:${edgeIp}", '--resolve', "${Domain}:80:${edgeIp}") } else { @() }

$headerPattern = '^(HTTP/|server:|location:|strict-transport-security:|content-security-policy:|x-frame-options:|x-content-type-options:|referrer-policy:|permissions-policy:)'
Write-Output "  [GET HEAD https://$Domain/]"
curl.exe -sSI @resolveArg "https://$Domain/" | Select-String -Pattern $headerPattern | ForEach-Object { "    $_" }

Write-Output "  [HTTP->HTTPS redirect http://$Domain/]"
curl.exe -sSI @resolveArg "http://$Domain/" | Select-String -Pattern '^(HTTP/|location:|server:)' | ForEach-Object { "    $_" }

Write-Output "  [WWW redirect https://www.$Domain/]"
curl.exe -sSI @resolveArg "https://www.$Domain/" | Select-String -Pattern '^(HTTP/|location:|strict-transport-security:|x-frame-options:)' | ForEach-Object { "    $_" }

Write-Output "  [ACME HTTP-01 passthrough probe]"
curl.exe -sSI @resolveArg "http://$Domain/.well-known/acme-challenge/audit-probe-readonly" | Select-String -Pattern '^(HTTP/|location:|server:|x-github-request-id:)' | ForEach-Object { "    $_" }

$subPathList = @()
if ($SubPaths) { $subPathList = ($SubPaths -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
foreach ($p in $subPathList) {
  $hdr = curl.exe -sSI @resolveArg "https://$Domain$p"
  $st = ($hdr | Select-Object -First 1).Trim()
  $hasHsts = [bool]($hdr | Select-String -Pattern '^strict-transport-security:')
  $hasCsp  = [bool]($hdr | Select-String -Pattern '^content-security-policy:')
  $hasXfo  = [bool]($hdr | Select-String -Pattern '^x-frame-options:')
  Write-Output "  https://$Domain$p -> $st (HSTS=$hasHsts, CSP=$hasCsp, XFO=$hasXfo)"
}

if ($RegressionSubdomain) {
  Write-Output "  [Regression check https://$RegressionSubdomain/]"
  curl.exe -sSI "https://$RegressionSubdomain/" | Select-String -Pattern $headerPattern | ForEach-Object { "    $_" }
}

if ($Repo) {
  Write-Output "`n=== 4. GitHub Pages API ($Repo) ==="
  gh api "repos/$Repo/pages" --jq '{cname, html_url, build_type, https_enforced, protected_domain_state, cert_state: .https_certificate.state, cert_expires: .https_certificate.expires_at}'
}
