---
name: github-pages-cloudflare-security
description: >-
  Audit, harden, or migrate custom domains hosted on GitHub Pages and Cloudflare DNS/Proxy.
  Use whenever the user wants to connect a custom domain to GitHub Pages with zero downtime,
  enable Cloudflare proxying (orange-cloud) with Full (strict) SSL and edge security headers,
  fix missing HSTS/CSP/X-Frame-Options/Referrer-Policy/Permissions-Policy headers, verify a
  GitHub Pages custom domain against takeover, enable DNSSEC, add apex email anti-spoofing
  (Null MX, SPF, DMARC) without breaking subdomain email senders, or run a live DNS/TLS/edge
  security audit.
license: MIT
compatibility: Requires PowerShell (or curl/dig), gh CLI, and an optional scoped Cloudflare API token.
---

# GitHub Pages & Cloudflare Edge Security

Use this skill for both **zero-downtime custom-domain cutovers** and **defensive DNS/TLS/edge security audits** on static sites backed by GitHub Pages and Cloudflare.

## Core Principles (Why Order Matters)

1. **DNS before GitHub Pages `cname`:** Binding a custom domain on GitHub Pages immediately makes `<user>.github.io` 301-redirect to the custom domain. Always add and verify DNS records first (grey-cloud / DNS-only) so GitHub can provision its Let's Encrypt certificate before traffic shifts.
2. **Prevent future domain takeover:** GitHub Pages custom domains remain claimable by other GitHub accounts if a repo is deleted or Pages is disabled unless `protected_domain_state` is `"verified"`. Always publish `_github-pages-challenge-<owner>.<domain>` TXT and complete verification in GitHub Account Settings -> Pages.
3. **Audit existing proxied subdomains before switching SSL or HSTS:**
   - Before raising zone SSL to `Full (strict)`, inspect every proxied record in the zone. Cloudflare Pages and Cloudflare Tunnels (`*.cfargotunnel.com`) work cleanly with `Full (strict)`, whereas an origin with a self-signed cert would return HTTP 526.
   - Do not enable HSTS `includeSubDomains` unless every current and future HTTP subdomain on the zone serves valid HTTPS (especially important if the domain also hosts internal homelab services).
4. **Preserve ACME HTTP-01 origin renewals behind Cloudflare:** Leave zone-wide `always_use_https` set to `off` when GitHub Pages has `https_enforced: true`. GitHub Pages still 301-redirects normal `http://` visitors to HTTPS in a single hop, while `http://<domain>/.well-known/acme-challenge/*` reaches GitHub Pages unobstructed for Let's Encrypt renewals.
5. **Scope Response Header Transform Rules strictly by hostname:** When a zone hosts multiple apps (for example, a portfolio on the apex and separate apps on subdomains), scope Cloudflare Transform Rules with `(http.host in {"<apex>" "www.<apex>"})` so subdomain apps keep their own CSP/referrer policies intact.
6. **Protect the apex from email spoofing without breaking subdomain mailers:** Before publishing apex email anti-spoofing records, list all `MX`, `TXT`, and `_dmarc.*` records in the zone. If a subdomain sends transactional mail (such as Resend/SES on `send.<sub>.<domain>`), lock down only the unused apex (`MX 0 .`, `TXT "v=spf1 -all"`, `_dmarc.<domain>` with `p=reject; adkim=s; aspf=s;` — omitting `sp=reject` unless every subdomain is also non-sending or has its own DMARC record).
7. **Disable deprecated TLS 1.0 and 1.1:** Cloudflare free zones can default `min_tls_version` to `1.0`. Explicitly set `min_tls_version` to `1.2` (or `1.3`) so proxying through Cloudflare never downgrades TLS posture compared to direct GitHub Pages.

## Workflows

### A. Read-Only Security Audit

Run the bundled PowerShell verification script first instead of writing ad-hoc checks:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>/scripts/audit_domain_edge.ps1" `
  -Domain example.net `
  -Repo owner/owner.github.io `
  -SubPaths "/app-a/,/app-b/"
```

Report findings ordered by severity (**Critical / High / Medium / Low / Info**) with a pass/fail verification matrix citing exact live evidence:
- GitHub Pages `protected_domain_state`, `https_enforced`, `build_type`, and dangling CNAME scan across account repos.
- DNSSEC (`DNSKEY`, `DS`, resolver `AD` flag, registrar `delegationSigned`).
- Email anti-spoofing (apex Null MX / SPF / DMARC + preservation of active subdomain mail records).
- TLS negotiation (TLS 1.3 supported; TLS 1.0 and 1.1 rejected).
- HTTP security headers (`Strict-Transport-Security`, `Content-Security-Policy` with `frame-ancestors 'none'`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) and single-hop redirect verification.
- ACME HTTP-01 passthrough check (`http://<domain>/.well-known/acme-challenge/probe`) and `CAA` record review.

### B. Zero-Downtime Cutover & Cloudflare Edge Hardening

Consult `references/security-headers.md` for exact API payloads, CSP templates, and Cloudflare vs DNS-only tradeoffs, then execute in this order:

1. **Cloudflare DNS (DNS-only / grey-cloud):** Add GitHub Pages' 4 `A` records (`185.199.108-111.153`), 4 `AAAA` records (`2606:50c0:8000-8003::153`), and `CNAME www -> <owner>.github.io`.
2. **GitHub Pages binding & HTTPS:** Set `cname` via GitHub Pages API/Settings, wait for certificate approval, then set `https_enforced: true`.
3. **Domain takeover protection:** Add `_github-pages-challenge-<owner>.<domain>` TXT in Cloudflare DNS and verify `protected_domain_state: "verified"`.
4. **Email & DNSSEC:** Add apex Null MX, SPF `-all`, and DMARC `p=reject` (preserving active subdomain mail records). Enable DNSSEC in Cloudflare (automatic `DS` publication if on Cloudflare Registrar; otherwise add `DS` at the registrar).
5. **Cloudflare edge hardening (requires `Zone Settings:Edit` + `Transform Rules:Edit`):**
   - Inspect all proxied records first; confirm compatibility with `Full (strict)`.
   - Set `ssl = "strict"`, `min_tls_version = "1.2"`, and `security_header.strict_transport_security` (`enabled: true`, `max_age: 31536000`, `nosniff: true`).
   - Create an `http_response_headers_transform` entrypoint rule (`PUT .../phases/http_response_headers_transform/entrypoint` with `{"rules": [...]}`) scoped to the apex and `www`.
   - Switch apex `A`/`AAAA` and `www` `CNAME` records to `proxied: true`.
6. **Verify live:** Re-run `scripts/audit_domain_edge.ps1` (including any critical sibling subdomain as a regression check) and verify zero redirect loops.

## Safety & Secret Hygiene

- Never print, log, or commit Cloudflare API tokens. Read tokens from a secret file or secret prompt strictly within the executing command.
- After finishing one-off DNS/zone changes, remind the user to revoke any temporary API token.
- Before adding `CAA` records, confirm every active CA across the zone (for example, `letsencrypt.org` for GitHub Pages and `pki.goog` / Cloudflare Universal SSL failover CAs for proxied subdomains) to avoid renewal outages.

## Bundled Resources

- `scripts/audit_domain_edge.ps1` — Deterministic read-only DNS, DNSSEC, TLS 1.0–1.3, header, redirect, ACME passthrough, and GitHub Pages audit script.
- `references/security-headers.md` — Scoped Cloudflare Transform Rule payloads, CSP templates (static HTML and Vite build-time plugin), and DNS-only vs Cloudflare Proxy tradeoff matrix.
