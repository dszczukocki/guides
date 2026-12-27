# HTTP Security for Web Developers

This guide goes with [HTTP for Web Developers](http-guideline-for-web-developers.md). That guide explains how HTTP works and how to run it under load. This one covers the security side of the same features: what an attacker can do with each one, why the attack works, and how to defend against it.

Each topic section (2 to 19) follows the same pattern:

- **The attack:** a concrete walk-through, step by step.
- **Why it works:** the HTTP or browser behavior the attacker relies on.
- **Defense:** what to configure or code, in order of importance.
- **Check it yourself:** a quick test you can run against *your own* system.

Diagrams are written in Mermaid. GitHub and GitLab render them, and so does IntelliJ's Markdown preview once Mermaid is enabled in its settings.

Run the `curl` checks only against systems you own or are authorized to test. `example.com` stands in for your site and `evil.test` for the attacker's.

## Contents

Sections 2 to 19 each end with a "Check it yourself" subsection (not listed).

- [1. Threat models](#1-threat-models)
- [2. TLS and HSTS](#2-tls-and-hsts)
  - [2.1 SSL stripping](#21-the-attack-ssl-stripping)
  - [2.2 Why it works](#22-why-it-works)
  - [2.3 Defense](#23-defense)
- [3. Cookies and sessions](#3-cookies-and-sessions)
  - [3.1 Cookie attributes](#31-cookie-attributes-one-by-one)
  - [3.2 Name prefixes](#32-cookie-name-prefixes)
  - [3.3 Session fixation](#33-session-fixation)
  - [3.4 Subdomains, cookie tossing](#34-neighbors-subdomains-and-cookie-tossing)
- [4. Cross-site request forgery](#4-cross-site-request-forgery)
  - [4.1 The attack](#41-the-attack)
  - [4.2 Why it works](#42-why-it-works)
  - [4.3 Defense in layers](#43-defense-in-layers)
- [5. Tokens and JWTs](#5-tokens-and-jwts)
  - [5.1 What a JWT is](#51-what-a-jwt-is-and-what-it-isnt)
  - [5.2 Validation attacks](#52-attacks-on-jwt-validation)
  - [5.3 Browser storage](#53-where-to-keep-tokens-in-a-browser)
  - [5.4 Tokens in URLs](#54-never-put-tokens-in-urls)
- [6. CORS and the same-origin policy](#6-cors-and-the-same-origin-policy)
  - [6.1 What SOP blocks](#61-what-the-same-origin-policy-actually-blocks)
  - [6.2 Simple requests, preflight](#62-simple-requests-and-preflight)
  - [6.3 Misconfigurations](#63-common-misconfigurations)
  - [6.4 A correct setup](#64-a-correct-setup)
- [7. Methods and routing](#7-methods-and-routing)
  - [7.1 Unsafe GET](#71-unsafe-get)
  - [7.2 Method override](#72-method-override-headers)
  - [7.3 HEAD and authorization](#73-head-and-authorization-rules)
  - [7.4 TRACE](#74-trace)
  - [7.5 Path normalization](#75-path-normalization-differences)
- [8. Caching](#8-caching)
  - [8.1 Leaking private responses](#81-leaking-private-responses)
  - [8.2 Cache poisoning](#82-web-cache-poisoning)
  - [8.3 Cache deception](#83-web-cache-deception)
- [9. Host and forwarding headers](#9-host-and-forwarding-headers)
  - [9.1 Host injection](#91-host-header-injection)
  - [9.2 X-Forwarded-For](#92-x-forwarded-for-and-client-ip-addresses)
  - [9.3 Infrastructure headers](#93-headers-your-infrastructure-sets)
  - [9.4 DNS rebinding](#94-dns-rebinding)
- [10. Header injection and open redirects](#10-header-injection-and-open-redirects)
  - [10.1 CRLF injection](#101-response-splitting-crlf-injection)
  - [10.2 Open redirects](#102-open-redirects)
- [11. Request smuggling](#11-request-smuggling)
  - [11.1 The setup](#111-the-setup)
  - [11.2 CL.TE attack](#112-the-attack-clte)
  - [11.3 H2 downgrade](#113-http2-downgrade-smuggling)
  - [11.4 Newer variants](#114-newer-variants)
  - [11.5 Defense](#115-defense)
- [12. Compression attacks](#12-compression-attacks)
  - [12.1 CRIME and BREACH](#121-crime-and-breach-compression-leaks-secrets-through-size)
  - [12.2 Decompression bombs](#122-decompression-bombs)
- [13. DoS at the HTTP layer](#13-denial-of-service-at-the-http-layer)
  - [13.1 Slow clients](#131-slow-clients)
  - [13.2 HTTP/2 attacks](#132-http2-specific-attacks)
  - [13.3 Range abuse](#133-range-request-abuse)
  - [13.4 Expensive requests](#134-expensive-requests)
- [14. WebSockets and SSE](#14-websockets-and-server-sent-events)
  - [14.1 WebSocket hijacking](#141-cross-site-websocket-hijacking)
  - [14.2 Server-Sent Events](#142-server-sent-events)
- [15. HTTP/3 and QUIC](#15-http3-and-quic)
  - [15.1 0-RTT replay](#151-0-rtt-replay)
  - [15.2 Amplification](#152-amplification-and-address-validation)
  - [15.3 Connection migration](#153-connection-migration)
  - [15.4 Visibility](#154-visibility)
- [16. Idempotency keys and rate limits](#16-idempotency-keys-and-rate-limits)
  - [16.1 Idempotency keys](#161-idempotency-keys)
  - [16.2 Rate limiting](#162-rate-limiting)
- [17. Browser protection headers](#17-browser-protection-headers)
  - [17.1 CSP](#171-content-security-policy-csp)
  - [17.2 X-Content-Type-Options](#172-x-content-type-options)
  - [17.3 frame-ancestors](#173-clickjacking-frame-ancestors)
  - [17.4 Referrer-Policy](#174-referrer-policy)
  - [17.5 Permissions-Policy](#175-permissions-policy)
  - [17.6 COOP, CORP, COEP](#176-cross-origin-isolation-coop-corp-coep)
  - [17.7 SRI](#177-subresource-integrity)
  - [17.8 Outdated headers](#178-outdated-headers-to-remove)
- [18. Errors, logs, observability](#18-errors-logs-and-observability)
  - [18.1 Response leaks](#181-information-leaks-in-responses)
  - [18.2 Logs](#182-logs)
  - [18.3 Outside trace headers](#183-trace-headers-from-outside)
- [19. SSRF](#19-server-side-request-forgery-ssrf)
  - [19.1 The attack](#191-the-attack)
  - [19.2 Why it works](#192-why-it-works)
  - [19.3 Why filters fail](#193-why-simple-filters-fail)
  - [19.4 Defense](#194-defense)
- [20. Checklist](#20-checklist)
- [21. Further reading](#21-further-reading)

---

## 1. Threat models

A defense only helps against the attacker it was designed for, so it helps to know which one that is. Four kinds come up throughout this guide, and each section says which ones it is about.

| Attacker | What they control | What they can't do | Typical attacks |
|---|---|---|---|
| **Network attacker** | The network between user and server: public Wi-Fi, a hostile ISP, a compromised router | Break correctly configured TLS | Reading or modifying plain HTTP, SSL stripping, replaying 0-RTT data |
| **Cross-site attacker** | A web page the victim visits. Their JavaScript runs in the victim's browser. | Read responses from your origin (the same-origin policy blocks it), unless you allow it | CSRF, cross-site WebSocket hijacking, abusing permissive CORS, clickjacking |
| **Direct client** | Every byte of their own requests, sent with `curl` or a script | Act as another user without that user's credentials | Request smuggling, header spoofing, cache poisoning, DoS, JWT forgery |
| **Neighbor** | Something next to you: a sibling subdomain, another tenant on a shared host, a shared cache | Send requests from your origin, or read your origin's responses | Cookie tossing, subdomain takeover, reading cached private responses |

Where each attacker sits:

```mermaid
flowchart LR
    subgraph BR["Victim's browser"]
        P["Your page"]
        E["Page from evil.test<br/>CROSS-SITE ATTACKER"]
    end
    BR <-->|"public Wi-Fi, ISP<br/>NETWORK ATTACKER"| EDGE["Your CDN or proxy"]
    X["curl or a script<br/>DIRECT CLIENT"] -->|"any bytes it likes"| EDGE
    EDGE --> O["Your origin servers"]
    N["blog.example.com, another tenant, a shared cache<br/>NEIGHBOR"] -.->|"cookies for example.com,<br/>cached responses"| BR
```

Two lessons follow from this table:

1. **The browser protects users from other websites. It doesn't protect your server from anyone.** CORS, SameSite, and the same-origin policy limit what a cross-site attacker can do inside a victim's browser. A direct client just doesn't use a browser, so none of those rules apply to them.
2. **Anything in the request can be forged.** Headers, cookies, the `Host`, `Origin`, `Referer`, `X-Forwarded-For`, the body, the method. The only exceptions are values your own infrastructure sets *and* strips from incoming requests first (see section 9).

---

## 2. TLS and HSTS

*Attackers: network attacker.*

### 2.1 The attack: SSL stripping

1. A user clicks an old `http://example.com` link in an email, or types `example.com` into a browser that doesn't try HTTPS first. The browser sends `http://example.com/`, unencrypted.
2. Your server answers with `301 Location: https://example.com/`. The redirect is correct, but it travels unencrypted too.
3. An attacker on the same café Wi-Fi intercepts the first request. They don't forward the redirect. Instead they connect to your HTTPS site themselves and relay the pages to the user over plain HTTP, rewriting every `https://` link to `http://`.
4. The user sees your site, logs in, and sends their password to the attacker in clear text. The address bar shows "Not secure" next to the URL, but most users don't notice.

```mermaid
sequenceDiagram
    participant U as User's browser
    participant A as Attacker on the Wi-Fi
    participant S as example.com
    U->>A: GET http://example.com/ over plain HTTP
    A->>S: GET https://example.com/ over HTTPS
    S->>A: Login page over HTTPS
    A->>U: Same page over HTTP, every https link rewritten to http
    U->>A: POST /login with the password, unencrypted
    Note over A: Attacker reads the password
    A->>S: POST /login over HTTPS
    S->>A: Logged-in page
    A->>U: Logged-in page over HTTP
```

### 2.2 Why it works

The first request to a site is plain HTTP unless the browser already knows the site requires HTTPS. A redirect can't protect a request that has already been sent unencrypted.

Browsers are closing part of this gap. Several now try HTTPS first when the user types an address without `http://` or `https://`, and Chrome has announced that its HTTPS-first setting ("Always use secure connections") will become the default for public sites. That helps, but it isn't a complete defense. When the HTTPS attempt fails, these modes fall back to a warning page the user can click through, and an attacker who blocks HTTPS can cause exactly that failure. Links that say `http://` explicitly, and older browsers, are still exposed. HSTS is the defense that doesn't depend on the user making the right choice.

### 2.3 Defense

**HSTS (HTTP Strict Transport Security)** tells the browser: "for the next N seconds, only ever contact this host over HTTPS".

```
Strict-Transport-Security: max-age=31536000; includeSubDomains; preload
```

- After the browser has seen this header once over HTTPS, it rewrites every `http://` URL for the host to `https://` *before* sending anything, and won't let the user click through certificate errors.
- `includeSubDomains` applies the rule to all subdomains. Without it, an attacker can strip `http://login.example.com`, or set cookies from a fake plain-HTTP subdomain (see section 3.4). Before enabling it, make sure *every* subdomain works over HTTPS, including old internal ones.
- That still leaves the very first visit unprotected. The **HSTS preload list** closes that gap: it is a list of domains compiled into browsers, so they use HTTPS even on the first visit. To be accepted, the registrable domain (`example.com`, not a subdomain) must have a valid certificate, redirect HTTP to HTTPS on the *same host* before any redirect to `www`, and serve the header on the HTTPS response with `max-age` of at least one year, `includeSubDomains`, and `preload`. You then submit the domain at hstspreload.org. Getting off the list takes months, so treat preloading as permanent.
- Roll out gradually: start with `max-age=300`, then a week, then a year.

**Other TLS settings:**

- Allow only TLS 1.2 and 1.3. TLS 1.0 and 1.1 are deprecated (RFC 8996).
- Automate certificate renewal with ACME (Let's Encrypt or your CA's ACME endpoint). The CA/Browser Forum is shortening the maximum lifetime of public certificates: 200 days since 15 March 2026, 100 days from 15 March 2027, and 47 days from 15 March 2029. Manual renewal won't keep up.
- Add a **CAA** DNS record that lists which certificate authorities may issue certificates for your domain.
- Monitor **Certificate Transparency** logs (for example with crt.sh or a CT monitoring service) to see every certificate issued for your domains, including ones you didn't request.
- Fix **mixed content**: an HTTPS page that loads scripts or iframes over HTTP gives a network attacker a way in. Browsers block active mixed content and upgrade most passive content, but fix it at the source.
- **Encrypt the hop from your CDN to your origin too.** Some CDNs offer a mode in which the browser-to-edge connection is HTTPS but the edge-to-origin connection is plain HTTP. The padlock shows, but traffic crosses the internet unencrypted. Use HTTPS to the origin and have the CDN verify the origin's certificate.

### 2.4 Check it yourself

```bash
# Is HSTS set, with a long max-age?
curl -sI https://example.com | rg -i strict-transport-security

# Does plain HTTP redirect straight to HTTPS on the same host?
curl -sI http://example.com | rg -i '^(HTTP|location)'

# Does the server still accept TLS 1.1? It shouldn't: expect a handshake failure.
# SECLEVEL=0 lets OpenSSL 3 offer TLS 1.1 at all; without it the *client* refuses
# and you'd see a failure even if the server accepts TLS 1.1.
openssl s_client -connect example.com:443 -servername example.com \
  -tls1_1 -cipher 'DEFAULT@SECLEVEL=0' </dev/null
```

For a full report on protocol versions, ciphers, and certificate chain, use `testssl.sh` or `nmap --script ssl-enum-ciphers -p 443 example.com`.

---

## 3. Cookies and sessions

*Attackers: network attacker, cross-site attacker, neighbor.*

A session cookie is a password that the browser sends automatically. Most cookie attacks either steal it or get the browser to send it when it shouldn't.

### 3.1 Cookie attributes, one by one

```
Set-Cookie: __Host-session=8f3a...; Path=/; Secure; HttpOnly; SameSite=Lax; Max-Age=28800
```

| Attribute | What it does | What happens without it |
|---|---|---|
| `Secure` | Sent only over HTTPS | A network attacker gets the user to load any `http://` URL on your domain (an image tag is enough) and reads the cookie in clear text |
| `HttpOnly` | JavaScript can't read it via `document.cookie` | Any XSS bug lets the attacker read the cookie and send it to their server, then use the session from anywhere |
| `SameSite=Lax` | Not sent on cross-site subrequests (images, iframes, `fetch`) or on cross-site top-level POSTs (a form submitted from another site). Sent when the user follows a link to your site (a top-level GET navigation). | The cookie is sent with requests that other sites trigger, which enables CSRF (section 4) |
| `SameSite=Strict` | Never sent on cross-site requests, not even when the user follows a link | Safer, but a user who follows a link to your site from another website or from webmail arrives logged out. Often used for a second, high-privilege cookie. |
| `SameSite=None` | Sent on all cross-site requests; requires `Secure` | Needed only for embedded third-party use (widgets, SSO in iframes) |
| `Domain=example.com` | Sent to `example.com` **and every subdomain** | Leave it out and the cookie is *host-only*: sent only to the exact host that set it. That is the safer default. |
| `Path=/admin` | Sent only to URLs under `/admin` | **Not a security boundary.** Any page on the same origin can open `/admin` in an iframe and read its cookies. Use it only to save bandwidth. |
| `Max-Age` / `Expires` | Cookie is deleted after this time | Without them it is a "session cookie" that lasts until the browser closes, which on many browsers with session restore is effectively never |

**Third-party cookies differ by browser.** A cookie is "third-party" when it belongs to a site other than the one in the address bar, for example your cookie on a request from an iframe embedded in another site. Safari blocks these by default. Firefox *partitions* them (Total Cookie Protection): your cookie set while embedded in site A is stored separately from the one set while embedded in site B, and both are separate from your cookie when users visit you directly. Chrome still sends third-party cookies by default, after Google dropped its plan to phase them out. So an attack that needs a cross-site cookie (CSRF, cross-site WebSocket hijacking, BREACH) may fail in Safari and succeed in Chrome. Treat browser blocking as a bonus, never as your defense.

If you build something meant to be embedded (a chat widget, a payment iframe), mark its cookie `Partitioned` (the CHIPS proposal). The browser then keeps a separate copy per embedding site, which works in all three browsers:

```
Set-Cookie: __Host-widget=...; Secure; Path=/; SameSite=None; Partitioned
```

### 3.2 Cookie name prefixes

Browsers enforce rules for two name prefixes:

- `__Secure-name`: the browser accepts the cookie only if it has `Secure` and was set over HTTPS.
- `__Host-name`: as above, plus it must have `Path=/` and **no** `Domain` attribute. The cookie is therefore locked to one host, and no subdomain can set or overwrite it.

Use `__Host-` for session cookies. It costs nothing and stops a neighbor from overwriting your session cookie (section 3.4). It doesn't stop a neighbor from adding *other* cookies, so it isn't a complete defense against cookie tossing.

### 3.3 Session fixation

**The attack:**

1. The attacker visits your site and gets a session ID, `abc123`, for an anonymous session.
2. They get the victim's browser to use that same ID, for example through a subdomain they control that sets the cookie (section 3.4), or through a URL parameter if your framework accepts session IDs in URLs.
3. The victim logs in. Your server marks session `abc123` as authenticated.
4. The attacker already has `abc123`, so they are now logged in as the victim.

**Defense:** issue a **new session ID on every change of privilege**: login, logout, password change, role change, and step-up authentication. Never accept session IDs from URLs.

**Session lifetime:**

- Generate session IDs from a cryptographically secure random source with at least 128 bits of entropy. Your framework does this; don't invent your own.
- Set an idle timeout (e.g. 30 minutes for sensitive apps) and an absolute timeout (e.g. 8–24 hours).
- On logout, **delete the session on the server**. Clearing the cookie isn't enough, because anyone who copied the cookie can keep using it. Also send `Clear-Site-Data: "cookies", "storage", "cache"` on the logout response, so the browser removes local copies of the user's data. This matters on shared computers.
- On password change, end all other sessions of that user.

### 3.4 Neighbors: subdomains and cookie tossing

A **site** is a scheme plus a *registrable domain*. The registrable domain is the part of the host name just below a public suffix: `example.com` for `app.example.com`, because `com` is a public suffix. So `https://app.example.com` and `https://blog.example.com` are **same-site**. Browsers treat them as one site for SameSite purposes, and a subdomain can set cookies for the parent domain.

Two details:

- Public suffixes come from the **Public Suffix List**, which includes shared hosting domains such as `github.io`. That is why `alice.github.io` and `bob.github.io` are different sites and can't set cookies for each other. If you let customers create subdomains of your domain, consider adding it to the list.
- The **scheme** counts: `http://app.example.com` and `https://app.example.com` are cross-site to each other ("schemeful same-site").

**The attack (cookie tossing):**

1. The attacker gets control of something on a sibling host. For example: `blog.example.com` runs a third-party CMS with an XSS bug; or `old-promo.example.com` has a DNS CNAME pointing at a deleted cloud resource, and the attacker registered it (**subdomain takeover**); or a network attacker answers a plain-HTTP request to any made-up subdomain, `http://anything.example.com`, with a forged response. That last one is why section 2.3 recommends HSTS with `includeSubDomains`.
2. From that host, the attacker sets `Set-Cookie: session=attacker-session; Domain=example.com; Path=/account`.
3. The victim's browser now has two `session` cookies and sends both to `app.example.com`. Browsers send cookies with a longer, more specific `Path` first, so on `/account` pages the attacker's cookie comes first, and many frameworks use the first one. The victim may end up logged into the *attacker's* account and enter their own card details into it. Or the attacker can fixate a session (3.3).

SameSite doesn't stop this: the request comes from the same site.

**Cookie bombs** are a related trick: the neighbor sets many large cookies for `Domain=example.com`. Every request to your site now carries headers bigger than your server's limit, and users get `400` or `431` errors until they clear their cookies. A neighbor can't add more than the browser's per-domain cookie limits, but those are well above typical server header limits.

**Defense:**

- Use the `__Host-` prefix for session cookies. A cookie named `__Host-session` can't be set with a `Domain` attribute, so a subdomain can't overwrite it.
- Remove DNS records that point at resources you no longer own. Audit dangling CNAMEs regularly.
- Enable HSTS with `includeSubDomains` (section 2.3), so a network attacker can't answer for made-up plain-HTTP subdomains.
- Nothing in the cookie rules stops a cookie bomb from a compromised subdomain. The only real fix is to keep untrusted code off your registrable domain altogether (next point).
- Host untrusted or third-party content (user uploads, marketing CMSs, customer sites) on a **separate registrable domain**, such as `example-usercontent.com`. That is why GitHub uses `githubusercontent.com` and Google uses `googleusercontent.com`. Note how this differs from the "cookieless domain" in [main guide §4.5](http-guideline-for-web-developers.md#45-payload-and-header-size): there, the separate domain saves upload bytes. Here, it puts untrusted content on a different *site*.

### 3.5 Check it yourself

The session cookie is usually set by the request that *performs* the login, not by the page with the login form. The simplest way to see it is the browser's developer tools: log in with a test account, then open Application (Chrome) or Storage (Firefox) → Cookies. With `curl`, submit a test login and print the cookies from the response:

```bash
curl -s -o /dev/null -D - https://example.com/login \
  -d 'username=test-user' -d 'password=test-password' | rg -i '^set-cookie'
```

Adjust the form field names (or send JSON) to match your login endpoint. Look for `Secure`, `HttpOnly`, `SameSite`, the `__Host-` prefix, and the absence of `Domain=`.

---

## 4. Cross-site request forgery

*Attacker: cross-site attacker.*

### 4.1 The attack

1. The victim is logged into `bank.example.com`. Their browser holds a session cookie.
2. They visit `evil.test`, which contains:

   ```html
   <form action="https://bank.example.com/transfer" method="POST">
     <input type="hidden" name="to" value="attacker">
     <input type="hidden" name="amount" value="5000">
   </form>
   <script>document.forms[0].submit()</script>
   ```

3. The browser sends the POST to the bank **with the victim's cookie attached**, because cookies are attached by destination, not by which page started the request.
4. The bank sees a valid session and makes the transfer.

The attacker never sees the response, and doesn't need to: the transfer has already happened.

Step 3 assumes the browser attaches the cookie to a cross-site POST. With `SameSite=Lax` or `Strict` it won't. The attack still works against cookies set with `SameSite=None`, against cookies with no `SameSite` attribute in Firefox and Safari, and in Chrome during a short window described below. Old sites still have plenty of such cookies, and SameSite doesn't help against a same-site attacker (section 3.4), so the other defenses below still matter.

### 4.2 Why it works

The same-origin policy stops `evil.test` from *reading* responses from the bank. It doesn't stop the browser from *sending* requests there. HTML forms could post to any site long before JavaScript existed, and the web still depends on that.

### 4.3 Defense, in layers

**1. Make GET requests safe.** `SameSite=Lax` still sends cookies on top-level GET navigations, so `GET /account/delete?confirm=yes` is exploitable with a plain link. This is the security reason behind the "safe methods have no side effects" rule in [main guide §2.2](http-guideline-for-web-developers.md#22-uniform-interface-methods-status-codes-headers).

**2. Set `SameSite=Lax` or `Strict` explicitly on session cookies.** Chrome and Edge treat cookies without a `SameSite` attribute as `Lax`, but Firefox and Safari don't, so always set the attribute. Chrome also has a temporary exception: a cookie *without* the attribute is still sent on cross-site top-level POSTs for two minutes after it is set. An explicit attribute avoids that.

**3. Check where the request came from.** Modern browsers send headers that page scripts can't forge:

- `Sec-Fetch-Site`: `same-origin`, `same-site`, `cross-site`, or `none` (the user typed the URL or used a bookmark). For state-changing requests, allow `same-origin` and `none` and reject the rest. Rejecting only `cross-site` would still let a compromised sibling subdomain through, because its requests are `same-site` (section 3.4). Allow `same-site` only if your own subdomains really need to call this endpoint. This approach is called a Fetch Metadata resource isolation policy.
- `Origin`: sent on every request that isn't a `GET` or `HEAD` (same-origin or cross-origin), and on CORS requests. It isn't sent on plain cross-origin GETs such as images, scripts, or link navigations, and it can be `null` in some privacy-sensitive cases (section 6.3). Reject state-changing requests whose `Origin` isn't one of yours.

Use `Sec-Fetch-Site` when present, and fall back to the `Origin` check when it's missing (older browsers, non-browser clients).

Remember section 1: a direct client can send any `Origin` it likes. That doesn't matter here, because CSRF needs the *victim's* browser, and the browser sets these headers truthfully.

**4. Use CSRF tokens for defense in depth**, especially if you must support old browsers or `SameSite=None` cookies:

- *Synchronizer token:* the server stores a random token in the session and puts it in every form. A request is valid only if it includes the token. The attacker's page can't read your page, so it can't learn the token.
- *Signed double-submit cookie:* for stateless setups. The token is sent both in a cookie and in a header or form field, and the server checks that they match. The token must be an HMAC over the **user's session ID** plus a random value, and the server must check that it belongs to the current session. Without that binding, the attacker can get a validly signed token for *their own* session and toss it into the victim's browser as a cookie (3.4), and the two copies will match. Unsigned double-submit has the same weakness.

Most frameworks include one of these. Turn it on rather than writing your own.

**5. JSON APIs aren't automatically safe.** A cross-site page can send any body it likes with `Content-Type: text/plain`, and no CORS preflight is needed for that (section 6.2). The simplest way:

```js
// On evil.test
fetch("https://api.example.com/users", {
  method: "POST",
  mode: "no-cors",           // don't need to read the response
  credentials: "include",    // attach the victim's cookies, if SameSite allows it
  headers: { "Content-Type": "text/plain" },
  body: JSON.stringify({ role: "admin" }),
});
```

The same works without JavaScript, using a form with `enctype="text/plain"`. That encoding sends `name=value` followed by a line break, so the attacker splits the JSON across the name and value:

```html
<form action="https://api.example.com/users" method="POST" enctype="text/plain">
  <input name='{"role":"admin","x":"' value='"}'>
</form>
```

This sends `{"role":"admin","x":"="}` followed by a line break, which JSON parsers accept.

If your server parses the body as JSON whatever the `Content-Type`, the attack works, as long as the session cookie is sent (see the note under 4.1). **Reject request bodies that aren't JSON by media type.** Parse the `Content-Type` header rather than comparing strings: accept `application/json` with or without parameters such as `; charset=utf-8`, and `application/*+json` if you use types like `application/problem+json`. Reject everything else with `415 Unsupported Media Type`. A cross-site page can only send `application/json` after a CORS preflight, and your CORS policy decides whether that is allowed.

**6. Don't forget login CSRF.** An attacker can log the victim into the *attacker's* account. The victim then saves a card or uploads private files into an account the attacker can read. Protect the login form like any other form.

### 4.4 Check it yourself

```bash
# A state-changing request with a foreign Origin should be rejected (403)
curl -si -X POST https://example.com/api/settings \
  -H 'Origin: https://evil.test' -H 'Sec-Fetch-Site: cross-site' \
  -H 'Cookie: __Host-session=<your test session>' \
  -H 'Content-Type: application/json' -d '{}' | head -1

# A JSON endpoint should reject text/plain (415), even for a logged-in user
curl -si -X POST https://example.com/api/settings \
  -H 'Cookie: __Host-session=<your test session>' \
  -H 'Content-Type: text/plain' -d '{}' | head -1
```

Send a valid test session in both checks. Without it, the server answers `401` before it ever looks at `Origin` or `Content-Type`, and you can't tell whether the check you wanted to test is working.

These checks test your server's logic, not the browser. `curl` sends `Sec-Fetch-Site` only because you told it to. A real browser sets it automatically and pages can't change it.

---

## 5. Tokens and JWTs

*Attackers: direct client, cross-site attacker (through XSS).*

A bearer token works like cash: whoever holds it can use it. The `Authorization: Bearer ...` header carries no proof that the sender is the person the token was issued to.

**Sender-constrained tokens** fix this. With **DPoP** (RFC 9449), the client creates a key pair and the token is bound to its public key. Every request carries a short signed proof (a `DPoP` header) made with the private key, covering the method, the URL, and a timestamp. A stolen token is useless without the private key, which a browser can keep as a non-extractable WebCrypto key. **mTLS-bound tokens** (RFC 8705) do the same with a client certificate and suit server-to-server calls. Consider them for high-value APIs.

### 5.1 What a JWT is, and what it isn't

A JWT is three base64url-encoded parts: `header.payload.signature`. The header names the signing algorithm, the payload holds claims (`sub`, `exp`, …), and the signature proves the issuer created it.

- **It isn't encrypted.** Anyone can decode the payload, so don't put secrets or personal data in it. (Encrypted JWTs exist, as JWE, but are rarely used.)
- **It can't be revoked** before `exp` unless you check a denylist, which is a shared store again (see [main guide §2.1](http-guideline-for-web-developers.md#21-statelessness)).

### 5.2 Attacks on JWT validation

**`alg: none`.** The attacker changes the header to `{"alg":"none"}`, edits the payload (`"role":"admin"`), and removes the signature. Libraries that took the algorithm from the token used to accept this.

**Algorithm confusion.** The server signs with RS256: a private key signs, and a public key verifies. The attacker takes the *public* key, which is often published at a JWKS URL, changes the header to `HS256` (an HMAC algorithm with a shared secret), and signs the token with the public key used as the HMAC secret. A library that picks the algorithm from the token header verifies the HMAC with the same public key, and the forged token passes.

**Header-supplied keys.** The `jku`, `x5u`, and `jwk` headers can point to or contain a verification key. If the server trusts them, the attacker supplies their own key. The `kid` (key ID) header has been used for path traversal and SQL injection when servers used it to load keys from disk or a database without validation.

**Defense** (also in RFC 8725, JWT Best Current Practices):

- Configure the **allowed algorithms on the server** and never read them from the token.
- Use a maintained library, and call its *verify* function, not its *decode* function.
- Check `exp`, `nbf`, `iss` (the expected issuer), and `aud` (that this token is meant for *your* service). Without `aud`, a token issued for another service of the same identity provider works against yours.
- Load keys only from your configured JWKS URL. Ignore `jku`, `x5u`, and `jwk` in the token header.
- Keep access tokens short-lived (5–15 minutes) and use refresh tokens, which you *can* revoke because you check them on the server.
- **Rotate refresh tokens:** each use returns a new refresh token and invalidates the old one. If an old token is ever used again, someone has a copy. Revoke the whole token family and make the user log in again. RFC 9700 (the OAuth 2.0 Security Best Current Practice) requires either rotation or sender-constraining for refresh tokens issued to browser apps and other public clients.

### 5.3 Where to keep tokens in a browser

| Storage | Risk | Notes |
|---|---|---|
| `localStorage` / `sessionStorage` | Any XSS bug can read the token and send it to the attacker, who can use it from anywhere until it expires | Simple, but one XSS bug means stolen accounts |
| JavaScript memory | XSS can't read a token that is out of its reach, but it can do what your own code does: call the refresh endpoint (the refresh cookie is sent automatically) and take away a fresh access token | Usually paired with a refresh token in an `HttpOnly` cookie. Lost on page reload. Less exposed than `localStorage`, but not by as much as it looks. |
| `HttpOnly` cookie | JavaScript can't read it. You now need CSRF protection (section 4). | A good choice for first-party web apps: XSS can't read the credential, and SameSite plus `Origin` checks handle CSRF |
| Server side (Backend for Frontend) | The browser only holds an `HttpOnly` session cookie for your BFF server, which holds the OAuth tokens and calls APIs for the user | Recommended by the IETF's OAuth guidance for browser-based apps; keeps tokens out of the browser entirely |

No storage option makes XSS harmless. An attacker running script in your page can act as the user as long as the page is open. Storage choice only decides whether they can also take the credential away and keep using it later. Preventing XSS (output encoding, CSP, section 17) still matters most.

### 5.4 Never put tokens in URLs

A token in a query string (`?access_token=...`) leaks into:

- server, proxy, and CDN access logs
- browser history and synced bookmarks
- the `Referer` header. The default `Referrer-Policy` (`strict-origin-when-cross-origin`) sends other sites only your origin, without the path or query string. The full URL, token included, still goes out on same-origin requests (into your own logs and analytics), from pages that set a looser policy such as `unsafe-url` or `no-referrer-when-downgrade`, and from old clients
- screenshots and copied links

If a URL must carry a credential, for example a download link, make it single-use, valid for seconds, and limited to one resource. Pre-signed storage URLs work this way.

---

## 6. CORS and the same-origin policy

*Attacker: cross-site attacker.*

### 6.1 What the same-origin policy actually blocks

An *origin* is scheme + host + port: `https://app.example.com:443`. Scripts from one origin can **send** many kinds of requests to another origin, but they can't **read the response**, unless the other origin allows it with CORS.

So CORS is a way to *relax* the same-origin policy. It never adds protection, and it doesn't control who may send requests. A server that wants to refuse a request has to refuse it itself, with authentication and the CSRF defenses above.

### 6.2 Simple requests and preflight

- **Simple requests** are sent straight away. A request is simple when its method is `GET`, `HEAD`, or `POST`, and it only uses "CORS-safelisted" headers: `Accept`, `Accept-Language`, `Content-Language`, and `Content-Type` with one of `application/x-www-form-urlencoded`, `multipart/form-data`, or `text/plain` (with limits on value length). Anything else makes it non-simple. For a simple request, the browser checks the CORS headers only after the response arrives, to decide whether the script may read the response. **The server has already processed the request by then.** That is why CORS doesn't stop CSRF.
- **Other requests** (`PUT`, `DELETE`, `application/json`, an `Authorization` header, custom headers) trigger a **preflight**: an `OPTIONS` request asking for permission first. The real request is sent only if the server's answer allows it. The browser caches the answer for `Access-Control-Max-Age` seconds. Without the header the default is 5 seconds, and browsers cap larger values (Chrome at 2 hours), so a very large value doesn't buy anything.

```mermaid
sequenceDiagram
    participant P as Script on evil.test
    participant B as Victim's browser
    participant S as api.example.com
    Note over P,S: Simple request: sent first, checked afterwards
    P->>B: fetch POST, Content-Type text/plain
    B->>S: POST with the victim's cookies
    Note over S: Server processes it. The change has already happened.
    S->>B: Response without Access-Control-Allow-Origin
    B--xP: Script isn't allowed to read the response
    Note over P,S: Non-simple request: the browser asks first
    P->>B: fetch PUT, Content-Type application/json
    B->>S: OPTIONS preflight, no cookies
    S->>B: No matching CORS headers
    B--xP: Error. The PUT is never sent.
```

A preflight never carries cookies or `Authorization`, so don't require authentication on `OPTIONS`. Also don't return anything sensitive in the preflight response.

### 6.3 Common misconfigurations

**Reflecting any `Origin` together with credentials:**

```
Access-Control-Allow-Origin: https://evil.test      ← copied from the request
Access-Control-Allow-Credentials: true
```

Browsers don't allow `*` together with credentials, so developers sometimes "fix" the error by echoing back whatever `Origin` arrived. That lets *any* site make credentialed requests to your API and read the responses: every logged-in user's data is exposed to every website they visit.

**Trusting `Origin: null`.** Sandboxed iframes, `file://` pages, and some redirects send `Origin: null`. An attacker can produce it on purpose with `<iframe sandbox="allow-scripts" srcdoc="...">`. Never put `null` on the allowlist.

**Weak matching.** Checking `origin.endsWith("example.com")` also matches `evil-example.com`. Checking `origin.startsWith("https://example.com")` matches `https://example.com.evil.test`. Compare against an exact list of full origins.

**Trusting all subdomains.** Allowing `*.example.com` means an XSS bug or takeover on any subdomain can read your API (see 3.4).

**Forgetting `Vary: Origin`.** If you return different `Access-Control-Allow-Origin` values for different origins, add `Vary: Origin`. Otherwise a cache may store the response with one origin's header and serve it to requests from another. Send `Vary: Origin` on *every* response from that endpoint, including responses to requests from origins you don't allow and requests with no `Origin` at all. Otherwise the cache can store the version without CORS headers and serve it to your allowed origins, which then break.

### 6.4 A correct setup

```
# Only if the request's Origin exactly matches an entry in your allowlist:
Access-Control-Allow-Origin: https://app.example.com
Access-Control-Allow-Credentials: true
Vary: Origin

# Preflight responses additionally:
Access-Control-Allow-Methods: GET, POST, PUT, DELETE
Access-Control-Allow-Headers: Content-Type, Authorization
Access-Control-Max-Age: 600
```

For a public API that uses no cookies (for example, API keys in a header), `Access-Control-Allow-Origin: *` without credentials is fine and simpler.

### 6.5 Check it yourself

```bash
# A foreign origin must not be echoed back. Uses GET, not HEAD (-I), because some
# APIs don't route HEAD or add CORS headers only to GET responses.
curl -s -o /dev/null -D - https://api.example.com/me \
  -H 'Origin: https://evil.test' | rg -i '^(access-control|vary)'

# Neither must null
curl -s -o /dev/null -D - https://api.example.com/me \
  -H 'Origin: null' | rg -i '^access-control'

# The preflight must not allow a foreign origin either
curl -si -X OPTIONS https://api.example.com/me \
  -H 'Origin: https://evil.test' \
  -H 'Access-Control-Request-Method: PUT' | rg -i '^(HTTP|access-control)'
```

If you see `Access-Control-Allow-Origin: https://evil.test` or `null` together with `Access-Control-Allow-Credentials: true`, that is a vulnerability.

---

## 7. Methods and routing

*Attackers: cross-site attacker, direct client.*

### 7.1 Unsafe GET

A `GET` that changes state can be triggered by a link, an `<img>` tag, a prefetch, a link-preview bot in a chat app, or a crawler. In 2005, Google Web Accelerator prefetched links in web apps and deleted data through "delete" links. Today the same happens with chat apps that unfurl links. Use GET only for reads. Use POST, PUT, or DELETE, with CSRF protection, for changes.

### 7.2 Method override headers

Some frameworks let a `POST` act as another method through `X-HTTP-Method-Override: DELETE`, `X-HTTP-Method`, or a `_method` form field. These exist for old clients that can only send GET and POST.

**The risk:** your gateway or WAF allows `POST /users/42` and blocks `DELETE /users/42`. The application sees the override header and runs the delete. Different layers of your stack disagree about which method the request uses.

**Defense:** turn off method override unless you need it. If you need it, check authorization *after* applying the override, in the application.

### 7.3 HEAD and authorization rules

Many frameworks answer `HEAD` by running the `GET` handler and discarding the body. If an authorization rule is written as "require admin for `GET /admin/*`", a `HEAD` request may skip the rule but still run the handler, including any side effects. Write authorization rules for all methods by default, and allow specific methods as exceptions.

### 7.4 TRACE

`TRACE` echoes the request back, including headers. Combined with old browser bugs it allowed reading `HttpOnly` cookies (Cross-Site Tracing). Modern browsers block `TRACE` from scripts, but there is no reason to support it. Disable it on servers and proxies.

### 7.5 Path normalization differences

Your reverse proxy blocks `/admin`, and your application serves `/admin`. The attacker asks for:

- `/ADMIN` (if one layer is case-insensitive)
- `/%61dmin` (URL-encoded `a`)
- `//admin` or `/./admin`
- `/public/..%2fadmin`
- `/admin;foo` or `/public/..;/admin` (path parameters, which Java servlet containers like Tomcat strip)

If the proxy and the application normalize paths differently, one of these will pass the proxy's check and still reach the admin handler.

**Defense:** enforce authorization **in the application**, which sees the path the way it routes it. Treat path rules at the proxy as an extra layer, not the only one. Reject requests with encoded slashes or dot segments at the edge if you don't need them.

### 7.6 Check it yourself

```bash
# TRACE should be refused (405 or 501), not echo your request back
curl -si -X TRACE https://example.com/ | head -1

# Method override: should NOT delete anything. Use a test resource in staging.
curl -si -X POST https://staging.example.com/api/items/test-123 \
  -H 'X-HTTP-Method-Override: DELETE' \
  -H 'Cookie: __Host-session=<test session>' | head -1

# HEAD on a protected path without credentials should get the same 401/403 as GET
curl -sI https://example.com/admin/ | head -1
curl -s -o /dev/null -w '%{http_code}\n' https://example.com/admin/

# Path tricks: each should be blocked like /admin itself
curl -s -o /dev/null -w '%{http_code}\n' 'https://example.com/%61dmin'
curl -s -o /dev/null -w '%{http_code}\n' --path-as-is 'https://example.com/public/..;/admin'
```

`--path-as-is` stops `curl` from cleaning up the `..` itself before sending.

---

## 8. Caching

*Attackers: direct client, neighbor.*

Caches save your origin enormous amounts of work (see [main guide §4.1](http-guideline-for-web-developers.md#41-caching-start-here)), because they store one response and serve it to many users. Caching attacks get the cache to store a response that should never be shared: one meant for a single user, or one built from the attacker's input.

### 8.1 Leaking private responses

**The mistake:** `/api/me` returns the logged-in user's profile with `Cache-Control: max-age=60` and no `private`. A CDN stores the first user's profile and serves it to everyone for 60 seconds.

**Defense:**

- Responses that depend on who is logged in: `Cache-Control: private` (browser only) or `no-store` (not stored anywhere).
- Make sure the CDN doesn't cache responses that contain `Set-Cookie`. CDNs handle this differently, so check yours. A cached `Set-Cookie` hands one user's session to everyone.
- Treat "the CDN caches everything by default" as a risk. Allowlist the paths you want cached instead of blocklisting the ones you don't.

### 8.2 Web cache poisoning

**The attack:**

1. Your application builds absolute URLs from the `X-Forwarded-Host` header, for example to load a script:

   ```html
   <script src="https://{X-Forwarded-Host}/static/app.js"></script>
   ```

2. The CDN builds its cache key from the `Host` header and the path. It ignores `X-Forwarded-Host`: the header is *unkeyed*.
3. The attacker sends:

   ```
   GET / HTTP/1.1
   Host: example.com
   X-Forwarded-Host: evil.test
   ```

4. The application renders `<script src="https://evil.test/static/app.js">`. The CDN stores this response under the key for `example.com/`.
5. Every visitor to the home page now loads the attacker's script, until the cache entry expires.

```mermaid
sequenceDiagram
    participant A as Attacker
    participant C as CDN cache
    participant O as Origin
    participant V as Normal visitor
    A->>C: GET / with X-Forwarded-Host set to evil.test
    Note over C: Cache key is Host + path. The header isn't part of it. Miss.
    C->>O: GET / with X-Forwarded-Host set to evil.test
    O->>C: Page loading its script from evil.test
    Note over C: Stored under the key example.com/
    V->>C: GET /
    C->>V: Cached page. The visitor runs the attacker's script.
```

**Why it works:** the cache and the application disagree about which inputs matter. The application uses an input that isn't part of the cache key, so the attacker's request and a normal user's request get the same cache entry but should have produced different responses.

Other unkeyed inputs that have been used for poisoning: `X-Forwarded-Scheme` (causing redirect loops), `X-Original-URL` and `X-Rewrite-URL` (path overrides in some frameworks), and query parameters the CDN strips from the key, such as `utm_*`, but the application reflects into the page.

**Defense:**

- Don't let request headers affect the response unless they are part of the cache key. Take your public host name from configuration, not from request headers.
- Strip `X-Forwarded-*` and similar headers from client requests at the edge, and let the edge set them itself (section 9).
- If a header has to affect the response, add it to the cache key or to `Vary`.
- Don't reflect query parameters that the CDN excludes from the cache key.

### 8.3 Web cache deception

**The attack:**

1. The CDN caches every URL ending in `.css`, `.js`, or `.png`, based only on the file extension.
2. The application ignores extra path segments: `/account/settings/x.css` is handled like `/account/settings`.
3. The attacker sends the victim a link to `https://example.com/account/settings/x.css`.
4. The victim's request returns their account page, with personal data and maybe a CSRF token. The CDN caches it because of `.css`.
5. The attacker opens the same URL and gets the victim's cached page.

**Defense:**

- Configure the CDN to cache based on the origin's `Cache-Control` header, not on file extensions.
- Return `404` for paths that don't exactly match a route, rather than matching loosely.
- Send `Cache-Control: no-store` or `private` on every authenticated response, so the CDN won't cache it even if a URL looks static.

### 8.4 Check it yourself

```bash
# Does an unkeyed header get reflected? Use a cache-buster so you don't poison real users.
curl -s 'https://example.com/?cb=12345' -H 'X-Forwarded-Host: evil.test' | rg -c 'evil\.test'

# Does an authenticated page come back with private/no-store?
curl -sI https://example.com/account -H 'Cookie: __Host-session=<test session>' | rg -i cache-control
```

Always add a unique query parameter (a "cache buster") when testing for poisoning, so the poisoned entry can't be served to real users.

---

## 9. Host and forwarding headers

*Attacker: direct client.*

### 9.1 Host header injection

**The attack (password reset poisoning):**

1. The application builds the reset link from the request's `Host` header: `https://{Host}/reset?token=...`.
2. The attacker requests a password reset for the victim's email address, sending `Host: evil.test`.
3. The victim receives a genuine email from your domain with a link to `https://evil.test/reset?token=...`.
4. When the victim clicks it, the token goes to the attacker, who resets the password.

**Defense:**

- Build absolute URLs from a configured base URL, never from `Host` or `X-Forwarded-Host`.
- Have the proxy reject requests whose `Host` isn't one of your domains. In nginx, add a `default_server` block that catches every unknown name. For plain HTTP, `return 444;` closes the connection without a response. For HTTPS, also set `ssl_reject_handshake on;` (nginx 1.19.4 and later) so the server refuses the TLS handshake instead of presenting your certificate first. Many frameworks also have a setting for allowed host names (Django's `ALLOWED_HOSTS`, for example).

### 9.2 X-Forwarded-For and client IP addresses

When requests pass through proxies, the application sees the proxy's IP address. Proxies append the client's address to `X-Forwarded-For` (or the standard `Forwarded` header, RFC 7239):

```
X-Forwarded-For: <what the client sent>, <client IP seen by proxy 1>, <IP seen by proxy 2>
```

**The attack:** the client sends its own `X-Forwarded-For: 127.0.0.1`. If the application uses the *leftmost* value, the attacker chooses their IP address. That defeats rate limits (a new fake IP per request), IP allowlists ("admin only from the office network"), and audit logs.

**Defense:**

- Read the client IP from the **right**: skip the addresses of proxies you control, and the first address that isn't yours is the client. Everything to the left of it came from the client and can be fake.
- Configure this in one place, such as nginx's `real_ip` module or your framework's trusted-proxy setting, with an explicit list of proxy addresses.
- If the app is reachable directly, bypassing the proxy, the attacker can send any header they want. Make sure your origin servers accept traffic only from your proxies or CDN.

### 9.3 Headers your infrastructure sets

The same logic applies to every header your edge adds for the backend: `X-Forwarded-Proto`, `X-User-Id` or `X-Authenticated-User` from an auth gateway, `X-Internal-Request`, and so on.

**The attack:** the client sends `X-User-Id: 1` itself. If the gateway adds its own value without removing the client's, or if the backend can be reached without going through the gateway, the backend trusts the forged value.

**Defense:** at the edge, **delete** every incoming header with a name your infrastructure uses, and then set it yourself. Also authenticate the gateway-to-backend connection (mTLS, or a network policy that only allows the gateway).

**Hop-by-hop header abuse:** HTTP/1.1 lets a client list header names in `Connection:` so that proxies remove them before forwarding (`Connection: close, X-Forwarded-For`). Some proxies did exactly that and removed headers the backend relied on. Modern proxies protect their own headers, but it is worth testing yours.

### 9.4 DNS rebinding

*Attacker: cross-site attacker.*

Services that only listen on `localhost` or an internal network often skip authentication: a development server on `localhost:8080`, a router's admin page, an internal dashboard on `10.0.0.5`. The assumption is that only trusted machines can reach them. DNS rebinding breaks that assumption, using the victim's browser as the way in.

**The attack:**

1. The victim visits `http://evil.test:8080`. The attacker's DNS server answers with the attacker's own IP address and a very short TTL (a few seconds). The page loads, with the attacker's script.
2. The attacker's DNS server now changes its answer for `evil.test` to `127.0.0.1`.
3. After the short TTL expires, the script calls `fetch("http://evil.test:8080/api/secrets")`. The browser looks up `evil.test` again, gets `127.0.0.1`, and sends the request to the service on the victim's own machine.
4. To the browser this is a same-origin request: same scheme, same host name, same port. So the script can read the response and send it home.

```mermaid
sequenceDiagram
    participant B as Victim's browser
    participant D as Attacker's DNS server
    participant E as Attacker's web server
    participant L as Local service on port 8080
    B->>D: Where is evil.test?
    D->>B: 198.51.100.7, TTL 1 second
    B->>E: GET http://evil.test:8080/
    E->>B: Page with the attacker's script
    Note over D: Answer for evil.test changes to 127.0.0.1
    B->>D: Where is evil.test? The TTL has expired.
    D->>B: 127.0.0.1
    B->>L: Script fetches /api/secrets, Host is evil.test:8080
    L->>B: Secrets
    Note over B: Same origin as the page, so the script may read them
    B->>E: Script sends the secrets to the attacker
```

**Why it works:** the same-origin policy compares host *names*, not IP addresses. The request still says `Host: evil.test:8080`. The local service gets a request that came from the victim's own machine, so it trusts it.

**Defense:**

- **Check the `Host` header** (section 9.1). A local or internal service that accepts only `Host: localhost:8080` or its real internal name rejects the rebound request, because it says `Host: evil.test:8080`. Many development servers (webpack-dev-server, Vite) do this by default now.
- **Require authentication even on internal and local services.** Network location isn't identity.
- Binding the service to `127.0.0.1` doesn't help: the browser is on the same machine.
- Chrome has been adding restrictions on public websites sending requests to private and local network addresses, with a permission prompt. Treat this as an extra layer: it isn't in every browser, and its details have changed several times.

### 9.5 Check it yourself

```bash
# An unknown Host should be rejected (connection closed, 400, or 421), not served
curl -si https://example.com/ -H 'Host: evil.test' | head -1

# Does your app trust a client-supplied X-Forwarded-For?
# Send a fake value, then check which IP your logs or rate limiter recorded.
curl -s -o /dev/null https://example.com/ -H 'X-Forwarded-For: 203.0.113.99'

# Does an infrastructure header pass through from the client? Use a debug endpoint in staging
# that echoes the identity the backend saw.
curl -s https://staging.example.com/debug/whoami -H 'X-User-Id: 1'
```

In the first check, `curl` still sends `example.com` in the TLS handshake (SNI) and only changes the HTTP `Host` header. That is exactly what an attacker does.

---

## 10. Header injection and open redirects

*Attackers: direct client, cross-site attacker.*

### 10.1 Response splitting (CRLF injection)

If user input ends up in a response header unescaped, as in `Location: /lang/{input}`, an input containing `\r\n` ends the header early, and the attacker can add their own headers (`Set-Cookie: ...`) or even a body. Modern frameworks and HTTP libraries reject CR and LF in header values. Make sure yours does, and never build raw header strings by hand.

The same applies to `Content-Disposition`. A filename like `report"; filename=evil.html` can change how the browser saves the file. Encode filenames as RFC 6266 describes: `filename*=UTF-8''...` with percent-encoding.

### 10.2 Open redirects

`https://example.com/login?next=https://evil.test/fake-login`

After login, the app redirects to `next`. The phishing link starts with your real domain, so the user trusts it. Open redirects are also used to steal OAuth codes when a redirect URI is validated too loosely.

**Why simple string checks fail:** browsers treat `//evil.test` and `/\evil.test` as links to *another host*. They also remove tab and newline characters while parsing a URL, so `/%09/evil.test` (a tab between the slashes, once decoded) becomes `//evil.test`. A check like "starts with exactly one `/`" passes it.

**Defense:**

- Best: don't put URLs in the parameter at all. Map allowed destinations to IDs (`?next=settings`).
- Otherwise, parse the value the way a browser would and compare origins:

  ```js
  const base = new URL("https://example.com");
  let target = new URL(next, base);        // resolves relative paths the browser's way
  if (target.origin !== base.origin) {
    target = new URL("/", base);           // fall back to a safe default
  }
  ```

  Use the same URL parser as browsers (the WHATWG URL standard): the built-in `URL` class in JavaScript, or a library that follows that standard in other languages.

### 10.3 Check it yourself

```bash
# Each should redirect to your own site, never to evil.test
curl -sI 'https://example.com/login?next=//evil.test' | rg -i '^location'
curl -sI 'https://example.com/login?next=/%5Cevil.test' | rg -i '^location'
curl -sI 'https://example.com/login?next=/%09/evil.test' | rg -i '^location'

# A CRLF in a parameter must not create a new header
curl -sI 'https://example.com/lang/en%0d%0aSet-Cookie:%20injected=1' | rg -i '^set-cookie'
```

---

## 11. Request smuggling

*Attacker: direct client.*

[Main guide §2.4](http-guideline-for-web-developers.md#24-text-based-framing) describes request smuggling briefly. This section shows how it works.

### 11.1 The setup

A front-end proxy (CDN, load balancer) and a back-end server share one connection and send many users' requests over it. Both must agree exactly where each request ends. HTTP/1.1 gives two ways to say it:

- `Content-Length: 13`: the body is 13 bytes.
- `Transfer-Encoding: chunked`: the body is in chunks, each prefixed with its size, and ends with a zero-size chunk.

If a request carries both and the two servers believe different headers, they split the byte stream at different points. RFC 9112 says what a correct server does with such a request: `Transfer-Encoding` wins, and the server closes the connection after responding (or rejects the request outright). In the attack below, one of the two servers breaks that rule, so it isn't just a difference of opinion: one side has a bug.

### 11.2 The attack (CL.TE)

The front end uses `Content-Length`. The back end uses `Transfer-Encoding`.

```
POST / HTTP/1.1
Host: example.com
Content-Length: 13
Transfer-Encoding: chunked

0

SMUGGLED
```

1. The front end reads 13 bytes of body (`0\r\n\r\nSMUGGLED`) and forwards the whole thing as one request.
2. The back end reads chunked encoding. The `0` chunk ends the body. The remaining `SMUGGLED` stays in its buffer, and it treats it as the **start of the next request**.
3. The next request on that connection, from another user, gets appended to `SMUGGLED`. The back end now reads:

   ```
   SMUGGLEDPOST /account HTTP/1.1
   Host: example.com
   Cookie: session=<victim's cookie>
   ...
   ```

   This exact text is just an invalid request, but it shows the mechanism: the attacker wrote the beginning of a request, and the victim's request, cookies included, supplies the rest.

The same bytes, split two ways:

```mermaid
flowchart TB
    subgraph FE["Front end trusts Content-Length: 13"]
        direction LR
        f1["POST / and its headers"] --- f2["0, CRLF, CRLF, SMUGGLED<br/>all 13 bytes are the body"]
    end
    subgraph BE["Back end trusts Transfer-Encoding: chunked"]
        direction LR
        b1["POST / and its headers"] --- b2["0, CRLF, CRLF<br/>the zero chunk ends the body"] --- b3["SMUGGLED<br/>left over in the buffer"]
    end
    subgraph NX["What the back end reads next"]
        direction LR
        n1["SMUGGLED<br/>written by the attacker"] --- n2["POST /account HTTP/1.1<br/>Cookie: victim's session<br/>sent by the victim"]
    end
    FE -->|"forwarded as one request"| BE
    BE -->|"next request on the same connection"| NX
```

In real attacks the smuggled prefix is a complete request line, such as `GET /admin HTTP/1.1` followed by a header that swallows the victim's request line. Possible results: bypassing front-end access controls, stealing other users' requests and cookies, poisoning caches, and delivering responses to the wrong users.

Variants: **TE.CL** (the reverse), **TE.TE** (both support chunked, but one can be tricked into ignoring an oddly written header such as `Transfer-Encoding: xchunked` or `Transfer-Encoding : chunked`).

### 11.3 HTTP/2 downgrade smuggling

HTTP/2 frames carry their own lengths, so the ambiguity disappears between client and edge. But many edges forward to the back end over HTTP/1.1, and to do that they convert HTTP/2 into HTTP/1.1 text. If the edge copies a `content-length` or `transfer-encoding` header from the HTTP/2 request without checking it against the actual frame length (H2.CL, H2.TE), or copies header values that contain `\r\n`, the attacker gets the same desync on the HTTP/1.1 side.

### 11.4 Newer variants

Researchers keep finding new ways for two parsers to disagree:

- **CL.0:** the back end ignores `Content-Length` on some endpoints (often static files or redirects), so the whole body is read as the next request.
- **Client-side desync (2022):** the desync happens between the victim's *browser* and a single server, so no front-end proxy is needed. A page on another site makes the victim's browser send a request that leaves bytes on its own connection.
- **`Expect` and early-response tricks:** servers that answer before reading the body (for example on `Expect: 100-continue` or an early error) can leave the body in the buffer to be read as a new request.

They share one root cause: HTTP/1.1 between proxies and servers, where every hop must find message boundaries in a text stream. That is why the first defense below is to remove HTTP/1.1 from the hops you control.

### 11.5 Defense

- Use HTTP/2 or HTTP/3 **end to end**, including edge to origin, where your stack supports it.
- Configure the front end to **reject** ambiguous requests: both `Content-Length` and `Transfer-Encoding`, several `Content-Length` values, malformed `Transfer-Encoding`, CR or LF inside header values. RFC 9112 allows rejecting these, and modern proxies do it by default. Don't turn on "lenient parsing" options.
- Keep proxies and servers updated. Most smuggling vulnerabilities are parser bugs in one particular proxy or server, fixed in a patch release.
- Make sure *every* hop rejects ambiguous messages, not just the edge. Then test the actual combination you run, because a vulnerability usually needs two products that disagree.

### 11.6 Check it yourself

Don't send hand-crafted smuggling requests to production: a successful test corrupts other users' requests. Run a scanner made for this, such as the HTTP Request Smuggler extension for Burp Suite, against a staging environment with the same CDN, load balancer, and server setup as production. What you *can* check safely is whether the front end rejects a request with both headers:

```bash
# 400 is the strictest answer. A 200 is allowed by RFC 9112 if the server used
# Transfer-Encoding and closed the connection, so it doesn't prove a vulnerability,
# but it means you should run the scanner.
printf 'POST / HTTP/1.1\r\nHost: staging.example.com\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n0\r\n\r\n' \
  | openssl s_client -quiet -connect staging.example.com:443 -servername staging.example.com 2>/dev/null \
  | head -1
```

---

## 12. Compression attacks

*Attackers: network attacker (with help from the cross-site attacker), direct client.*

### 12.1 CRIME and BREACH: compression leaks secrets through size

Compression replaces repeated text with short references. So if a response contains a secret *and* text the attacker controls, the compressed size shows whether the attacker's text matches part of the secret: a correct guess repeats the secret and compresses better.

**The attack (BREACH):**

1. The page contains a CSRF token, `csrf=a8f3...`, and reflects a search parameter.
2. The attacker's page makes the victim's browser request `/search?q=csrf=a`, then `q=csrf=b`, and so on, while the attacker watches the encrypted traffic size on the network.
3. The guess that makes the response a few bytes smaller is the correct next character. Repeat for each character.

**CRIME** (2012) did the same with TLS-level compression, which is why TLS compression is disabled everywhere and TLS 1.3 removed it. It is also why HPACK and QPACK don't use general-purpose compression: they only reuse whole header values, and they can mark sensitive headers such as `Authorization` and `Cookie` as never-indexed. **BREACH** (2013) targets HTTP response compression and still works today.

**Defense:**

- Mask secrets differently on each response: send the CSRF token XORed with a fresh random value, together with that value. The secret then never appears the same way twice. Django and Rails do this.
- Don't put secrets and reflected user input in the same compressed response. Load secrets through a separate request.
- Rate-limiting and SameSite cookies make the thousands of required requests harder to make.
- Adding random padding to responses only slows the attack down. It doesn't stop it.

### 12.2 Decompression bombs

A 1 MB gzip file can expand to 1 GB. If your server accepts compressed **request** bodies (`Content-Encoding: gzip`) or unpacks uploaded archives, an attacker sends a small request that uses all your memory or disk.

**Defense:** limit the *decompressed* size, not only the received size. Decompress as a stream, count the bytes, and stop at the limit. Turn off compressed request bodies if you don't need them.

### 12.3 Check it yourself

```bash
# Is a page that contains a secret (like a CSRF token) compressed, and does it reflect input?
curl -s -D - -o /dev/null -H 'Accept-Encoding: br, gzip' \
  -H 'Cookie: __Host-session=<test session>' \
  'https://example.com/search?q=reflectme123' | rg -i '^content-encoding'
curl -s -H 'Cookie: __Host-session=<test session>' \
  'https://example.com/search?q=reflectme123' | rg -c 'reflectme123|csrf'

# Does the server accept gzip-compressed request bodies? (415 or 400 if not)
printf '{}' | gzip | curl -s -o /dev/null -w '%{http_code}\n' -X POST \
  https://example.com/api/settings -H 'Content-Encoding: gzip' \
  -H 'Content-Type: application/json' --data-binary @-
```

If the first response is compressed and contains both your reflected string and a token, check that the token value changes on every response (masking, as described above).

---

## 13. Denial of service at the HTTP layer

*Attacker: direct client.*

Network floods are best handled by your CDN or DDoS provider. This section covers attacks where a small number of cheap requests cause expensive work on your side.

### 13.1 Slow clients

- **Slowloris:** open many connections and send request headers a few bytes at a time, never finishing. A server with one thread per connection runs out of threads.
- **Slow POST (R.U.D.Y.):** send complete headers with a large `Content-Length`, then send the body one byte every few seconds.
- **Slow read:** request a large response and read it very slowly, keeping the server's send buffers and connection busy.

**Defense:**

- Set a deadline for reading the full request headers.
- For bodies, a timeout alone isn't enough. nginx's `client_body_timeout`, for example, limits the gap *between two reads*, not the whole body, so a client sending one byte every 50 seconds stays under a 60-second timeout forever. You need a **minimum transfer rate** or a total deadline. Apache's `mod_reqtimeout` has one (`RequestReadTimeout body=10,MinRate=500`). nginx has no minimum body rate, so rely on its event-driven design (a slow connection costs memory, not a thread) plus connection limits per client IP (`limit_conn`).
- Put an event-driven buffering proxy such as nginx or a CDN in front of thread-per-connection application servers. It absorbs slow clients and forwards only complete requests, so the application never waits on a slow client.

### 13.2 HTTP/2-specific attacks

- **Rapid Reset (CVE-2023-44487, 2023):** the client opens a stream and immediately cancels it with `RST_STREAM`, thousands of times per second. Cancelled streams don't count toward the concurrent-stream limit, but the server has already started work on each one. This produced the largest DDoS attacks recorded at the time.
- **CONTINUATION flood (2024):** the client sends a header block that never ends, using `CONTINUATION` frames without the end-of-headers flag. Some servers kept buffering or decoding headers with no limit.
- **HPACK bomb:** the client fills the header table with one large header, then references it thousands of times with one byte each. A small request decodes to a huge header list.

**Defense:** keep server and proxy software patched, since all of these were fixed in mainstream implementations. Set `SETTINGS_MAX_CONCURRENT_STREAMS` (e.g. 100), a maximum header list size, and a limit on resets per connection, and close connections that exceed them.

### 13.3 Range request abuse

`Range: bytes=0-,0-,0-,...` with hundreds of overlapping ranges made Apache build a huge multipart response from a small request ("Apache Killer", CVE-2011-3192). Modern servers limit this, but if you implement range support yourself, limit the number of ranges and reject overlapping ones.

### 13.4 Expensive requests

- **Large bodies and headers:** set a maximum request body size per endpoint (a 1 MB JSON limit for an API that never needs more) and a maximum header size.
- **Parser attacks:** deeply nested JSON (`[[[[...]]]]`), huge numbers, or XML entity expansion ("billion laughs"). Set depth and size limits in your parsers, and turn off XML external entities and DTDs.
- **Regular expressions with catastrophic backtracking (ReDoS):** a pattern like `^(a+)+$` takes exponential time on input like `aaaa…!`. Avoid nested quantifiers on user input, or use a regex engine with linear-time guarantees (RE2, Rust's `regex`).
- **Expensive endpoints:** search, reports, exports, password hashing on login. Authenticate before doing expensive work, rate-limit by cost rather than by request count, and run heavy jobs asynchronously.

### 13.5 Check it yourself

```bash
# An oversized body should be rejected early with 413, not processed
head -c 20000000 /dev/zero | curl -s -o /dev/null -w '%{http_code}\n' -X POST \
  https://staging.example.com/api/settings -H 'Content-Type: application/json' --data-binary @-

# Oversized headers should get 431 or 400
curl -s -o /dev/null -w '%{http_code}\n' https://staging.example.com/ \
  -H "X-Big: $(head -c 100000 /dev/zero | tr '\0' a)"

# Many ranges should be refused or answered with the full file, not a huge multipart response
curl -s -o /dev/null -w '%{http_code} %{size_download}\n' \
  -H 'Range: bytes=0-,0-,0-,0-,0-,0-,0-,0-,0-,0-' https://example.com/large-file.bin
```

For HTTP/2 limits (streams, resets, header list size), use a conformance tool such as `h2spec` against staging rather than writing your own attack traffic.

---

## 14. WebSockets and Server-Sent Events

*Attacker: cross-site attacker.*

### 14.1 Cross-site WebSocket hijacking

**The attack:**

1. Your app opens `wss://example.com/live` and authenticates the connection with the session cookie.
2. The victim visits `evil.test`, whose script runs `new WebSocket("wss://example.com/live")`.
3. The browser sends the handshake to your server **with the victim's cookies**, following normal cookie rules. A handshake started by another site counts as a cross-site request, so this happens only if the session cookie is `SameSite=None`, or has no `SameSite` attribute in Firefox and Safari (section 3.1). The attacker may also be a same-site neighbor (section 3.4), for whom SameSite doesn't apply.
4. Your server accepts it. The attacker's script can now send messages as the victim and **read every message** your server sends back.

**Why it works:** WebSockets aren't covered by CORS. No preflight is sent, and the browser doesn't stop the script from reading responses. Unlike CSRF, this attack can also read data.

**Defense:**

- **Check the `Origin` header** in the handshake against an exact allowlist, and reject anything else with `403`. The browser always sends `Origin` on WebSocket handshakes, and a page can't change it.
- `SameSite=Lax` or `Strict` on the session cookie helps against cross-site pages, but not against a compromised sibling subdomain (same-site). Check `Origin` anyway.
- Alternative: authenticate with a short-lived, single-use ticket. The page fetches it with a normal authenticated request (the same-origin policy stops other sites from reading the response), then passes it in the first WebSocket message or in the URL. A ticket in the URL is acceptable only because it is single-use and expires in seconds.

**Other WebSocket rules:**

- Always use `wss://`, never `ws://`.
- Limit message size and message rate per connection.
- Validate every message like an HTTP request body. Authorization applies to each action, not just to the handshake.
- Connections can last for hours. Recheck authorization periodically, and close connections when the user logs out, the session expires, or permissions change.

### 14.2 Server-Sent Events

The browser's `EventSource` API **can't set request headers**, so you can't send `Authorization: Bearer ...`. Developers then often put the token in the URL (`/events?token=...`), with all the leaks from section 5.4.

**Defense:** authenticate with a cookie (`new EventSource(url, { withCredentials: true })` for cross-origin requests, with matching CORS headers), or use a short-lived single-use ticket as with WebSockets. SSE streams also go through normal CORS rules, so the CORS advice in section 6 applies.

### 14.3 Check it yourself

```bash
# A WebSocket handshake from a foreign Origin should get 403, not "101 Switching Protocols"
curl -si --http1.1 https://example.com/live \
  -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' \
  -H 'Origin: https://evil.test' \
  -H 'Cookie: __Host-session=<test session>' --max-time 5 | head -1
```

Run it again with your real origin to confirm that you do get `101`. Otherwise a `403` might mean the check is broken for everyone.

---

## 15. HTTP/3 and QUIC

*Attackers: network attacker, direct client.*

### 15.1 0-RTT replay

**The attack:**

1. A returning client sends its first request in 0-RTT early data, together with the handshake, encrypted with a key from its previous session: `POST /transfer`.
2. A network attacker records those packets and sends them again to your server, or to another server in your cluster.
3. Early data has no protection against being sent twice. The server can't tell the copy from the original, so the transfer may happen twice.

TLS 1.3 over TCP has the same issue. Servers can try to detect replays, but that is hard across a cluster of servers sharing session tickets.

**Defense:**

- Accept only **safe** requests (`GET`, `HEAD`) in early data. Most CDNs and servers do this by default or offer a setting.
- If a request arrives in early data and isn't safe, respond `425 Too Early`. The client then sends it again after the handshake has completed.
- Proxies that forward early data add `Early-Data: 1` (RFC 8470), so the origin can reject what it isn't sure about.

### 15.2 Amplification and address validation

UDP has no handshake, so an attacker can send packets with a fake source address: the victim's. If a small packet makes your server send a large reply (like a certificate chain), the attacker uses your server to flood the victim.

QUIC limits this by design (RFC 9000):

- The UDP datagrams that carry the client's first (Initial) packets must be padded to at least 1200 bytes.
- Until the client proves it can receive packets at its claimed address, the server may send at most **3 times** the bytes it has received. One 1200-byte datagram in allows at most 3600 bytes out.
- The server can send a **Retry** packet with a token. The client must send the token back, which proves the address is real, at the cost of one extra round trip. Servers usually turn this on under load or attack.

**What this means for you:** the server's first flight includes the whole certificate chain. A chain with RSA certificates plus the rest of the handshake can exceed 3600 bytes, so the server has to stop and wait for the client, adding a round trip to every new connection. Keep chains short, use ECDSA certificates (smaller than RSA), and turn on certificate compression if your server supports it.

### 15.3 Connection migration

When a client's address changes, QUIC first validates the new path (with `PATH_CHALLENGE` and `PATH_RESPONSE` frames) before sending much data there. This stops an attacker from redirecting a connection's traffic at a victim. It is handled by the QUIC stack and needs no configuration, but it is one reason to use a mature QUIC implementation rather than an experimental one.

### 15.4 Visibility

QUIC encrypts almost all transport metadata. Firewalls, IDS systems, and DDoS filters that inspect TCP see much less. If your security monitoring relies on inspecting traffic in the network, plan for collecting that data at the endpoint (server logs, qlog) instead.

### 15.5 Check it yourself

```bash
# Does the server accept 0-RTT, and for which methods? Check your CDN or server
# configuration first: most expose a setting such as "0-RTT: on/off" or nginx's ssl_early_data.

# Does the server advertise HTTP/3, and does it work? (needs a curl built with HTTP/3)
curl -sI https://example.com | rg -i '^alt-svc'
curl -sI --http3-only https://example.com | head -1
```

Testing replay protection needs a QUIC-aware tool that can capture and resend early data. Do it in staging, and check that a replayed `POST` gets `425 Too Early`.

---

## 16. Idempotency keys and rate limits

*Attacker: direct client.*

### 16.1 Idempotency keys

[Main guide §4.4](http-guideline-for-web-developers.md#44-retries-idempotency-and-retry-storms) recommends idempotency keys so clients can retry `POST` safely. Done carelessly, they create new problems. The status codes below follow the IETF draft for the `Idempotency-Key` header.

- **Scope keys per user** (and per endpoint): store `(user_id, key)`, not `key` alone. Otherwise user B, sending a key that user A already used, receives *user A's* stored response, which may contain user A's data.
- **Check that a reused key comes with the same request.** Store a hash of the request body with the key. If the key arrives again with a different body, return `422 Unprocessable Content` rather than replaying a result for a different request.
- **Handle concurrent duplicates.** If the second request arrives while the first is still running, return `409 Conflict`. Don't run both.
- **Require the key** where the endpoint depends on it: return `400 Bad Request` if it's missing.
- **Expire keys** after a fixed period (Stripe keeps them for 24 hours) so the store doesn't grow without limit.
- Clients should generate keys from a secure random source (UUIDv4). With per-user scoping, predictable keys can't hurt other users, but random keys avoid accidental collisions between a user's own devices and tabs.

### 16.2 Rate limiting

Rate limits protect against credential stuffing, scraping, and overload. Their weak point is usually the *key*: what counts as "the same client".

- **IP addresses:** take them from a trusted-proxy configuration (section 9.2), never directly from `X-Forwarded-For`. Many legitimate users share one IPv4 address (mobile carriers, offices). For IPv6, one user usually controls a whole `/64` network, so a per-address limit is trivial to evade. Rate-limit IPv6 by `/64` prefix.
- **Per account:** limit login attempts per username as well as per IP, so an attacker spreading guesses over many IPs still hits a limit. Use slowdowns or CAPTCHA rather than hard lockouts, which let anyone lock any user out.
- **Per API key or token:** the most reliable key for authenticated APIs.
- **By cost:** an export endpoint should use up more of the budget than a profile read.

Apply limits in layers, from cheapest to most precise:

1. **At the edge, before authentication:** a coarse limit per IP address or IPv6 prefix. It costs almost nothing and stops floods before they reach your application.
2. **After authentication:** limits per account, API key, or token, once you know who the caller is.
3. **Per operation:** cost-based limits on expensive endpoints.

Return `429 Too Many Requests` with `Retry-After`. Keep each check cheap, using an in-memory counter or a fast shared store such as Redis, and do it before any expensive database work.

### 16.3 Check it yourself

```bash
# Same key, different body: the second call should get 422, not the first call's result
KEY=$(uuidgen)
curl -s -o /dev/null -w '%{http_code}\n' -X POST https://staging.example.com/api/orders \
  -H "Idempotency-Key: $KEY" -H 'Cookie: __Host-session=<test session A>' \
  -H 'Content-Type: application/json' -d '{"item":"a"}'
curl -s -o /dev/null -w '%{http_code}\n' -X POST https://staging.example.com/api/orders \
  -H "Idempotency-Key: $KEY" -H 'Cookie: __Host-session=<test session A>' \
  -H 'Content-Type: application/json' -d '{"item":"b"}'

# Same key from another user: must not return user A's stored response
curl -s -X POST https://staging.example.com/api/orders \
  -H "Idempotency-Key: $KEY" -H 'Cookie: __Host-session=<test session B>' \
  -H 'Content-Type: application/json' -d '{"item":"a"}'

# Rate limit: a burst should start returning 429 with Retry-After
seq 1 50 | xargs -I{} curl -s -o /dev/null -w '%{http_code}\n' \
  https://staging.example.com/api/login -d 'username=test&password=wrong' | sort | uniq -c
```

---

## 17. Browser protection headers

*Attacker: cross-site attacker.*

These response headers tell the browser to turn on protections that are off by default for compatibility reasons.

### 17.1 Content-Security-Policy (CSP)

CSP tells the browser where scripts, styles, frames, and other resources may come from. It is the main mitigation if an attacker manages to inject HTML (XSS): an injected `<script>` with no valid nonce doesn't run.

A strict policy based on nonces, shown on several lines for readability:

```
Content-Security-Policy:
  script-src 'nonce-R4nd0m' 'strict-dynamic';
  object-src 'none';
  base-uri 'none';
  frame-ancestors 'none'
```

HTTP headers can't contain line breaks, so it must be sent as a single line:

```
Content-Security-Policy: script-src 'nonce-R4nd0m' 'strict-dynamic'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'
```

- `'nonce-R4nd0m'`: only `<script nonce="R4nd0m">` tags run. Generate a new random nonce for **every** response. A fixed nonce is no protection at all.
- `'strict-dynamic'`: scripts loaded by trusted scripts are trusted too, so you don't have to list every CDN.
- `object-src 'none'`: blocks plugins.
- `base-uri 'none'`: stops an injected `<base>` tag from redirecting relative script URLs.
- `frame-ancestors 'none'`: no site may put your page in a frame (see 17.3).

Roll it out with `Content-Security-Policy-Report-Only` first and collect violation reports, then enforce it. Avoid `'unsafe-inline'` in `script-src`; it switches off most of the protection. Allowlists of host names (`script-src cdn.example.net`) are weaker than nonces, because those hosts often serve scripts an attacker can abuse (old libraries, JSONP endpoints).

**Trusted Types** cover a gap that nonces leave: DOM-based XSS, where your own trusted script passes attacker input to a dangerous API such as `element.innerHTML = ...` or `eval`. With

```
Content-Security-Policy: require-trusted-types-for 'script'
```

the browser refuses plain strings in those APIs. Code must pass values created by a *policy* you define (for example, one that runs the HTML through a sanitizer such as DOMPurify). This makes every dangerous assignment go through one reviewed place. Chromium-based browsers have supported it for years, and other browsers have been adding support, so check current browser support. Browsers that don't support it simply ignore the directive, so enabling it doesn't break them. Start in report-only mode, because existing code and libraries often assign strings to `innerHTML`.

### 17.2 X-Content-Type-Options

```
X-Content-Type-Options: nosniff
```

Without this, browsers may ignore your `Content-Type` and guess the type from the content ("MIME sniffing"). A user-uploaded "image" that contains HTML could then be rendered as a page, running scripts on your origin. With `nosniff`, the browser follows the declared type.

Also send the correct `Content-Type` on every response, and serve user uploads with `Content-Disposition: attachment`, from a separate domain (section 3.4).

### 17.3 Clickjacking: frame-ancestors

**The attack:** `evil.test` loads your "Delete account" page in an invisible iframe on top of a "Click to win" button. The victim clicks the button and actually clicks your page.

**Defense:** `Content-Security-Policy: frame-ancestors 'none'` (or `'self'`, or a list of trusted origins). The older `X-Frame-Options: DENY` does the same and is still worth sending for very old browsers, but `frame-ancestors` replaces it.

### 17.4 Referrer-Policy

```
Referrer-Policy: strict-origin-when-cross-origin
```

This is the default in modern browsers: other sites see only your origin, not the full URL with its path and query string. Set it explicitly anyway, or use `no-referrer` on pages whose URLs contain anything sensitive.

### 17.5 Permissions-Policy

```
Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=()
```

Turns off browser features you don't use, for your page and for any iframes in it. If a third-party script or an injected iframe tries to use the camera, the browser refuses.

### 17.6 Cross-origin isolation: COOP, CORP, COEP

- `Cross-Origin-Opener-Policy: same-origin`: a page you opened with `window.open`, or a page that opened yours, loses its reference to your window. This blocks some cross-window attacks, and it is one of the two headers needed for cross-origin isolation (the COEP item below).
- `Cross-Origin-Resource-Policy: same-origin`: other sites can't load this resource (image, script, JSON) into their pages. This protects against side-channel attacks like Spectre that read data from loaded resources.
- `Cross-Origin-Embedder-Policy: require-corp`: together with COOP, puts your page in a "cross-origin isolated" state, which browsers require before enabling powerful features such as `SharedArrayBuffer`.

Start with COOP and CORP. Add COEP only if you need those features. `require-corp` breaks embedding of third-party resources that don't opt in with CORP or CORS. `Cross-Origin-Embedder-Policy: credentialless` is the easier option: the browser loads cross-origin resources without cookies instead of blocking them, so most third-party images and scripts keep working.

### 17.7 Subresource Integrity

When your page loads a script from a CDN you don't control, whoever controls that CDN can change what your users run. This has happened: in 2024 the `polyfill.io` domain changed owners and began serving malicious code to the many sites that still loaded it.

Subresource Integrity (SRI) pins the exact file:

```html
<script src="https://cdn.example.net/lib@4.2.1/lib.min.js"
        integrity="sha384-oqVuAfXRKap7fdgcCY5uykM6+R9GqQ8K/uxy9rx7HNQlGYl1kPzQho1wx4JwY8wC"
        crossorigin="anonymous"></script>
```

The browser hashes the downloaded file and refuses to run it if the hash doesn't match. Generate the hash at build time (`openssl dgst -sha384 -binary lib.min.js | openssl base64 -A`), and use it only with versioned URLs whose content never changes. `crossorigin="anonymous"` is required, because the browser needs CORS access to check a cross-origin file.

SRI can't be used with scripts that change by design, such as analytics tags. For those, the choice is between trusting the provider or hosting a reviewed copy yourself.

### 17.8 Outdated headers to remove

- `X-XSS-Protection`: the browser XSS filters it controlled have been removed, and in some cases they *introduced* vulnerabilities. Remove the header, or send `X-XSS-Protection: 0`.
- `Expect-CT`: Certificate Transparency is now enforced by browsers anyway. The header is obsolete.
- `Public-Key-Pins` (HPKP): removed from browsers because a mistake could lock users out of a site for months.

### 17.9 Check it yourself

```bash
curl -s -o /dev/null -D - https://example.com | rg -i \
  'content-security-policy|x-content-type-options|referrer-policy|permissions-policy|cross-origin|x-frame-options|x-xss-protection'

# Is the CSP nonce different on every response? The two values must differ.
curl -s -o /dev/null -D - https://example.com | rg -io "nonce-[^' ;]+"
curl -s -o /dev/null -D - https://example.com | rg -io "nonce-[^' ;]+"

# Third-party scripts without an integrity attribute
curl -s https://example.com | rg -o '<script[^>]+src="https?://[^"]+"[^>]*>' | rg -v integrity
```

---

## 18. Errors, logs, and observability

*Attacker: direct client.*

### 18.1 Information leaks in responses

- **Version headers:** `Server: Apache/2.4.41 (Ubuntu)` and `X-Powered-By: Express` tell attackers which known vulnerabilities to try. Remove version numbers. It won't stop a determined attacker, but it costs nothing and removes easy hints for automated scanners.
- **Stack traces and debug pages:** never return them in production. Return a Problem Details body (RFC 9457) with a generic message and a correlation ID that links to the full error in your logs.
- **Distinguishable errors that reveal what exists:**
  - "Wrong password" versus "No such user" lets attackers check which emails have accounts. Use one message for both.
  - `403 Forbidden` for another user's resource confirms it exists. Return `404` for resources the caller isn't allowed to know about.
  - Response *time* can reveal the same thing: a login that skips password hashing for unknown users answers faster. Hash a dummy password in that case.
- **`Server-Timing`:** shows backend timings to anyone, including database and cache names if you put them there. Send only coarse values to the public, or only to authenticated internal users. Cross-origin pages can read it only if you also send `Timing-Allow-Origin`.

### 18.2 Logs

- **Redact secrets:** `Authorization`, `Cookie`, `Set-Cookie`, and API keys in headers; tokens in query strings (another reason not to put them there, section 5.4); passwords and card numbers in request bodies. Configure redaction in the logging library or log pipeline, not in each call.
- **Log injection:** a username like `admin\n2026-12-24 INFO login ok user=root` can add fake lines to plain-text logs. Use structured logging (JSON), which escapes newlines.
- **Who can read logs?** Logs often contain more personal data than the database does. Restrict access and set a retention period.

### 18.3 Trace headers from outside

`traceparent`, `tracestate`, and `baggage` (W3C) arrive from clients too. An attacker can send trace IDs that collide with real ones, force sampling on every request (raising your tracing costs), or fill `baggage` with large values.

**Defense:** at the edge, start a new trace for requests from the internet, or keep the incoming ID only as a link and not as the parent. Limit header sizes. Never put personal data or secrets in `baggage`, since it is forwarded to every downstream service, including third-party ones.

### 18.4 Check it yourself

```bash
# Version numbers in headers
curl -s -o /dev/null -D - https://example.com | rg -i '^(server|x-powered-by|x-aspnet-version)'

# Error pages: trigger a 404 and a malformed request, look for stack traces or framework names
curl -s https://example.com/this-does-not-exist-12345 | head -20
curl -s -X POST https://example.com/api/settings \
  -H 'Content-Type: application/json' -d '{bad json' | head -20

# Account enumeration: both answers should look the same
curl -s https://example.com/api/login -d 'username=real-test-user&password=wrong'
curl -s https://example.com/api/login -d 'username=no-such-user-98765&password=wrong'
```

---

## 19. Server-side request forgery (SSRF)

*Attacker: direct client.*

Many applications fetch URLs on a user's behalf: webhooks ("we'll POST to your URL when an order ships"), link previews, "import image from URL", PDF generators that load a page, OAuth and OpenID discovery documents. Each of these lets the user decide where *your server* sends a request.

### 19.1 The attack

1. Your app has an "import avatar from URL" feature. The server downloads the URL and stores the image.
2. The attacker submits `http://169.254.169.254/latest/meta-data/iam/security-credentials/`. That is the cloud metadata service, which every virtual machine on AWS (and similar addresses on other clouds) can reach without authentication.
3. Your server fetches it and gets back the name of the machine's IAM role. The attacker submits a second URL with that name appended and gets temporary cloud credentials. If your app shows the fetched content or the error message, the attacker reads them directly.
4. With those credentials, the attacker accesses your cloud account with the permissions of your application: storage buckets, databases, queues.

```mermaid
flowchart LR
    A["Attacker"] -->|"step 1: avatar URL<br/>http://169.254.169.254/..."| APP
    subgraph TZ["Your network: trusted zone"]
        APP["Your app server"] -->|"step 2: fetches the URL"| META["Cloud metadata service<br/>169.254.169.254"]
        META -->|"step 3: temporary cloud credentials"| APP
        APP -.->|"same trick"| INT["Internal services<br/>admin panels, Elasticsearch, Redis"]
    end
    APP -->|"step 4: fetched content or error message"| A
```

The same feature can reach `http://localhost:8080/admin`, an internal service at `http://10.0.3.7:9200/` (an Elasticsearch cluster, say), or anything else on your internal network.

### 19.2 Why it works

Your server sits inside your network. Firewalls, security groups, and internal services trust traffic that comes from it, and many internal services have no authentication at all, because "only our own servers can reach them". SSRF turns your server into the attacker's proxy into that trusted zone.

Even when the response isn't shown to the attacker ("blind SSRF"), they can still trigger actions on internal services, scan which internal ports are open from response times, or reach services that act on a simple GET.

### 19.3 Why simple filters fail

A blocklist that rejects URLs containing `localhost`, `127.0.0.1`, or `169.254.169.254` can be bypassed in many ways:

- **Other ways to write an IP address:** `http://2130706433/` (decimal), `http://0x7f000001/` (hex), `http://127.1/`, `http://[::1]/`, `http://[::ffff:127.0.0.1]/` (IPv4-mapped IPv6), `http://0.0.0.0/`.
- **DNS names that resolve to internal addresses:** the attacker registers `internal.evil.test` with an A record of `127.0.0.1`. The URL contains no IP address at all.
- **DNS rebinding between check and use:** your code resolves the name, sees a public IP, and approves it. Then the HTTP library resolves the name *again* to connect, and this time gets `127.0.0.1` (the same trick as section 9.4, aimed at your server instead of a browser).
- **Redirects:** the URL points at the attacker's public server, which answers `302 Location: http://169.254.169.254/...`. Your HTTP client follows it.
- **Other schemes:** some libraries also accept `file:///etc/passwd`, `gopher://`, or `dict://`, which can read local files or talk to services such as Redis.

### 19.4 Defense

- **Don't fetch arbitrary URLs if you can avoid it.** For webhooks and integrations, an allowlist of known hosts is the strongest option.
- **Validate the resolved IP address, then connect to exactly that address.** Resolve the host name once, check the IP against a blocklist of non-public ranges, and make the HTTP client connect to *that* IP (while still sending the original `Host` header and SNI), so it can't resolve the name again. Block at least:
  - loopback `127.0.0.0/8` and `::1`
  - private `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `fc00::/7`
  - link-local `169.254.0.0/16` and `fe80::/10` (which includes the cloud metadata address)
  - carrier-grade NAT `100.64.0.0/10`, and `0.0.0.0/8`
  - IPv4-mapped IPv6 addresses of all of the above

  Use a library built for this rather than writing your own: it's easy to miss a case.
- **Allow only `http` and `https`.** Disable all other schemes in the HTTP client.
- **Don't follow redirects automatically.** If you need them, validate each new location with the same checks, and cap the number of hops.
- **Fetch through an isolated egress proxy.** Run outbound fetches through a proxy that sits in a network segment with no route to internal services and that applies the IP rules itself. Stripe's open-source Smokescreen is built for this. Then a bug in your application code isn't enough to reach internal systems.
- **Harden the cloud metadata service.** On AWS, require IMDSv2: it only hands out credentials after a `PUT` request that returns a session token, which a typical SSRF can't send, and its response hop limit stops it from reaching containers behind an extra network hop. Google Cloud and Azure require a special request header (`Metadata-Flavor: Google`, `Metadata: true`) that a simple SSRF can't add.
- **Limit what you return and how long you wait:** set timeouts and a maximum response size, check that the content type is what you expected (an image, for an avatar), and return generic errors so the attacker can't learn about internal services from error messages.
- **Authenticate internal services anyway.** Network location isn't identity (the same rule as for DNS rebinding).

### 19.5 Check it yourself

Do this in staging, through each feature that fetches a URL (webhooks, previews, imports). Each of these should be rejected:

```
http://127.0.0.1:22/
http://[::1]/
http://2130706433/
http://169.254.169.254/latest/meta-data/
http://<a hostname you control whose DNS A record is 127.0.0.1>/
http://<your server that answers with a 302 to http://169.254.169.254/>/
file:///etc/passwd
```

To see what your server actually requests, point the feature at an HTTP endpoint you control and log incoming requests. That also shows which headers your fetcher sends, and whether it follows redirects.

---

## 20. Checklist

**Transport**
- [ ] HTTPS everywhere; HTTP only redirects to HTTPS
- [ ] HSTS with `max-age` ≥ 1 year and `includeSubDomains`; preload considered
- [ ] TLS 1.2+ only; automated certificate renewal; CAA record; CT monitoring
- [ ] CDN-to-origin traffic encrypted, origin certificate verified

**Cookies and sessions**
- [ ] Session cookie: `__Host-` prefix, `Secure`, `HttpOnly`, `SameSite=Lax` or `Strict`, no `Domain`
- [ ] New session ID on login and every privilege change; server-side logout
- [ ] Idle and absolute session timeouts; `Clear-Site-Data` on logout
- [ ] No dangling DNS records; untrusted content on a separate registrable domain
- [ ] Embedded widgets use `Partitioned` cookies; no defense relies on browsers blocking third-party cookies

**CSRF and CORS**
- [ ] GET requests never change state
- [ ] State-changing requests allow only `Sec-Fetch-Site: same-origin` / `none` (falling back to `Origin`), or require a session-bound CSRF token
- [ ] JSON endpoints reject other media types with `415`
- [ ] CORS uses an exact origin allowlist; never reflects arbitrary origins or `null` with credentials; sends `Vary: Origin` on every response

**Tokens**
- [ ] JWT algorithms fixed on the server; `exp`, `iss`, `aud` checked; header keys ignored
- [ ] Short access-token lifetime; refresh tokens rotated with reuse detection
- [ ] Sender-constrained tokens (DPoP or mTLS) considered for high-value APIs
- [ ] No credentials in URLs

**Routing and headers**
- [ ] Authorization enforced in the application for all methods, including HEAD
- [ ] Method override disabled or checked after override; TRACE disabled
- [ ] Unknown `Host` values rejected (including `ssl_reject_handshake` for HTTPS); absolute URLs built from configuration
- [ ] Local and internal services check `Host` and require authentication (DNS rebinding)
- [ ] Client IP taken from a trusted-proxy configuration
- [ ] Infrastructure headers (`X-Forwarded-*`, `X-User-Id`, …) stripped from incoming requests at the edge
- [ ] Redirect targets parsed with a WHATWG URL parser and checked by origin, or mapped from IDs

**Caching**
- [ ] Authenticated responses `private` or `no-store`; responses with `Set-Cookie` not cached
- [ ] No unkeyed headers or parameters reflected in cacheable responses
- [ ] CDN caches by `Cache-Control`, not by file extension; unknown paths return `404`

**Protocol-level attacks**
- [ ] Every hop rejects ambiguous `Content-Length` / `Transfer-Encoding`; HTTP/2 to origin where possible; tested with a smuggling scanner in staging
- [ ] Secrets masked per response (BREACH); decompressed request sizes limited
- [ ] Header deadlines, minimum body rates or total deadlines, and per-IP connection limits against slow clients
- [ ] HTTP/2 limits on streams, header size, and resets; servers patched
- [ ] Body, header, JSON depth, and range limits; no catastrophic regexes on user input
- [ ] 0-RTT limited to safe methods; `425 Too Early` handled

**Real-time channels**
- [ ] WebSocket handshakes check `Origin`; `wss://` only; per-message authorization; message limits
- [ ] SSE authenticated by cookie or single-use ticket, not a long-lived token in the URL

**Idempotency and rate limits**
- [ ] Idempotency keys scoped per user, tied to a request hash, expiring; `422` / `409` / `400` as in the IETF draft
- [ ] Rate limits in layers (coarse per IP or IPv6 `/64` at the edge, then per account or API key), keyed on a trusted client IP

**Outbound requests (SSRF)**
- [ ] User-supplied URLs fetched only from an allowlist, or validated by resolved IP with the connection pinned to that IP
- [ ] Only `http`/`https`; redirects off or re-validated; timeouts and size limits
- [ ] Fetches go through an isolated egress proxy
- [ ] Cloud metadata hardened (IMDSv2 required on AWS)

**Browser headers**
- [ ] Nonce-based CSP with `object-src 'none'`, `base-uri 'none'`, `frame-ancestors`; fresh nonce per response
- [ ] Trusted Types considered for DOM-heavy front ends
- [ ] Third-party scripts pinned with Subresource Integrity, or self-hosted
- [ ] `X-Content-Type-Options: nosniff`; correct `Content-Type` everywhere
- [ ] `Referrer-Policy`, `Permissions-Policy`, COOP, CORP set
- [ ] `X-XSS-Protection`, `Expect-CT`, and `Public-Key-Pins` removed

**Errors and logs**
- [ ] No version headers, stack traces, or debug pages in production
- [ ] Same error and similar timing for "unknown user" and "wrong password"; `404` for hidden resources
- [ ] Secrets redacted from logs; structured logging
- [ ] Incoming trace headers not trusted blindly

---

## 21. Further reading

- **OWASP Cheat Sheet Series** (cheatsheetseries.owasp.org): short, practical pages on session management, CSRF, CORS, JWT, CSP, HTTP headers, and more.
- **PortSwigger Web Security Academy** (portswigger.net/web-security): free explanations and hands-on labs for request smuggling, cache poisoning, cache deception, CORS, CSRF, WebSockets, and JWT attacks. The labs let you try each attack from this guide safely.
- **MDN Web Docs**: reference pages for every header in this guide, with current browser support tables.
- **RFCs:**
  - RFC 9110 (HTTP semantics)
  - RFC 9112 (HTTP/1.1 message parsing, the rules behind smuggling defenses)
  - RFC 6265 (cookies; its update, often called RFC 6265bis, adds SameSite and the name prefixes)
  - RFC 6797 (HSTS)
  - RFC 8725 (JWT best current practices)
  - RFC 9700 (OAuth 2.0 Security Best Current Practice)
  - RFC 9449 (DPoP, sender-constrained tokens)
  - The IETF OAuth working group's "OAuth 2.0 for Browser-Based Applications" (token storage and the Backend for Frontend pattern)
  - The IETF httpapi working group's `Idempotency-Key` header draft
  - RFC 8470 (HTTP and TLS early data)
  - RFC 9000 (QUIC, including amplification protection)
  - RFC 9457 (Problem Details)
