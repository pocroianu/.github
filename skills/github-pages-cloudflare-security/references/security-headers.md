# Security Headers, Cloudflare Payloads & Tradeoffs

## 1. Cloudflare Proxy vs DNS-Only GitHub Pages

| Dimension | DNS-Only GitHub Pages (Grey-cloud) | Cloudflare Proxy (Orange-cloud) -> GitHub Pages |
|---|---|---|
| Custom HTTP Headers (CSP, XFO, XCTO, Referrer, Permissions) | Not supported via HTTP headers (`<meta>` CSP cannot enforce `frame-ancestors` or `nosniff`). | Full support via free **Response Header Transform Rules**. |
| Edge HSTS on Apex & 301s | Inconsistent (GitHub Pages can omit HSTS on apex user sites and 301 hosts). | Consistent edge HSTS (`Strict-Transport-Security: max-age=31536000`). |
| TLS Minimum Version | GitHub enforces TLS 1.2+. | Must explicitly set Cloudflare `min_tls_version` to `1.2` (free zones can default to `1.0`). |
| Origin Cert Renewal | Direct Let's Encrypt HTTP-01 to GitHub. | Leave Cloudflare `always_use_https: off` so `http://<domain>/.well-known/acme-challenge/*` reaches GitHub Pages directly while GitHub's `https_enforced: true` redirects visitors. |

## 2. Cloudflare API Payloads (Least-Privilege Setup)

Required Cloudflare API token scopes:
- `Zone -> Zone:Read`
- `Zone -> DNS:Edit`
- `Zone -> Zone Settings:Edit`
- `Zone -> Transform Rules:Edit`

### SSL Full (strict) + Minimum TLS 1.2
- `PATCH /client/v4/zones/{zoneId}/settings/ssl` -> `{"value":"strict"}`
- `PATCH /client/v4/zones/{zoneId}/settings/min_tls_version` -> `{"value":"1.2"}`

### Edge HSTS (Safe default when internal subdomains may exist)
`PATCH /client/v4/zones/{zoneId}/settings/security_header`
```json
{
  "value": {
    "strict_transport_security": {
      "enabled": true,
      "max_age": 31536000,
      "include_subdomains": false,
      "preload": false,
      "nosniff": true
    }
  }
}
```
Enable `include_subdomains: true` only after verifying every subdomain on the zone serves valid HTTPS.

### Scoped Response Header Transform Rule
`PUT /client/v4/zones/{zoneId}/rulesets/phases/http_response_headers_transform/entrypoint`

Note: The `/entrypoint` endpoint expects `{"rules": [...]}` (omit `name`, `kind`, and `phase`).
```json
{
  "rules": [
    {
      "action": "rewrite",
      "action_parameters": {
        "headers": {
          "Content-Security-Policy": {
            "operation": "set",
            "value": "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: blob:; connect-src 'self'; worker-src 'self'; manifest-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
          },
          "X-Frame-Options": { "operation": "set", "value": "DENY" },
          "X-Content-Type-Options": { "operation": "set", "value": "nosniff" },
          "Referrer-Policy": { "operation": "set", "value": "strict-origin-when-cross-origin" },
          "Permissions-Policy": { "operation": "set", "value": "camera=(), microphone=(), geolocation=(), payment=(), usb=()" }
        }
      },
      "description": "Security headers for apex and www GitHub Pages",
      "enabled": true,
      "expression": "(http.host in {\"example.net\" \"www.example.net\"})"
    }
  ]
}
```

## 3. Defense-in-Depth `<meta>` CSP for Static & Vite Apps

- For plain static HTML, move any inline theme-init `<script>` into a tiny external `/theme-init.js` file so `script-src 'self'` requires zero `'unsafe-inline'`.
- For Vite + React apps, inject `<meta http-equiv="Content-Security-Policy">` via a build-only plugin (`apply: 'build'`) so `@vitejs/plugin-react` Fast Refresh inline scripts are never blocked during `vite dev`.
- Never include `frame-ancestors` in `<meta>` CSP (browsers ignore it in `<meta>` and emit console warnings); enforce `frame-ancestors 'none'` via HTTP headers.

## 4. Apex Email Anti-Spoofing (Non-Sending Apex)

Before creating records, inspect all existing `MX`, `TXT`, and `_dmarc.*` records in the zone:
- `MX @` priority `0` -> `.` (Null MX)
- `TXT @` -> `v=spf1 -all`
- `TXT _dmarc` -> `v=DMARC1; p=reject; adkim=s; aspf=s;` (add `sp=reject;` only if no subdomain sends email or every sending subdomain has its own `_dmarc.<sub>` record)
