# Security

A backend developer in 2026 ships code that handles identity, secrets, third-party dependencies and hostile input. Most breaches use known weaknesses: broken authorization, weak token validation, stolen long-lived credentials and poisoned dependencies. The five projects below teach you to build the defences (PKI, OAuth 2 / OIDC, supply-chain controls), to attack and fix an API, and to detect attacks. After them you can discuss security with evidence from your own lab.

**Legal and safety rule for all projects.** Attack only your own machines, your own lab and legal training targets (crAPI, Juice Shop, your own vulnerable service). Run vulnerable targets on localhost or in an isolated VM network. Do not expose them to the Internet. Do not scan or attack systems that you do not own or have no written permission to test.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Your own PKI and mTLS between services](#1-your-own-pki-and-mtls-between-services) | M | ★★☆ | X.509, root and intermediate CA, short-lived certificates, rotation, mTLS in Java and Go, `openssl s_client` |
| 2 | [OAuth 2 / OIDC end-to-end with passkeys](#2-oauth-2--oidc-end-to-end-with-passkeys) | L | ★★☆ | Authorization code + PKCE, refresh-token rotation, JWKS, BFF pattern, WebAuthn, JWT pitfalls |
| 3 | [Threat model and attack/fix lab for an API](#3-threat-model-and-attackfix-lab-for-an-api) | M | ★★☆ | STRIDE, OWASP API Top 10, Burp or ZAP, BOLA, SSRF, JWT flaws, regression tests |
| 4 | [Detection engineering lab](#4-detection-engineering-lab) | L | ★★☆ | Atomic Red Team, Sigma, MITRE ATT&CK, Wazuh, rule tests in CI, false-positive tuning |
| 5 | [Software supply-chain hardening](#5-software-supply-chain-hardening) | M | ★★☆ | SBOM, vulnerability scanning, cosign, SLSA provenance, pinned actions, admission policy |

---

## 1. Your own PKI and mTLS between services

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** TLS basics, Java and Go basics. Optional: [Packet-level debugging lab](networking.md#1-packet-level-debugging-lab) to see the handshake.

### Description
You build a small certificate authority (CA) hierarchy: an offline root CA and an intermediate CA. The intermediate CA issues short-lived certificates to three services (two in Java, one in Go). The services talk to each other with mutual TLS (mTLS). Each service reloads its certificate before it expires, without a restart.

Companies use this pattern for service-to-service identity in microservice platforms. Service meshes and SPIFFE/SPIRE automate the same ideas: a workload identity, a short-lived certificate and automatic rotation.

### Why this project is worth it
- You learn what a certificate chain, a trust anchor, key usage and a SAN really are. Most developers only copy `keytool` commands.
- You learn why short-lived certificates replace revocation lists in practice.
- You can debug "PKIX path building failed" and "certificate unknown" errors in minutes.
- You understand what a service mesh does for you, so you can judge it.

### Suggested tech stack
- `step-ca` and the `step` CLI (Smallstep) — a small CA with an ACME or token-based issuance API. `openssl` is an alternative for the manual part.
- Java 25 with `javax.net.ssl` (`SSLContext`, `KeyManagerFactory`, `TrustManagerFactory`) — JDK TLS without extra libraries.
- Go `crypto/tls` — `tls.Config` with `GetCertificate` or `GetClientCertificate` for reload.
- `openssl s_client` and `openssl x509 -text` — inspect chains and handshakes.

### Expected outcomes
- A root CA, an intermediate CA and three services that authenticate each other with mTLS.
- A certificate lifetime of minutes or hours, and a rotation that you observe in the logs.
- A written note on what happens when a certificate expires, and when a client presents no certificate.
- At the end you can explain: chain of trust, SAN versus CN, key usage and extended key usage, why the root key stays offline, mTLS handshake, and why rotation beats revocation.

### Plan of actions
1. **[Mandatory]** Create the root CA with `openssl` or `step certificate create`. Keep the root key in a separate directory that no service can read — done when `openssl x509 -text` shows `CA:TRUE` and a long validity.
2. **[Mandatory]** Create the intermediate CA signed by the root. Set a path length constraint of 0 — done when `openssl verify -CAfile root.crt intermediate.crt` returns OK.
3. **[Mandatory]** Run `step-ca` with the intermediate key. Issue a leaf certificate with a SAN and a 1-hour lifetime — done when `openssl verify -CAfile root.crt -untrusted intermediate.crt leaf.crt` returns OK.
4. **[Mandatory]** Write a Go service that serves HTTPS and requires a client certificate (`ClientAuth: tls.RequireAndVerifyClientCert`). Trust only your root — done when `curl` with a valid client certificate works and `curl` without one fails.
5. **[Mandatory]** Write two Java services that call each other and the Go service with mTLS. Load keys from PKCS#12 files — done when all three services call each other in both directions.
6. **[Mandatory]** Add automatic renewal. Each service requests a new certificate at about two thirds of the lifetime and reloads it without a restart. For example, run `step ca renew --daemon` (or `--exec`) as a sidecar that rewrites the certificate and key files, and let the service reload them. An ACME client library is an alternative — done when logs show at least three rotations and no failed request.
7. **[Mandatory]** Debug three faults on purpose: an expired certificate, a wrong SAN and a missing intermediate. Use `openssl s_client -connect host:port -showcerts` — done when you write the exact error text for each fault and its cause.
8. **[Optional]** Authorize by identity. Read the peer certificate subject or URI SAN in each service and allow only listed callers — done when an allowed service gets 200 and an unlisted service gets 403.
9. **[Optional]** Read the SPIFFE ID specification. Put a SPIFFE-style URI SAN in your certificates and compare your design with SPIRE.

### Pitfalls and tips
- Hostname verification must stay on. A client that trusts your CA but skips the SAN check accepts any certificate from that CA. Never use a trust-all `TrustManager`, even in tests.
- Java does not reload a `KeyStore` by itself. Build a new `SSLContext` on rotation, or use a `KeyManager` that reads the current certificate on each handshake.
- The leaf certificate must have the correct extended key usage. In this project each service is both a client and a server, so its leaf certificate needs both `serverAuth` and `clientAuth`. The `step-ca` default leaf template includes both. Some stacks reject a certificate without them.
- Clock skew breaks short-lived certificates. Start with a lifetime of hours. Shorten it after rotation works.
- Never commit private keys. Use a throw-away lab directory and add it to `.gitignore`.

### Stretch goals
- Add OCSP or a CRL and compare the effort with short-lived certificates.
- Run the three services in Kubernetes and issue certificates with cert-manager and your CA.

---

## 2. OAuth 2 / OIDC end-to-end with passkeys

**Size:** L · **Difficulty:** ★★☆ · **Prerequisites:** HTTP and cookies, one web framework (Spring Boot suggested). Read the repo guide on [OAuth 2 / OIDC security](../security/web/jwt/oauth2-oidc-pentest-cheatsheet.md).

### Description
You run your own authorization server (Keycloak, or Spring Authorization Server). You build a single-page application with a backend-for-frontend (BFF), and a resource server API. A user signs in with the authorization code flow and PKCE. The API validates access tokens with the keys from the JWKS endpoint. Refresh tokens rotate. At the end you add passkeys (WebAuthn) as a login method.

Every company with a login page uses these protocols. Identity bugs are common in code review and in incident reports.

### Why this project is worth it
- You see each message of the flow in your own browser trace, not as a diagram.
- You learn the difference between authentication (OIDC ID token) and authorization (access token).
- You learn the JWT validation checklist, which many libraries leave to you.
- You learn why browsers should not store tokens in `localStorage`, and what the BFF pattern fixes.
- Passkeys are replacing passwords. You will meet them at work.

### Suggested tech stack
- Keycloak (container or distribution) — a complete, widely used authorization server. Spring Authorization Server is an alternative if you want Java code.
- Spring Boot with Spring Security OAuth2 Resource Server — validates JWTs and checks issuer, audience and scopes.
- A BFF: Spring Cloud Gateway, or a small Spring Boot or Node service — keeps tokens on the server side and gives the browser a session cookie.
- A small SPA (any framework) — only to show the flow.
- Browser developer tools — read redirects, cookies and requests.

### Expected outcomes
- A working login with authorization code + PKCE, an API that validates tokens, and a BFF that holds the tokens.
- A refresh-token rotation that rejects a reused refresh token.
- A passkey registration and login.
- At the end you can explain: why PKCE exists, `state` and `nonce`, access token versus ID token, JWKS and key rotation, token audience, refresh-token reuse detection, BFF versus public SPA client, and how WebAuthn prevents phishing.

### Plan of actions
1. **[Mandatory]** Start Keycloak. Create a realm, a confidential client for the BFF and a user — done when you log in to the account page.
2. **[Mandatory]** Do the authorization code flow with PKCE by hand with `curl` and the browser. Compute the `code_verifier` and the `code_challenge` yourself — done when you exchange the code for tokens and decode the ID token.
3. **[Mandatory]** Write the resource server. Validate the signature (from JWKS), `iss`, `aud`, `exp` and the scope — done when a token with a wrong audience gets 401 or 403.
4. **[Mandatory]** Write the BFF. It runs the code flow, stores the tokens on the server, gives the SPA an `HttpOnly`, `Secure`, `SameSite` cookie and forwards API calls with the access token — done when the browser never sees an access token.
5. **[Mandatory]** Add CSRF protection to the BFF for state-changing requests — done when a same-site request with no CSRF token, or a wrong one, is rejected. A `SameSite=Lax` or `Strict` cookie already blocks a cross-site form post, so this test alone does not prove the CSRF token works.
6. **[Mandatory]** Enable refresh-token rotation (in Keycloak: "Revoke Refresh Token"). Replay an old refresh token — done when the server rejects the replayed token. Then test whether the newest refresh token still works. Write down whether your authorization server revokes the whole token family (reuse detection) or only the old token.
7. **[Mandatory]** Rotate the signing key in Keycloak. Check that the resource server picks up the new key from JWKS without a restart — done when old and new tokens validate during the overlap.
8. **[Mandatory]** Write a test that sends five bad JWTs to the API: `alg: none`, a wrong issuer, a wrong audience, an expired token and a token signed with another key — done when the API rejects all five.
9. **[Mandatory]** Enable WebAuthn passkeys in Keycloak. Turn on a WebAuthn passwordless policy and a browser flow that uses it. Register a passkey with a platform authenticator on your Mac — done when you log in through the BFF without a password.
10. **[Optional]** Add a service account (client credentials flow) for a backend job. Compare it with the user flow.

### Pitfalls and tips
- Validate the audience. A token for API A must not work on API B. Many libraries check only the signature and the expiry.
- Do not accept the `alg` header as given. Fix the expected algorithm in your configuration.
- Use the exact redirect URI. A wildcard redirect URI is a common cause of token theft.
- The implicit flow and the password grant are deprecated for new systems. Use the authorization code flow with PKCE.
- WebAuthn needs a secure context. `localhost` works. A plain `http` host name does not.
- Not every authorization server revokes the session on refresh-token reuse. Check the documentation of your server and version.
- Keycloak access tokens have `aud: account` by default. Add an audience mapper (in a client scope) so that the token contains your API as audience. Then the check in step 3 can pass for the correct API.
- Keycloak versions change menus and option names. Check the documentation of your version.

### Stretch goals
- Add token exchange or a second API with a different audience.
- Add step-up authentication: require a passkey for a sensitive endpoint.

---

## 3. Threat model and attack/fix lab for an API

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** REST APIs and JWT basics. Read the repo guide [HTTP guideline for web developers: security](../http-guideline-for-web-developers-security.md). Project 2 helps for the JWT part.

### Description
You threat-model a sample API with STRIDE. Then you attack a deliberately vulnerable target and find OWASP API Security Top 10 issues: broken object level authorization (BOLA), broken authentication, server-side request forgery (SSRF) and JWT flaws. You use Burp Suite Community or OWASP ZAP. Last, you fix the issues in code and add regression tests that fail on the vulnerable version.

Use a legal target. OWASP crAPI and OWASP Juice Shop are made for this. For the code-fix part, use a small vulnerable service that you write yourself, for example with Spring Boot. Run all targets on localhost or in an isolated VM.

### Why this project is worth it
- BOLA is the number one API risk. You learn to find it by changing IDs, and to fix it with an ownership check in the data layer.
- You learn to think as an attacker, which makes your code review better.
- You learn to turn an exploit into an automated test. This is the habit that keeps a fix in place.
- Threat modeling is a common interview topic for senior roles.

### Suggested tech stack
- OWASP crAPI (docker compose) or OWASP Juice Shop — legal vulnerable targets.
- Burp Suite Community or OWASP ZAP — intercept, replay and modify requests.
- A small Spring Boot API that you write — the target for fixes and tests.
- JUnit 5 and a HTTP test client (for example Spring `MockMvc` or REST Assured) — regression tests.
- A diagramming tool (draw.io or Mermaid) — data-flow diagram for STRIDE.

### Expected outcomes
- A data-flow diagram and a STRIDE table with at least 12 threats, each with a mitigation.
- Three or more working exploits, documented with request, response and impact.
- Fixes in your own service and regression tests that fail before the fix and pass after it.
- At the end you can explain: STRIDE categories, trust boundaries, BOLA versus BFLA, SSRF and its defences, why `alg: none` and key confusion attacks work, and why authorization must be checked on the server for each object.

### Plan of actions
1. **[Mandatory]** Start crAPI or Juice Shop on localhost. Configure Burp or ZAP as a proxy for your browser — done when you see the application requests in the proxy history.
2. **[Mandatory]** Draw the data-flow diagram of your own sample API. Design the endpoints and the data flow now. You implement the service in step 6. Mark trust boundaries. Write a STRIDE table — done when each element has at least one threat and the table has at least 12 threats, each with a mitigation.
3. **[Mandatory]** Find and exploit a BOLA issue. Log in as user A and read or change an object of user B by changing the ID — done when you have the request and the response as proof.
4. **[Mandatory]** Find and exploit a JWT flaw in the target. Examples: a token with `alg: none`, a weak signing secret, or no signature check — done when a forged token gets access.
5. **[Mandatory]** Find and exploit an SSRF issue, or build one in your own service. Make the server call a URL that you control. crAPI and Juice Shop run in containers, so `localhost` there is the container, not your Mac. Run the listener on `host.docker.internal` or in a container on the same Docker network — done when your listener logs the request from the server.
6. **[Mandatory]** Write your own small vulnerable service with the same three bugs. Write one failing test for each bug — done when three tests fail.
7. **[Mandatory]** Fix the bugs. Check object ownership in the query. Validate the JWT algorithm and signature. Validate the target URL against an allowlist and block private addresses, including after DNS resolution and redirects — done when the three tests pass.
8. **[Mandatory]** Write a short report for each finding: cause, impact, fix, test — done when each finding maps to an OWASP API Top 10 category.
9. **[Optional]** Run a ZAP automated scan against your own service from the command line. Compare its results with your manual findings.
10. **[Optional]** Find a BFLA issue: call an admin-only function as a normal user. Explain how it differs from BOLA. Add a mass assignment bug and a missing rate limit. Fix them and test them.

### Pitfalls and tips
- Authentication is not authorization. A valid token does not mean that the user may access this object. Check ownership on every access.
- Hiding IDs or using UUIDs does not fix BOLA. It only makes guessing harder. The server must still check the owner.
- An SSRF filter that checks only the host name string is weak. An attacker uses DNS names that resolve to private addresses, redirects and IP encodings. Check the resolved address and re-check on each redirect.
- Keep the scope small. Three issues with a fix and a test are worth more than ten issues with no fix.
- Do not run Burp, ZAP or any scanner against a system that you do not own. This is illegal in many countries.

### Stretch goals
- Add an OpenAPI-based fuzzing step (for example with Schemathesis) to the CI build.
- Threat-model a second system, for example your project 2 BFF flow.

---

## 4. Detection engineering lab

**Size:** L · **Difficulty:** ★★☆ · **Prerequisites:** Linux administration, logs, Docker or VMs. Read the repo guides in [wazuh/](../wazuh/wazuh-admin-guide.md) and [suricata/](../suricata/suricata-cheatsheet.md).

### Description
You build a small detection pipeline in your own VMs. You run an attack emulation (Atomic Red Team) on a lab host. You collect logs with Wazuh. You write Sigma rules mapped to MITRE ATT&CK techniques. You test the rules automatically in CI against recorded logs. You tune the rules to reduce false positives.

Security operations teams (SOC) and detection engineering teams do this daily. Developers who understand it write better audit logs.

### Why this project is worth it
- You learn what an attacker leaves in logs, and which logs you need.
- You learn to treat detections as code: version control, tests, review.
- You learn that a rule without false-positive testing is noise.
- You get a portfolio piece that a hiring manager can read.

### Suggested tech stack
- Two or three Linux VMs (Lima, UTM or Multipass) and optionally one Windows VM — the lab network. Isolate it from your home network.
- Wazuh (manager, agents) — collects logs and runs rules. See the repo guide.
- Atomic Red Team (`Invoke-AtomicRedTeam`, which needs PowerShell (`pwsh`) on Linux, or the atomics YAML files, whose commands you run by hand) — small, documented attack tests for ATT&CK techniques.
- Sigma rules and `sigma-cli` (pySigma) with an OpenSearch backend — a vendor-neutral rule format. Wazuh has no official Sigma backend, so you run the converted queries on OpenSearch (the Wazuh indexer, or a container in CI). Alternative: Zircolite, which runs Sigma rules on JSON log files.
- OpenSearch container (CI only) — the engine that runs the rule tests.
- Suricata (optional) — network detection. See the repo guide.
- GitHub Actions — run rule tests on each commit.

### Expected outcomes
- A lab that collects logs from at least two hosts.
- At least eight Atomic Red Team tests run and eight Sigma rules, each mapped to an ATT&CK technique ID.
- A CI job that runs each rule on a sample of attack logs and on a sample of normal logs.
- A table of detection coverage and a tuning log.
- At the end you can explain: ATT&CK tactics and techniques, the Pyramid of Pain, detection versus prevention, true and false positives, alert fatigue, and why logging gaps matter.

### Plan of actions
1. **[Mandatory]** Build the lab: one Wazuh manager and at least one monitored Linux host. Isolate the network — done when the agent sends events to the manager.
2. **[Mandatory]** Enable useful logging on the monitored host. Enable `auditd` or Sysmon for Linux, and shell and authentication logs — Enable full event archiving on the manager: set `<logall_json>yes</logall_json>` in `ossec.conf`. Optionally enable the archives input in the Wazuh Filebeat module, so that events also reach a `wazuh-archives-*` index — done when a test command appears in `/var/ossec/logs/archives/archives.json`.
3. **[Mandatory]** Choose eight ATT&CK techniques that apply to Linux hosts. Examples: cron persistence, SSH authorized_keys changes, a new user account and credential file access. Write them in a coverage table — done when each row has a technique ID.
4. **[Mandatory]** Run the matching Atomic Red Team tests on the lab host only. Save the decoded JSON events of each run (from `/var/ossec/logs/archives/archives.json`) — done when each test has a log file in your repository.
5. **[Mandatory]** Write one Sigma rule for each technique. Convert the rules with `sigma-cli` and an OpenSearch (Lucene) backend, for example `pysigma-backend-opensearch`. Map the Sigma field names to the field names in your Wazuh events with a processing pipeline. Load the saved archived events into an OpenSearch index and run the queries on it. The Wazuh indexer is based on OpenSearch, so the same queries also work on the `wazuh-archives-*` index. They do not work on the alerts index, which holds only rule matches — done when each query returns its attack log.
6. **[Mandatory]** Collect normal-activity logs for a few days or run a script that simulates admin work. Run the rules on them — done when you have a count of false positives for each rule.
7. **[Mandatory]** Tune the rules. Add filters and conditions. Re-run both log sets — done when each rule still detects the attack and produces fewer false positives. Record the change in the tuning log.
8. **[Mandatory]** Add a CI job. It starts a throw-away OpenSearch container, loads the saved attack logs and normal logs into separate indices, converts the Sigma rules and runs the queries. Each rule must match the attack logs and must not match the normal logs — done when a broken rule fails the build.
9. **[Optional]** Add Suricata on the lab network. Detect a port scan and a known bad user agent from your own test traffic.
10. **[Optional]** Send alerts to a chat webhook. Add the technique ID and a link to the runbook.

### Pitfalls and tips
- Run Atomic Red Team tests only on lab VMs. Many tests change the system, create users or disable defences. Take a VM snapshot before you start.
- Do not run attack emulation on a work laptop or on a shared network.
- Rules without test data rot. Keep the raw log samples with the rules.
- A rule that matches a tool name is easy to evade. Prefer rules on behaviour, such as a process starting from an unusual parent.
- The default Wazuh alerts index holds only rule matches. Sigma queries need the full archived events.
- Log format and field names depend on the agent and the decoder. Check the real field names in your events before you write a rule.

### Stretch goals
- Add a purple-team loop: change an attack to evade your rule, then improve the rule.
- Add rule metadata (owner, severity, false-positive notes) and generate the coverage table in CI.

---

## 5. Software supply-chain hardening

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Git, GitHub Actions, containers. A Java or Go repository of your own.

### Description
You harden the build and delivery pipeline of one real repository. You create a software bill of materials (SBOM). You scan for known vulnerabilities. You sign container images with cosign keyless signing. You create SLSA build provenance in GitHub Actions. You pin actions by commit SHA and automate updates with Renovate. At deploy time, you verify the signature and block unsigned images.

Supply-chain attacks (poisoned dependencies, stolen CI tokens, tampered images) are now a main risk. Customers and regulators ask for SBOMs and provenance.

### Why this project is worth it
- You learn what an SBOM, a signature and a provenance attestation prove, and what they do not prove.
- You see how a CI workflow can become an attack path, and how to reduce its permissions.
- You get a pipeline pattern that you can copy to work repositories.

### Suggested tech stack
- Syft — creates the SBOM (SPDX or CycloneDX format).
- Grype or Trivy — scans the image and the SBOM for known vulnerabilities.
- cosign (Sigstore) — signs and verifies images; keyless mode uses an OIDC identity from GitHub Actions.
- GitHub Actions with the SLSA GitHub generator or GitHub artifact attestations — creates provenance.
- Renovate — updates dependencies and pinned action SHAs by pull request.
- Kyverno, or a policy check in a deploy script — verifies signatures before deploy. Use a local cluster (kind or minikube) for Kyverno.

### Expected outcomes
- A CI pipeline that builds an image, creates an SBOM, scans it, signs it and attaches provenance.
- A deploy check that accepts your signed image and rejects an unsigned image.
- Workflows with least-privilege `permissions` and actions pinned by SHA.
- At the end you can explain: SBOM purpose and limits, CVE scanner false positives, keyless signing with OIDC and a transparency log, SLSA levels, why tags are mutable and digests are not, and what a verify policy must check (the identity and the issuer, not only "signed").

### Plan of actions
1. **[Mandatory]** Choose one repository with a Dockerfile. Build the image in GitHub Actions and push it to a registry (GitHub Container Registry) — done when the workflow outputs the image digest.
2. **[Mandatory]** Create an SBOM with Syft for the image. Store it as a build artifact — done when the SBOM lists the base-image packages and the application dependencies.
3. **[Mandatory]** Scan the image with Grype or Trivy. Set a rule that fails the build on a critical finding that has a fix — done when you fail the build on purpose with an old dependency.
4. **[Mandatory]** Set `permissions: contents: read` at workflow level. Grant `id-token: write` and `packages: write` only to the signing and push job. For GitHub artifact attestations (step 6) add `attestations: write` to that job — done when the workflow runs with these limits.
5. **[Mandatory]** Sign the image digest with cosign keyless signing — done when `cosign verify` with the expected certificate identity and OIDC issuer succeeds.
6. **[Mandatory]** Generate SLSA provenance (SLSA generator or GitHub artifact attestations). Verify it with `slsa-verifier`, `gh attestation verify` or `cosign verify-attestation` — done when the verification command passes for your digest.
7. **[Mandatory]** Pin every third-party action by full commit SHA. Pin one action to an older SHA on purpose. Add Renovate to update the pins — done when Renovate opens a pull request that updates this action.
8. **[Mandatory]** Enforce verification at deploy time. Use a Kyverno `verifyImages` policy on a local cluster, or a script that runs `cosign verify` before deploy — done when an unsigned image is rejected and your signed image runs.
9. **[Optional]** Add dependency-review or an OpenSSF Scorecard check to pull requests. Read the findings and fix two.
10. **[Optional]** Attach the SBOM to the image as an attestation. Re-scan the SBOM nightly for new CVEs.

### Pitfalls and tips
- A signature proves who built the artifact. It does not prove that the code is safe. Verify the identity (workflow path and repository), not only that a signature exists.
- Always sign and verify the digest, not the tag. A tag can point to another image tomorrow.
- Scanner results contain false positives and unreachable findings. Triage them. Do not ignore the whole report, and do not block every build on low severity.
- Keyless signing writes the signer identity (repository and workflow path) to the public Rekor log. For a private repository whose name must stay secret, use key-based signing or a private Sigstore instance.
- GitHub artifact attestations on private repositories need GitHub Enterprise Cloud. Use a public repository for this project, or use cosign.
- Workflows that run on pull requests from forks must not receive secrets or write permissions. Be careful with `pull_request_target`.
- A private GHCR package needs an image pull secret in kind or minikube. The image must be arm64 or multi-arch to run on an Apple Silicon kind node.
- Tool flags and action versions change. Read the current documentation of each tool before you copy a command.

### Stretch goals
- Build a reproducible image and compare the digests of two builds.
- Add a VEX document that marks scanner findings as not exploitable.
