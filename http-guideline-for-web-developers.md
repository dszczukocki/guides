# HTTP for Web Developers: Design Choices and Their Cost at Scale

This guide explains the problem HTTP was built to solve, why it looks the way it does, and what those choices mean when your system is under heavy load.

Diagrams are written in Mermaid. GitHub and GitLab render them, and so does IntelliJ's Markdown preview once Mermaid is enabled in its settings.

Security is covered in a companion guide, [HTTP Security for Web Developers](http-guideline-for-web-developers-security.md). This guide mentions security only where it changes a performance decision, and links to the matching section there.

## Contents

- [1. The original problem](#1-the-original-problem)
- [2. The founding design decisions](#2-the-founding-design-decisions)
  - [2.1 Statelessness](#21-statelessness)
  - [2.2 Uniform interface](#22-uniform-interface-methods-status-codes-headers)
  - [2.3 Caching built in](#23-caching-built-into-the-protocol)
  - [2.4 Text-based framing](#24-text-based-framing)
  - [2.5 Client speaks first](#25-the-client-always-speaks-first)
- [3. Version history](#3-version-history-each-version-fixes-the-previous-bottleneck)
  - [HTTP/1.0](#http10-one-request-per-tcp-connection)
  - [HTTP/1.1](#http11-the-version-that-made-the-web-usable)
  - [HTTP/2](#http2-multiplexing)
  - [HTTP/3](#http3-quic-over-udp)
- [4. Under high load](#4-under-high-load-what-breaks)
  - [4.1 Caching](#41-caching-start-here)
  - [4.2 Connections](#42-connections)
  - [4.3 TLS](#43-tls)
  - [4.4 Retries and idempotency](#44-retries-idempotency-and-retry-storms)
  - [4.5 Payload and header size](#45-payload-and-header-size)
  - [4.6 Timeouts and slow clients](#46-timeouts-and-slow-clients)
  - [4.7 Observability](#47-observability)
- [5. Checklist](#5-checklist)
- [6. Summary](#6-summary)

---

## 1. The original problem

In 1990, getting a document from another machine meant FTP, NNTP, or a home-grown protocol, each with its own commands, addressing, and login model. Gopher appeared in 1991, at the same time as HTTP, and competed with it. Hypertext systems existed, but their links pointed to documents on the same machine or the same closed system. Nothing let a document on one server link to a document on another so that any client could follow the link.

HTTP was built for that: a client fetches a named resource (a URL) from any server on the internet, and neither side needs to know anything about the other in advance.

APIs, streaming, RPC over HTTP, GraphQL, and the WebSocket handshake all came later and reuse that same request. Many of HTTP's rough edges at scale come from the distance between "fetch a document" and the things we use it for today.

---

## 2. The founding design decisions

### 2.1 Statelessness

**Decision:** Each request carries everything the server needs to answer it. The server doesn't have to remember anything about the client between requests.

**Why:** The first version (HTTP/0.9) was as simple as it gets: open a connection, send one line, read the document, close. With one request per connection there was no session to keep, and keeping the protocol that small made it easy to implement.

**What this means for you:**
- Any node can serve any request, so the HTTP layer doesn't stop you from adding servers. The state doesn't disappear, though. It moves into your database, cache, or session store, and those become the parts that are hard to scale.
- Sessions are built on HTTP's own extension points: cookies (RFC 6265) and the `Authorization` header (for bearer tokens, for example). They work well, but the server has to look up or verify the state on every request.
- Stateless tokens such as JWTs avoid a session-store lookup, but you can't revoke one before it expires unless you add a denylist, which brings back a shared store. Keep token lifetimes short, or use a session store if you need instant logout.
- Sticky sessions pin a client to one backend. That makes load balancing uneven and turns every deploy or node failure into lost sessions. Avoid them for ordinary request/response traffic. They are reasonable for long-lived connections such as WebSockets, which are stuck to one node anyway.
- Security: cookie attributes, session fixation, and subdomain risks are in [security guide §3](http-guideline-for-web-developers-security.md#3-cookies-and-sessions); JWT validation and token storage in [§5](http-guideline-for-web-developers-security.md#5-tokens-and-jwts).

### 2.2 Uniform interface: methods, status codes, headers

**Decision:** A small shared vocabulary of methods (`GET`, `POST`, `PUT`, `DELETE`, …), status codes (`2xx`–`5xx`), and headers that mean the same thing for every resource on every server. Both methods and status codes can be extended through IANA registries (`PATCH` was added in 2010), but new ones are rare.

**Why:** So that software sitting between client and server (a proxy, a cache, a gateway) can act correctly without understanding the application.

**What this means for you:** CDNs, reverse proxies, API gateways, and WAFs all depend on this. A CDN can cache a `GET` response because `GET` is defined as cacheable and side-effect free everywhere. If you send every call as `POST /api` with the action named in the JSON body, intermediaries can't help you: they won't cache it and they won't retry it. Many such APIs also return `200` for errors, which makes status-code dashboards useless.

A common reason for using `POST` for reads is a query too large for a URL. The IETF is working on a `QUERY` method for this: safe and idempotent like `GET`, but with a request body. At the time of writing it is still a draft, so check its status and your stack's support before using it.

**Method properties that matter in operations** (RFC 9110):

| Property | Methods | What infrastructure does with it |
|---|---|---|
| Safe (no side effects) | GET, HEAD, OPTIONS, TRACE | Prefetched, crawled, retried freely. GET and HEAD responses can be cached; OPTIONS responses aren't (CORS preflight results are cached separately via `Access-Control-Max-Age`). |
| Idempotent | All safe methods, plus PUT and DELETE | May be retried by clients and proxies. Browsers retry when a reused connection fails before a response arrives; proxies retry only if configured to (for example nginx `proxy_next_upstream`). |
| Neither | POST, PATCH | Generic clients avoid retrying them, but don't count on "never". HTTP/2 lets clients retry *any* request rejected with `GOAWAY` or `REFUSED_STREAM`, because the server confirms it didn't process it, and some clients retry on a failed reused connection. Design for duplicates (see 4.4). |

Method semantics also matter for security. A `GET` that changes state is open to CSRF even with `SameSite=Lax` cookies, and method override headers or unchecked `HEAD` requests can bypass authorization rules. See [security guide §4](http-guideline-for-web-developers-security.md#4-cross-site-request-forgery) and [§7](http-guideline-for-web-developers-security.md#7-methods-and-routing). CORS is in [§6](http-guideline-for-web-developers-security.md#6-cors-and-the-same-origin-policy).

### 2.3 Caching built into the protocol

**Decision:** Freshness (`Expires`, later `Cache-Control: max-age`) and validation (`Last-Modified`/`If-Modified-Since`, later `ETag`/`If-None-Match`) are part of the protocol, not the application.

**Why:** Bandwidth was scarce and expensive, and the network was expected to be full of shared caches.

**What this means for you:** A response served from a CDN or browser cache never reaches your origin. It uses no CPU, no database connection, and no connection slot. For most read-heavy sites, correct cache headers reduce origin load more than any other change described here.

### 2.4 Text-based framing

**Decision:** HTTP/1.x requests and responses are plain text.

**Why:** Easy to debug and easy to implement. You could write a working client with a socket and `printf`.

**What this means for you:** This simplicity helped HTTP spread. The downsides: text parsing is slow and ambiguous (whitespace, line endings, duplicate headers), and the same headers are sent again with every request. **Request smuggling** comes from that ambiguity. When a front-end proxy and a backend disagree on where one request ends (`Content-Length` versus `Transfer-Encoding`), an attacker can slip a second request inside the first.

HTTP/2 uses binary framing, which removes that ambiguity between client and edge and is why HTTP/2 rejects some messages HTTP/1.1 tolerated. Smuggling is still possible when the edge speaks HTTP/2 and forwards to the origin over HTTP/1.1 ("H2 downgrade" attacks), so the proxy has to validate headers before translating. [Security guide §11](http-guideline-for-web-developers-security.md#11-request-smuggling) walks through the attack and the defenses.

### 2.5 The client always speaks first

**Decision:** The server only ever answers. It never starts a conversation.

**Why:** HTTP models a reader asking for a document. A server has nothing to send until someone asks.

**What this means for you:** Every real-time feature works around this:
- **Long polling:** the server holds a request open until it has something to say.
- **Server-Sent Events (SSE):** one long response that streams events from server to client. It uses ordinary HTTP, so auth, proxies, and HTTP/2 multiplexing still work. Under HTTP/1.1, each SSE stream uses one of the browser's ~6 connections per host. Proxies that buffer responses delay events (in nginx, set `X-Accel-Buffering: no` or turn off `proxy_buffering`).
- **WebSockets:** starts as an HTTP request, then switches to its own bidirectional protocol. You lose HTTP semantics (status codes, caching, method-based routing) after the handshake. WebSockets can also run over HTTP/2 and HTTP/3 (RFC 8441, RFC 9220), but support across proxies varies.
- **WebTransport:** bidirectional streams and datagrams over HTTP/3. Newer, with less browser and server support.
- **HTTP/2 server push** is effectively dead. Chrome disabled it in 2022 because it wasted bandwidth more often than it saved, and Firefox later removed it. Use `103 Early Hints` to tell the browser what to preload instead.

Use SSE when data only flows from server to client. Use WebSockets when you need low-latency messages in both directions and can accept losing HTTP semantics.

WebSockets aren't covered by CORS, so the server must check the `Origin` header itself, and SSE can't send an `Authorization` header. See [security guide §14](http-guideline-for-web-developers-security.md#14-websockets-and-server-sent-events).

---

## 3. Version history: each version fixes the previous bottleneck

### HTTP/1.0: one request per TCP connection
Each request needed its own TCP connection, so it paid a full handshake and started over in TCP slow start. A page with 30 images paid that 30 times. Some clients and servers added a non-standard `Keep-Alive` extension, but it wasn't reliable.

### HTTP/1.1: the version that made the web usable
- **Persistent connections** are the default, so many requests share one connection and its handshake.
- **The `Host` header** is required, so one IP address can serve many domains. This made shared and cloud hosting cheap and slowed the use of IPv4 addresses. For HTTPS, the same job is done during the TLS handshake by SNI (Server Name Indication), because the server must pick a certificate before it sees any HTTP headers.
- **Chunked transfer encoding** lets the server start sending before it knows the response length. This enables streamed responses and early flushing of server-rendered HTML.
- **Range requests** make resumable downloads and video seeking possible.
- **Pipelining** let a client send request 2 before response 1 arrived. It didn't work out in practice. Responses still had to come back in order, so one slow response blocked everything behind it (head-of-line blocking), and many proxies handled it badly. No major browser turns it on.

**The 1.1 bottleneck:** one request at a time per connection. Browsers open about 6 connections per host to compensate. Sites added *domain sharding* (spreading assets over `img1.example.com`, `img2.example.com`, …) to get more connections. Under HTTP/2 that is counterproductive.

### HTTP/2: multiplexing
- **Binary framing:** unambiguous and fast to parse.
- **Multiplexing:** many requests run at once on *one* TCP connection, with their frames interleaved. A slow response no longer blocks others at the HTTP level, and the 6-connection workaround is no longer needed.
- **HPACK header compression:** client and server keep a shared table of recently sent headers. A header that repeats (cookies, `user-agent`, `accept`) is sent as a short table index instead of in full. This matters when a page makes 100 requests with the same headers. The default table holds 4096 bytes, so a single very large header such as a 4 KB cookie doesn't fit and is sent in full every time.
- **Prioritization:** the original scheme let clients describe a dependency tree of streams. Servers and browsers implemented it inconsistently, and RFC 9113 (2022) deprecated it. Its replacement is Extensible Priorities (RFC 9218): a `Priority` header with an urgency level and an incremental flag. Check what your CDN or server actually honors.

```mermaid
flowchart LR
    subgraph H1["HTTP/1.1: one request at a time per connection"]
        direction LR
        B1["Browser"] -->|"connection 1: A, then D"| S1["Server"]
        B1 -->|"connection 2: B, then E"| S1
        B1 -->|"connection 3: C, then F"| S1
        B1 -.->|"... up to 6 connections per host"| S1
    end
    subgraph H2["HTTP/2: many streams on one connection"]
        direction LR
        B2["Browser"] -->|"one connection: frames of A, B, C, D, E, F interleaved"| S2["Server"]
    end
```

**What HTTP/2 doesn't fix:** head-of-line blocking at the TCP level. TCP delivers bytes in order, so one lost packet stalls *every* stream on the connection until it is resent. On networks with heavy packet loss, HTTP/2 can be slower than HTTP/1.1 with six parallel connections.

```mermaid
flowchart TB
    subgraph TCP["HTTP/2 over TCP: packet 2 is lost"]
        direction LR
        t1["packet 1<br/>stream A"] --> t2["packet 2<br/>stream B<br/>LOST"] --> t3["packet 3<br/>stream C"] --> t4["packet 4<br/>stream A"]
        t2 -.- tw["TCP holds back packets 3 and 4 until packet 2 is resent.<br/>Streams A, B and C all wait."]
    end
    subgraph QUIC["HTTP/3 over QUIC: packet 2 is lost"]
        direction LR
        q1["packet 1<br/>stream A"] --> q2["packet 2<br/>stream B<br/>LOST"] --> q3["packet 3<br/>stream C"] --> q4["packet 4<br/>stream A"]
        q2 -.- qw["Only stream B waits for the resend.<br/>Packets 3 and 4 are delivered to streams C and A at once."]
    end
```

**What this means for you:**
- Remove domain sharding. Extra hostnames cost extra DNS lookups and TLS handshakes, and split traffic that could share one connection. (Browsers do reuse one connection for several hostnames if they resolve to the same IP and the certificate covers all of them.)
- Keep bundling, but in moderation. One giant bundle means any change invalidates the whole cached file. Hundreds of tiny modules add per-request overhead. A handful of medium bundles, split along how often they change, usually works best. Image sprites are rarely worth it now.

### HTTP/3: QUIC over UDP
- **Independent streams:** QUIC handles packet loss per stream, so a lost packet stalls only the stream it belongs to. Fixing head-of-line blocking properly meant leaving TCP.
- **Faster setup:** QUIC combines the transport and TLS 1.3 handshakes, so a new connection costs 1 round trip before the request can go out (TCP + TLS 1.3 costs 2). A resumed connection can send the request immediately (0-RTT, see below).
- **Connection migration:** connections are identified by a connection ID rather than IP and port, so a phone switching from Wi-Fi to cellular keeps its connection. For this to work behind a load balancer, the balancer must route by QUIC connection ID instead of by IP and port.
- **QPACK:** a version of HPACK that tolerates packets arriving out of order.

Round trips before the client can send its first request, compared:

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Server
    Note over C,S: TCP + TLS 1.3 (HTTP/1.1 or HTTP/2): 2 round trips
    C->>S: TCP SYN
    S->>C: TCP SYN-ACK
    C->>S: TCP ACK + TLS ClientHello
    S->>C: TLS ServerHello, certificate, Finished
    C->>S: TLS Finished + HTTP request
    S->>C: HTTP response
    Note over C,S: QUIC (HTTP/3), new connection: 1 round trip
    C->>S: QUIC Initial with TLS ClientHello
    S->>C: TLS ServerHello, certificate, Finished
    C->>S: TLS Finished + HTTP request
    S->>C: HTTP response
    Note over C,S: QUIC resumption with 0-RTT: request sent immediately
    C->>S: ClientHello + early data containing the HTTP request
    S->>C: Handshake reply + HTTP response
```

TLS 1.2 over TCP needs one more round trip than TLS 1.3, so 3 in total.

**Costs to plan for:**
- **CPU:** QUIC usually runs in user space and encrypts each packet separately. Kernel offloads that make TCP cheap (segmentation, checksums) are less mature for UDP, though UDP GSO/GRO help. Expect more CPU per byte than TCP.
- **Blocked UDP:** some corporate networks block UDP port 443. Clients fall back to TCP, so you have to keep serving HTTP/1.1 or HTTP/2 too.
- **Visibility:** QUIC encrypts most of its transport headers, so packet-capture tools and middleboxes that inspect TCP can't see much.
- **Discovery:** a client learns that a server supports HTTP/3 from an `Alt-Svc` response header, which means the first connection uses TCP. It can also learn it from an HTTPS DNS record (RFC 9460), which lets it use HTTP/3 from the first request.

**0-RTT replay risk:** data sent in 0-RTT (in QUIC, or in TLS 1.3 over TCP) can be captured and replayed by an attacker, so allow only safe requests such as `GET` in early data. How the replay works and how to configure it is in [security guide §15.1](http-guideline-for-web-developers-security.md#151-0-rtt-replay). QUIC's protection against amplification attacks, and how it affects certificate chain size, is in [§15.2](http-guideline-for-web-developers-security.md#152-amplification-and-address-validation).

---

## 4. Under high load: what breaks

### 4.1 Caching (start here)

- **`Cache-Control` directives to know:**
  - `max-age=N`: the browser and shared caches may reuse the response for N seconds without asking the server.
  - `s-maxage=N`: overrides `max-age` for shared caches (CDNs, proxies) only.
  - `private`: only the user's browser may store it. Use it for anything personalized.
  - `public`: shared caches may store it even if the request carried `Authorization`. Usually unnecessary otherwise.
  - `no-cache`: may be stored, but must be revalidated with the server before every reuse. It does *not* mean "don't cache".
  - `no-store`: must not be stored at all. Use it for sensitive data.
- **Content-hashed static assets** (`app.3f9a1c.js`): `max-age=31536000, immutable`. The file name changes whenever the content does, so caching it for a year is safe.
- **HTML and semi-dynamic API responses:** a short `max-age` plus `stale-while-revalidate`. After the response goes stale, the cache keeps serving it while fetching a fresh copy in the background. CDNs support this widely; browser support is uneven, so treat it as a CDN feature.
- **`ETag` + `If-None-Match`:** when the content hasn't changed, the server answers `304 Not Modified` with no body. This saves bandwidth but not necessarily CPU: many frameworks compute the ETag by rendering the full response and hashing it. Derive it from something cheap, like a version number or `updated_at`. Make sure every node in a cluster produces the same ETag for the same content. Older Apache setups derived ETags from file inodes, which differ between servers.
- **`Vary` multiplies the cache key.** `Vary: Accept-Encoding` is fine. `Vary: User-Agent` splits the cache into thousands of variants. `Vary: Cookie` on a site where every user has a session cookie gives a hit rate near zero. CDNs handle `Vary` differently; check your vendor's docs.
- **Separate CDN and browser lifetimes.** You can purge a CDN but not your users' browsers. Use a long CDN lifetime (`s-maxage`, or `CDN-Cache-Control` from RFC 9213) that you purge on deploy, and a short browser `max-age`. For example, `Cache-Control: max-age=60` with `CDN-Cache-Control: max-age=86400`.

  ```mermaid
  flowchart LR
      U["User"] --> B["Browser cache<br/>lifetime: max-age, short<br/>you can't purge it"]
      B -->|"miss or stale"| C["CDN cache<br/>lifetime: s-maxage or CDN-Cache-Control, long<br/>you can purge it"]
      C -->|"miss or stale"| O["Origin server"]
      D["Deploy"] -.->|"purge"| C
  ```
- **Keep personalized content out of the main response.** Serve the same cached HTML page to every user and fill in the personalized parts (name, cart count) afterwards, either with a small uncacheable API call from the browser or with an edge function. Otherwise one personalized fragment makes the whole page uncacheable.
- **Security:** a cache that stores the wrong response can leak private data to every user or serve an attacker's script to everyone. Web cache poisoning and web cache deception are covered in [security guide §8](http-guideline-for-web-developers-security.md#8-caching).

### 4.2 Connections

- **Running out of ports and file descriptors.** Every open connection uses a file descriptor. When a connection closes, the side that closed it first keeps its port in `TIME_WAIT` for up to a few minutes. A proxy or load balancer that opens a new connection to the origin for every request can run out of ephemeral ports this way. Enable keep-alive between proxy and origin (in nginx, the `keepalive` directive in the `upstream` block) so the proxy reuses a small pool of connections.
- **Keep-alive timeout mismatch causes random 502s.** If the origin closes idle connections sooner than the load balancer does, the balancer sometimes sends a request on a connection the origin has just closed, and the request fails. Set the origin's idle timeout *longer* than the balancer's. Example: AWS ALB defaults to 60 seconds and Node.js `server.keepAliveTimeout` defaults to 5, so raise Node's to about 65.

  ```mermaid
  sequenceDiagram
      participant U as User
      participant LB as Load balancer, idle timeout 60 s
      participant O as Origin, idle timeout 5 s
      U->>LB: Request 1
      LB->>O: Request 1
      O->>LB: Response 1
      LB->>U: Response 1
      Note over LB,O: Connection stays open for reuse
      Note over O: 5 s idle: origin closes the connection
      O-->>LB: FIN, connection closing
      U->>LB: Request 2
      LB->>O: Request 2, sent on the same connection at the same moment
      O-->>LB: RST, connection already closed
      LB->>U: 502 Bad Gateway
  ```
- **HTTP/2 shares one congestion window.** With one connection per client, a large download competes with small, important requests on the same connection. Prioritization is supposed to handle this, but check that your server applies it.
- **Long-lived HTTP/2 connections defeat connection-level load balancing.** A layer-4 load balancer picks a backend once per connection. A client that keeps one HTTP/2 connection open sends all its requests to the same backend, and new backends get almost no traffic. This often happens with gRPC. Use a layer-7 balancer that distributes individual requests, or have servers close connections after a maximum age.
- **Graceful shutdown on deploy:**
  1. Take the node out of the load balancer: fail its readiness check, or rely on the balancer's deregistration delay.
  2. Tell clients to stop sending new requests: `Connection: close` on HTTP/1.1 responses, a `GOAWAY` frame on HTTP/2 and HTTP/3.
  3. Let in-flight requests finish, then exit.

  If you skip these steps, every deploy shows up as a burst of errors for users.
- **HTTP/2 denial-of-service attacks.** Multiplexing creates new ways to overload a server cheaply: Rapid Reset (CVE-2023-44487, opening and cancelling streams in a tight loop), floods of `CONTINUATION` frames (2024), and HPACK bombs (small requests that decompress into huge header lists). Keep your server and proxy patched, and set limits on concurrent streams and header size. How each attack works is in [security guide §13](http-guideline-for-web-developers-security.md#13-denial-of-service-at-the-http-layer).

### 4.3 TLS

- Use TLS 1.3. Its handshake takes one round trip, compared with two for TLS 1.2.
- Enable session resumption (session tickets) so returning clients skip the full handshake and its CPU cost.
- ECDSA certificates are much cheaper to sign with than RSA. Many servers serve both and let the client choose.
- Terminate TLS at the edge, and keep connections from the edge to the origin open and reused so you don't pay for a handshake on every request. Encrypt that hop too: see [security guide §2](http-guideline-for-web-developers-security.md#2-tls-and-hsts) for HSTS, certificate management, and CDN-to-origin encryption.

### 4.4 Retries, idempotency, and retry storms

- Clients and proxies may retry idempotent requests on their own (see the table in 2.2). If your `PUT` or `DELETE` isn't really idempotent, a timeout will eventually apply it twice and corrupt data.
- For `POST`, have the client send a unique key in an `Idempotency-Key` header (an IETF draft, modeled on what Stripe and other payment APIs do). The server stores the key with the result and returns the stored result if the key comes in again. Use this for anything that creates a resource or moves money.
- **Retries make overload worse.** A client allowed 3 retries can send up to 4 times the normal traffic to a service that is already struggling. Retries at several layers multiply: if the browser, the API gateway, and a backend service each retry 3 times, one user action can become 4 × 4 × 4 = 64 requests to the deepest service.

  ```mermaid
  flowchart LR
      U["1 user action"] -->|"browser: 1 try + 3 retries<br/>up to 4 requests"| G["API gateway"]
      G -->|"each one retried 3 times<br/>up to 16 requests"| S["Backend service"]
      S -->|"each one retried 3 times<br/>up to 64 requests"| D["Deepest service,<br/>already overloaded"]
  ```

  To prevent this:
  - Retry at one layer only, if you can.
  - Use exponential backoff with random jitter, so clients don't all retry at the same moment.
  - Set a retry budget: for example, retries may be at most 10% of a client's requests.
  - Use a circuit breaker: stop calling a dependency that keeps failing and fail fast for a while.
- **Reject excess load early and cheaply.** Return `429 Too Many Requests` when one client exceeds its rate limit, and `503 Service Unavailable` when the whole service is overloaded. Add a `Retry-After` header to both. A rejection that takes a millisecond protects the service; a request that waits 30 seconds to time out ties up resources the whole time.
- **Security:** idempotency keys must be scoped per user, or one user can receive another's stored response. Rate limits keyed on a spoofable `X-Forwarded-For` header are easy to bypass. See [security guide §16](http-guideline-for-web-developers-security.md#16-idempotency-keys-and-rate-limits) and [§9](http-guideline-for-web-developers-security.md#9-host-and-forwarding-headers).

### 4.5 Payload and header size

- **Compression:** pre-compress static assets at build time with Brotli, so you don't pay the CPU cost per request. For dynamic responses, use Brotli at a low quality setting, gzip, or zstd. Chromium-based browsers and Firefox support zstd, and it is fast. Compression Dictionary Transport, supported in Chromium-based browsers, can shrink updates to files the browser already has. Don't recompress formats that are already compressed: JPEG, PNG, WebP, WOFF2, video, zip.
- **BREACH:** if a compressed response contains both a secret (such as a CSRF token) and text the attacker controls (such as a reflected search term), the attacker can guess the secret one character at a time by watching the response size. Mask the token differently on every response, or keep secrets out of responses that reflect user input. See [security guide §12](http-guideline-for-web-developers-security.md#12-compression-attacks), which also covers decompression bombs in request bodies.
- **Cookies are sent with every request to a matching host and path.** With HTTP/1.1, a 2 KB cookie on a page that loads 100 assets adds 200 KB of upload, which hurts on slow mobile uplinks. HTTP/2 and HTTP/3 compress repeated cookies down to a few bytes, unless a single cookie is too large for the header table (about 4 KB, see HPACK above). Ways to keep cookies small and contained:
  - Don't store data in cookies. Store an ID and keep the data on the server.
  - Leave out the `Domain` attribute. The cookie is then sent only to the exact host that set it. Setting `Domain=example.com` *widens* it to every subdomain, including your static-asset hosts. It also lets any compromised subdomain receive the cookie ([security guide §3.4](http-guideline-for-web-developers-security.md#34-neighbors-subdomains-and-cookie-tossing)).
  - A separate cookieless domain for static assets helps under HTTP/1.1. Under HTTP/2 it costs an extra connection, so it is usually not worth it.
- **Stream large responses instead of buffering them.** Write data to the client as you produce it (chunked encoding in HTTP/1.1; HTTP/2 and HTTP/3 stream natively with DATA frames, and chunked encoding isn't allowed there). Building an 80 MB export in memory for each request will exhaust memory as soon as a few run at once.
- **Use range requests** for large media and resumable downloads, so a client can continue where it stopped instead of starting over.

### 4.6 Timeouts and slow clients

- **Set a timeout at every stage:** connecting, the TLS handshake, reading request headers, reading the request body, waiting for the upstream response, and idle keep-alive connections. Slow clients can otherwise hold connections open indefinitely:
  - **Slowloris** sends request headers a few bytes at a time and never finishes them. A small number of such clients can occupy every connection on a thread-per-connection server.
  - **Slow POST** (R.U.D.Y.) does the same with the request body.

  Set a header-read timeout and a minimum transfer rate. A buffering reverse proxy such as nginx in front of the application also absorbs slow clients. See [security guide §13.1](http-guideline-for-web-developers-security.md#131-slow-clients).
- **`Expect: 100-continue`** lets a client send the headers of a large upload first and wait for the server's go-ahead, so the server can reject it (too large, unauthorized) before any of the body is sent. Browsers never send it from `fetch` or XHR. It only helps for API and command-line clients (curl sends it automatically for large uploads).
- **Timeouts should get shorter the deeper a call goes:** load balancer > service > database. If the database query is allowed to run longer than the load balancer waits, the user has already received an error while the backend keeps working on a result nobody will read. Better still, pass the remaining time budget down with each call (gRPC deadlines do this) so every layer knows when to give up.

### 4.7 Observability

- Status code classes are the default signal for SLOs and alerts, so use them honestly. **Don't return `200` with `{"error": ...}` in the body.** Dashboards, alerts, and retry logic will all treat it as a success. Return a real `4xx` or `5xx` with a Problem Details body (RFC 9457, `application/problem+json`). Most teams count `5xx` against their error budget and track `4xx` separately, because `4xx` usually means a client mistake.
- Pass the `traceparent` header (W3C Trace Context) on every call between services, so a distributed tracing system can join the calls into one trace.
- `Server-Timing` sends backend timings (database, cache, render) to the browser, where real-user monitoring tools can collect them. For cross-origin requests the page can read them only if the response also sends `Timing-Allow-Origin`. Don't expose internal details you wouldn't show an attacker.
- Trace headers, error bodies, and logs all have security implications: untrusted `traceparent` from the internet, stack traces in responses, secrets in log lines. See [security guide §18](http-guideline-for-web-developers-security.md#18-errors-logs-and-observability).

---

## 5. Checklist

**Correctness**
- [ ] Every method is used as defined; `GET` and other safe methods have no side effects
- [ ] `POST` endpoints that create resources accept an `Idempotency-Key`
- [ ] Errors return real `4xx`/`5xx` codes with a Problem Details body, never `200`

**Caching**
- [ ] Content-hashed assets: `max-age=31536000, immutable`
- [ ] HTML and API responses: short `max-age` plus `stale-while-revalidate`, or `ETag` validation
- [ ] Personalized responses marked `private`; sensitive ones `no-store`
- [ ] `Vary` checked for cache-key explosion
- [ ] Separate CDN (`s-maxage` / `CDN-Cache-Control`) and browser lifetimes; purge on deploy tested

**Connections and TLS**
- [ ] HTTP/2 enabled at the edge; HTTP/3 where your traffic benefits, with TCP fallback kept
- [ ] Domain sharding removed; bundles sized by how often they change
- [ ] Keep-alive between proxy and origin; origin idle timeout > load balancer idle timeout
- [ ] Graceful drain on deploy: deregister, then `GOAWAY` / `Connection: close`, then wait
- [ ] Long-lived HTTP/2 connections balanced per request (L7) or given a maximum age
- [ ] TLS 1.3 and session resumption enabled
- [ ] Server and proxy patched against HTTP/2 DoS attacks; stream and header limits set

**Resilience**
- [ ] Timeouts at every stage, shorter at each deeper layer
- [ ] Retries at one layer only, with backoff, jitter, a retry budget, and a circuit breaker
- [ ] Overload rejected early with `429`/`503` and `Retry-After`

**Payload**
- [ ] Static assets pre-compressed with Brotli; dynamic responses compressed with Brotli, gzip, or zstd
- [ ] Cookies small and host-only (no `Domain` attribute unless subdomains need them)
- [ ] Large responses streamed, not buffered

**Security**
- [ ] Went through the [security checklist](http-guideline-for-web-developers-security.md#20-checklist)

---

## 6. Summary

HTTP was designed to fetch documents. Its statelessness, shared method semantics, and built-in caching were deliberate choices that let proxies and caches work without understanding the application, and they also make HTTP a good base for horizontally scaled systems. Most high-load problems come from working against those properties (server-side session state, personalized responses that can't be cached, APIs that put the action in a `POST` body) or from the transport underneath: connection setup cost and head-of-line blocking, which HTTP/2 and HTTP/3 were built to reduce.
