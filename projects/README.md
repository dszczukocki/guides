# Projects catalogue

This catalogue has 60 hands-on projects for backend developers. Most projects are a stretch, but they are doable in evenings and weekends. Each project has a clear MVP, a plan with steps, and a list of pitfalls.

## Who this is for

- You are a mid or senior backend developer. You know Java well. You know some Python and Bash.
- You use Git, Docker, Kubernetes and Kafka at work as a user, not as an expert.
- You are new to Rust and Go internals, systems programming, deep networking, security engineering and AI agent tooling.
- You work on a MacBook (Apple Silicon). You have a Linux VM or a cheap VPS when a project needs Linux.
- You want skills that transfer to work, to interviews and to a portfolio.

## How to read the labels

### Size

| Label | Time |
|-------|------|
| **S** | 1–2 days |
| **M** | 1–2 weekends |
| **L** | 3–4 weekends |
| **XL** | 5–8 weekends (rare; no project uses it now) |

### Difficulty

| Label | Meaning |
|-------|---------|
| ★☆☆ | Approachable. You can finish it with the prerequisites only. |
| ★★☆ | Stretch. You must learn one or two new concepts. |
| ★★★ | Hard. You must learn several new concepts and debug hard failures. |

### Mandatory and Optional

- Each plan step has a tag: **[Mandatory]** or **[Optional]**.
- The Mandatory steps are the MVP. A motivated learner finishes the MVP in the stated size.
- The Optional steps add depth. Do them when the MVP is done and you want more.
- Some projects have a "Stretch goals" section. It is extra work and is not part of the size.

## How to pick

1. Choose one stretch project at a time. Finish it before you start the next one.
2. Read the "Prerequisites" line of the project. Do the linked projects first when you are not sure.
3. Choose a topic that you need at work or that you want for your next job.
4. Write down the start date. Stop when you pass the stated size by more than 50 percent. Then decide: reduce the scope or change the project.

### Signs that a project is too hard

- You are blocked for more than two evenings on the same step.
- You copy code that you cannot explain.
- You skip the "done when" checks.

What to do:

- Do the MVP only. Skip all Optional steps.
- Do the prerequisite project that is linked in the page.
- Choose the same topic with a lower difficulty label (for example, Go project 1 before Raft).
- Return to the hard project after one month.

### Signs that a project is too easy

- You finish the MVP in less than half of the stated time.
- You know every concept in the "At the end you can explain" list.
- You do not find any pitfall that is new to you.

What to do:

- Do all Optional steps and the "Stretch goals".
- Change the language. For example, write the Go project in Rust.
- Choose a project with a higher difficulty label from the same topic.

## Topic files

| File | Topic | Projects |
|------|-------|----------|
| [ai-mcp-automation.md](ai-mcp-automation.md) | AI engineering, MCP and automation | 7 |
| [bash-linux.md](bash-linux.md) | Bash and Linux | 3 |
| [capstones.md](capstones.md) | System design capstones | 3 |
| [containers-sandboxing.md](containers-sandboxing.md) | Containers and sandboxing | 4 |
| [cs-foundations.md](cs-foundations.md) | Computer science foundations that pay off | 5 |
| [databases-data.md](databases-data.md) | Databases and data engineering | 4 |
| [go.md](go.md) | Go | 4 |
| [java.md](java.md) | Java 25 | 5 |
| [kafka-distributed.md](kafka-distributed.md) | Kafka and distributed systems | 5 |
| [kubernetes-platform.md](kubernetes-platform.md) | Kubernetes, IaC and observability | 4 |
| [networking.md](networking.md) | Networking | 3 |
| [python.md](python.md) | Python 3.15 | 4 |
| [rust.md](rust.md) | Rust | 4 |
| [security.md](security.md) | Security | 5 |
| | **Total** | **60** |

To write or review a project page, read [AUTHORING.md](AUTHORING.md).

## All projects

| Project | Size | Difficulty | Main language or technology |
|---------|------|------------|-----------------------------|
| [Ops MCP server](ai-mcp-automation.md#1-ops-mcp-server) | M | ★★☆ | Python, MCP, Postgres |
| [Agent loop and MCP host from scratch](ai-mcp-automation.md#2-agent-loop-and-mcp-host-from-scratch) | M | ★★☆ | Python or TypeScript, Anthropic SDK, MCP |
| [Remote MCP server with OAuth](ai-mcp-automation.md#3-remote-mcp-server-with-oauth) | L | ★★★ | Python, MCP, OAuth 2.1, Keycloak |
| [RAG over engineering docs, evaluation first](ai-mcp-automation.md#4-rag-over-engineering-docs-evaluation-first) | L | ★★☆ | Python, Postgres, pgvector |
| [LLM eval and regression harness in CI](ai-mcp-automation.md#5-llm-eval-and-regression-harness-in-ci) | M | ★★☆ | Python, pytest, GitHub Actions |
| [Prompt-injection lab: attack and defend an agent](ai-mcp-automation.md#6-prompt-injection-lab-attack-and-defend-an-agent) | M | ★★☆ | Python, Anthropic SDK |
| [Self-hosted n8n incident triage automation](ai-mcp-automation.md#7-self-hosted-n8n-incident-triage-automation) | S | ★☆☆ | n8n, Docker Compose, Postgres, Redis |
| [Idempotent dotfiles and machine bootstrapper](bash-linux.md#1-idempotent-dotfiles-and-machine-bootstrapper) | S | ★★☆ | Bash 5, ShellCheck, bats |
| [Ops toolkit in Bash](bash-linux.md#2-ops-toolkit-in-bash) | M | ★★☆ | Bash 5, systemd, Linux VM |
| [Linux performance and eBPF tracing lab](bash-linux.md#3-linux-performance-and-ebpf-tracing-lab) | L | ★★★ | Linux, perf, bpftrace |
| [Double-entry ledger service](capstones.md#1-double-entry-ledger-service) | M | ★★☆ | Java 25, SQL |
| [Flash-sale ticketing under load](capstones.md#2-flash-sale-ticketing-under-load) | L | ★★★ | Java or Go, Postgres, Redis |
| [Multi-tenant webhook delivery platform](capstones.md#3-multi-tenant-webhook-delivery-platform) | L | ★★★ | Go or Java, Postgres |
| [Production-grade container images](containers-sandboxing.md#1-production-grade-container-images) | S | ★☆☆ | Docker BuildKit, Java 25, Go |
| [OCI image puller and layer inspector](containers-sandboxing.md#2-oci-image-puller-and-layer-inspector) | M | ★★☆ | Go or Rust, OCI registry API |
| [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) | L | ★★★ | Go, Linux namespaces and cgroups v2 |
| [Untrusted-code sandbox lab](containers-sandboxing.md#4-untrusted-code-sandbox-lab) | L | ★★★ | Docker, Landlock, gVisor, Firecracker |
| [Write your own Git](cs-foundations.md#1-write-your-own-git) | M | ★★☆ | Python |
| [Tree-walking interpreter for a small language](cs-foundations.md#2-tree-walking-interpreter-for-a-small-language) | L | ★★☆ | Java 25 |
| [Linear-time regex engine](cs-foundations.md#3-linear-time-regex-engine) | M | ★★☆ | Go or Rust |
| [Time-zone-correct recurring events](cs-foundations.md#4-time-zone-correct-recurring-events) | S | ★★☆ | Java 25 (`java.time`) |
| [Local-first notes with CRDTs](cs-foundations.md#5-local-first-notes-with-crdts) | M | ★★★ | Rust (tokio), WebSocket |
| [Postgres slow-query clinic](databases-data.md#1-postgres-slow-query-clinic) | M | ★★☆ | Postgres 18, SQL, one ORM |
| [Zero-downtime schema migrations under load](databases-data.md#2-zero-downtime-schema-migrations-under-load) | M | ★★☆ | Postgres, SQL, load tool |
| [Laptop lakehouse with PyIceberg and DuckDB](databases-data.md#3-laptop-lakehouse-with-pyiceberg-and-duckdb) | M | ★★☆ | Python, Iceberg, DuckDB |
| [Mini search engine with BM25](databases-data.md#4-mini-search-engine-with-bm25) | M | ★★☆ | Go or Rust |
| [gitq: multi-repo status CLI](go.md#1-gitq-multi-repo-status-cli) | S | ★☆☆ | Go, Git |
| [Concurrent link checker for docs sites](go.md#2-concurrent-link-checker-for-docs-sites) | S | ★★☆ | Go, HTTP |
| [L7 reverse proxy and load balancer](go.md#3-l7-reverse-proxy-and-load-balancer) | M | ★★☆ | Go, HTTP, TLS |
| [Postgres-backed job queue](go.md#4-postgres-backed-job-queue) | M | ★★☆ | Go, Postgres |
| [HTTP/1.1 server on virtual threads](java.md#1-http11-server-on-virtual-threads) | M | ★★☆ | Java 25 |
| [Fan-out BFF aggregator with structured concurrency and scoped values](java.md#2-fan-out-bff-aggregator-with-structured-concurrency-and-scoped-values) | M | ★★☆ | Java 25 (structured concurrency is preview) |
| [Compile-time DI container with an annotation processor](java.md#3-compile-time-di-container-with-an-annotation-processor) | M | ★★☆ | Java 25 |
| [Bytecode toolkit and timing agent with the Class-File API](java.md#4-bytecode-toolkit-and-timing-agent-with-the-class-file-api) | M | ★★☆ | Java 25, JVM |
| [JFR and GC tuning clinic](java.md#5-jfr-and-gc-tuning-clinic) | M | ★★☆ | Java 25, JFR, GC |
| [Transactional outbox with Debezium CDC](kafka-distributed.md#1-transactional-outbox-with-debezium-cdc) | M | ★★☆ | Java, Kafka, Debezium |
| [Idempotent payment event processor](kafka-distributed.md#2-idempotent-payment-event-processor) | M | ★★☆ | Java, Kafka |
| [Raft consensus from scratch](kafka-distributed.md#3-raft-consensus-from-scratch) | L | ★★★ | Go |
| [Mini Kafka-style commit-log broker](kafka-distributed.md#4-mini-kafka-style-commit-log-broker) | L | ★★★ | Rust or Go |
| [Gossip Glomers: distributed systems challenges in Go](kafka-distributed.md#5-gossip-glomers-distributed-systems-challenges-in-go) | M | ★★☆ | Go |
| [Kubernetes operator in Go](kubernetes-platform.md#1-kubernetes-operator-in-go) | L | ★★★ | Go, client-go, controller-runtime |
| [Admission control and policy as code](kubernetes-platform.md#2-admission-control-and-policy-as-code) | M | ★★☆ | Go, Kubernetes, CEL, Kyverno |
| [GitOps mini-platform on a VPS](kubernetes-platform.md#3-gitops-mini-platform-on-a-vps) | L | ★★☆ | OpenTofu, k3s, Argo CD or Flux |
| [OpenTelemetry observability stack with SLOs](kubernetes-platform.md#4-opentelemetry-observability-stack-with-slos) | M | ★★☆ | OpenTelemetry, Prometheus, Grafana, Java and Go |
| [Packet-level debugging lab](networking.md#1-packet-level-debugging-lab) | S | ★☆☆ | Linux shell, packet capture tools |
| [Recursive DNS resolver from scratch](networking.md#2-recursive-dns-resolver-from-scratch) | M | ★★☆ | Go or Python |
| [WireGuard site-to-site and mesh lab](networking.md#3-wireguard-site-to-site-and-mesh-lab) | M | ★★☆ | WireGuard, Linux, VPS |
| [Free-threaded log analytics engine](python.md#1-free-threaded-log-analytics-engine) | M | ★★☆ | Python 3.15 (free-threaded build) |
| [Fast-start ops CLI with lazy imports](python.md#2-fast-start-ops-cli-with-lazy-imports) | M | ★★☆ | Python 3.15 |
| [Injection-safe templating with t-strings](python.md#3-injection-safe-templating-with-t-strings) | S | ★★☆ | Python 3.15, SQL |
| [Speed up a hot path with a Rust extension (PyO3 + maturin)](python.md#4-speed-up-a-hot-path-with-a-rust-extension-pyo3--maturin) | M | ★★★ | Python and Rust |
| [mgrep: a ripgrep-style search tool](rust.md#1-mgrep-a-ripgrep-style-search-tool) | M | ★☆☆ | Rust |
| [Redis-compatible server on tokio](rust.md#2-redis-compatible-server-on-tokio) | M | ★★☆ | Rust (tokio) |
| [Storage engine: KV store with WAL and crash recovery](rust.md#3-storage-engine-kv-store-with-wal-and-crash-recovery) | L | ★★★ | Rust |
| [WebAssembly plugin host with Wasmtime](rust.md#4-webassembly-plugin-host-with-wasmtime) | M | ★★★ | Rust, WebAssembly |
| [Your own PKI and mTLS between services](security.md#1-your-own-pki-and-mtls-between-services) | M | ★★☆ | Java and Go, X.509, TLS |
| [OAuth 2 / OIDC end-to-end with passkeys](security.md#2-oauth-2--oidc-end-to-end-with-passkeys) | L | ★★☆ | Spring Boot, OAuth 2, WebAuthn |
| [Threat model and attack/fix lab for an API](security.md#3-threat-model-and-attackfix-lab-for-an-api) | M | ★★☆ | REST API, Burp or ZAP |
| [Detection engineering lab](security.md#4-detection-engineering-lab) | L | ★★☆ | Wazuh, Sigma, Linux |
| [Software supply-chain hardening](security.md#5-software-supply-chain-hardening) | M | ★★☆ | GitHub Actions, containers, Java or Go |

Security projects: do them only on your own machines, in your own lab, or on legal training targets. This rule also applies to the prompt-injection lab and the untrusted-code sandbox lab.

Kubernetes projects: use a local `kind` cluster or your own VPS. Never test webhooks or policies on a shared or production cluster.

Some projects need a Linux VM, because namespaces, cgroups, systemd, eBPF and `tc netem` do not exist on macOS. The mini container runtime, the eBPF lab and the packet-level debugging lab are examples. The WireGuard lab needs a VPS (a small monthly cost).

Not every project is in a learning path. Some projects, for example Write your own Git, the tree-walking interpreter, the Python 3.15 projects and the Laptop lakehouse, are for you to pick by topic.

## Suggested learning paths

Each path goes from easier to harder. Skip a project if you already know its topic.

### 1. First month: quick wins

Goal: finish five or six small projects in about four to six weekends. Learn Go basics, container hygiene and the habit of measurement. Items 7 to 9 are optional. Do them if time remains.

1. [Packet-level debugging lab](networking.md#1-packet-level-debugging-lab) (S, ★☆☆). It needs a Linux VM for `tc netem`.
2. [gitq: multi-repo status CLI](go.md#1-gitq-multi-repo-status-cli) (S, ★☆☆)
3. [Production-grade container images](containers-sandboxing.md#1-production-grade-container-images) (S, ★☆☆)
4. [Concurrent link checker for docs sites](go.md#2-concurrent-link-checker-for-docs-sites) (S, ★★☆)
5. [Injection-safe templating with t-strings](python.md#3-injection-safe-templating-with-t-strings) (S, ★★☆)
6. [Idempotent dotfiles and machine bootstrapper](bash-linux.md#1-idempotent-dotfiles-and-machine-bootstrapper) (S, ★★☆)
7. [Time-zone-correct recurring events](cs-foundations.md#4-time-zone-correct-recurring-events) (S, ★★☆)
8. [Self-hosted n8n incident triage automation](ai-mcp-automation.md#7-self-hosted-n8n-incident-triage-automation) (S, ★☆☆)
9. [mgrep: a ripgrep-style search tool](rust.md#1-mgrep-a-ripgrep-style-search-tool) (M, ★☆☆)

### 2. Java developer to systems programmer

Goal: understand what your runtime does for you. Then build the same parts yourself.

1. [HTTP/1.1 server on virtual threads](java.md#1-http11-server-on-virtual-threads) (M, ★★☆)
2. [JFR and GC tuning clinic](java.md#5-jfr-and-gc-tuning-clinic) (M, ★★☆)
3. [mgrep: a ripgrep-style search tool](rust.md#1-mgrep-a-ripgrep-style-search-tool) (M, ★☆☆)
4. [Redis-compatible server on tokio](rust.md#2-redis-compatible-server-on-tokio) (M, ★★☆)
5. [Linear-time regex engine](cs-foundations.md#3-linear-time-regex-engine) (M, ★★☆)
6. [Storage engine: KV store with WAL and crash recovery](rust.md#3-storage-engine-kv-store-with-wal-and-crash-recovery) (L, ★★★)
7. [Linux performance and eBPF tracing lab](bash-linux.md#3-linux-performance-and-ebpf-tracing-lab) (L, ★★★). It needs a Linux VM.
8. [Mini Kafka-style commit-log broker](kafka-distributed.md#4-mini-kafka-style-commit-log-broker) (L, ★★★)
9. [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) (L, ★★★). It needs basic Go and a Linux VM. Do [gitq](go.md#1-gitq-multi-repo-status-cli) first when you are new to Go.

### 3. Network and trust-layer engineer

Goal: build and operate the network and trust layer between services.

1. [Packet-level debugging lab](networking.md#1-packet-level-debugging-lab) (S, ★☆☆)
2. [gitq: multi-repo status CLI](go.md#1-gitq-multi-repo-status-cli) (S, ★☆☆)
3. [WireGuard site-to-site and mesh lab](networking.md#3-wireguard-site-to-site-and-mesh-lab) (M, ★★☆)
4. [Recursive DNS resolver from scratch](networking.md#2-recursive-dns-resolver-from-scratch) (M, ★★☆)
5. [L7 reverse proxy and load balancer](go.md#3-l7-reverse-proxy-and-load-balancer) (M, ★★☆). It needs the [link checker](go.md#2-concurrent-link-checker-for-docs-sites) or equal Go experience. Do the link checker first.
6. [Your own PKI and mTLS between services](security.md#1-your-own-pki-and-mtls-between-services) (M, ★★☆)
7. [Software supply-chain hardening](security.md#5-software-supply-chain-hardening) (M, ★★☆)
8. [Detection engineering lab](security.md#4-detection-engineering-lab) (L, ★★☆)

### 4. Security-minded backend developer

Goal: find and fix the flaws in your own services.

1. [Injection-safe templating with t-strings](python.md#3-injection-safe-templating-with-t-strings) (S, ★★☆)
2. [Threat model and attack/fix lab for an API](security.md#3-threat-model-and-attackfix-lab-for-an-api) (M, ★★☆)
3. [Your own PKI and mTLS between services](security.md#1-your-own-pki-and-mtls-between-services) (M, ★★☆). Step 4 needs basic Go. Do [gitq](go.md#1-gitq-multi-repo-status-cli) first when you are new to Go.
4. [Software supply-chain hardening](security.md#5-software-supply-chain-hardening) (M, ★★☆)
5. [OAuth 2 / OIDC end-to-end with passkeys](security.md#2-oauth-2--oidc-end-to-end-with-passkeys) (L, ★★☆)
6. [Prompt-injection lab: attack and defend an agent](ai-mcp-automation.md#6-prompt-injection-lab-attack-and-defend-an-agent) (M, ★★☆). It needs an agent loop. Do [Ops MCP server](ai-mcp-automation.md#1-ops-mcp-server) and [Agent loop and MCP host from scratch](ai-mcp-automation.md#2-agent-loop-and-mcp-host-from-scratch) first.
7. [Untrusted-code sandbox lab](containers-sandboxing.md#4-untrusted-code-sandbox-lab) (L, ★★★). It needs a Linux VM with KVM and basic Go or Rust. Do [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) first, or do path 8 before this item.
8. [Multi-tenant webhook delivery platform](capstones.md#3-multi-tenant-webhook-delivery-platform) (L, ★★★)

### 5. Data and event-driven backend

Goal: keep data correct under load, failure and retries.

1. [Postgres slow-query clinic](databases-data.md#1-postgres-slow-query-clinic) (M, ★★☆)
2. [Zero-downtime schema migrations under load](databases-data.md#2-zero-downtime-schema-migrations-under-load) (M, ★★☆)
3. [Transactional outbox with Debezium CDC](kafka-distributed.md#1-transactional-outbox-with-debezium-cdc) (M, ★★☆)
4. [Idempotent payment event processor](kafka-distributed.md#2-idempotent-payment-event-processor) (M, ★★☆)
5. [Double-entry ledger service](capstones.md#1-double-entry-ledger-service) (M, ★★☆)
6. [Postgres-backed job queue](go.md#4-postgres-backed-job-queue) (M, ★★☆). It needs basic Go. Do [gitq](go.md#1-gitq-multi-repo-status-cli) and the [link checker](go.md#2-concurrent-link-checker-for-docs-sites) first when you are new to Go.
7. [Flash-sale ticketing under load](capstones.md#2-flash-sale-ticketing-under-load) (L, ★★★)

### 6. Distributed systems

Goal: understand consensus, replication and logs from the inside.

1. [gitq: multi-repo status CLI](go.md#1-gitq-multi-repo-status-cli) (S, ★☆☆)
2. [Concurrent link checker for docs sites](go.md#2-concurrent-link-checker-for-docs-sites) (S, ★★☆)
3. [Gossip Glomers: distributed systems challenges in Go](kafka-distributed.md#5-gossip-glomers-distributed-systems-challenges-in-go) (M, ★★☆)
4. [Raft consensus from scratch](kafka-distributed.md#3-raft-consensus-from-scratch) (L, ★★★)
5. [Mini Kafka-style commit-log broker](kafka-distributed.md#4-mini-kafka-style-commit-log-broker) (L, ★★★)
6. [Local-first notes with CRDTs](cs-foundations.md#5-local-first-notes-with-crdts) (M, ★★★). It needs Rust and tokio. Do [mgrep](rust.md#1-mgrep-a-ripgrep-style-search-tool) and the [Redis-compatible server](rust.md#2-redis-compatible-server-on-tokio) first, or do path 2 before this one.

### 7. Kubernetes and platform engineer

Goal: run workloads on Kubernetes, extend the API server and observe the result. Do all work on a local `kind` cluster or on your own VPS.

1. [Production-grade container images](containers-sandboxing.md#1-production-grade-container-images) (S, ★☆☆)
2. [Ops toolkit in Bash](bash-linux.md#2-ops-toolkit-in-bash) (M, ★★☆). Do [Idempotent dotfiles and machine bootstrapper](bash-linux.md#1-idempotent-dotfiles-and-machine-bootstrapper) first (ShellCheck, bats, strict mode).
3. [OpenTelemetry observability stack with SLOs](kubernetes-platform.md#4-opentelemetry-observability-stack-with-slos) (M, ★★☆). It needs basic Go. Do [gitq](go.md#1-gitq-multi-repo-status-cli) and the [link checker](go.md#2-concurrent-link-checker-for-docs-sites) first when you are new to Go.
4. [Admission control and policy as code](kubernetes-platform.md#2-admission-control-and-policy-as-code) (M, ★★☆). It needs basic Go (or Java).
5. [GitOps mini-platform on a VPS](kubernetes-platform.md#3-gitops-mini-platform-on-a-vps) (L, ★★☆)
6. [Kubernetes operator in Go](kubernetes-platform.md#1-kubernetes-operator-in-go) (L, ★★★). It needs basic Go (from item 3, or [gitq](go.md#1-gitq-multi-repo-status-cli)).

### 8. Containers from the inside

Goal: understand what a container is, then build and break the isolation yourself. Items 3 and 4 need a Linux VM with KVM.

1. [Production-grade container images](containers-sandboxing.md#1-production-grade-container-images) (S, ★☆☆)
2. [OCI image puller and layer inspector](containers-sandboxing.md#2-oci-image-puller-and-layer-inspector) (M, ★★☆). It needs basic Go or Rust. Do [gitq](go.md#1-gitq-multi-repo-status-cli) or [mgrep](rust.md#1-mgrep-a-ripgrep-style-search-tool) first when you are new to both.
3. [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) (L, ★★★). It needs basic Go (from item 2, or gitq).
4. [Untrusted-code sandbox lab](containers-sandboxing.md#4-untrusted-code-sandbox-lab) (L, ★★★)

### 9. AI engineering and MCP

Goal: connect a language model to real systems. Make the connection safe and measurable.

1. [Self-hosted n8n incident triage automation](ai-mcp-automation.md#7-self-hosted-n8n-incident-triage-automation) (S, ★☆☆)
2. [Ops MCP server](ai-mcp-automation.md#1-ops-mcp-server) (M, ★★☆)
3. [Agent loop and MCP host from scratch](ai-mcp-automation.md#2-agent-loop-and-mcp-host-from-scratch) (M, ★★☆)
4. [Prompt-injection lab: attack and defend an agent](ai-mcp-automation.md#6-prompt-injection-lab-attack-and-defend-an-agent) (M, ★★☆)
5. [LLM eval and regression harness in CI](ai-mcp-automation.md#5-llm-eval-and-regression-harness-in-ci) (M, ★★☆)
6. [RAG over engineering docs, evaluation first](ai-mcp-automation.md#4-rag-over-engineering-docs-evaluation-first) (L, ★★☆)
7. [Remote MCP server with OAuth](ai-mcp-automation.md#3-remote-mcp-server-with-oauth) (L, ★★★). Do the authorization-code and PKCE part of [OAuth 2 / OIDC end-to-end with passkeys](security.md#2-oauth-2--oidc-end-to-end-with-passkeys) first.

### 10. Linux and Bash for operators

Goal: write safe scripts and find the cause of slow Linux systems.

1. [Packet-level debugging lab](networking.md#1-packet-level-debugging-lab) (S, ★☆☆)
2. [Idempotent dotfiles and machine bootstrapper](bash-linux.md#1-idempotent-dotfiles-and-machine-bootstrapper) (S, ★★☆)
3. [Ops toolkit in Bash](bash-linux.md#2-ops-toolkit-in-bash) (M, ★★☆)
4. [Linux performance and eBPF tracing lab](bash-linux.md#3-linux-performance-and-ebpf-tracing-lab) (L, ★★★). It needs a Linux VM with root access. The final mandatory step needs basic C (libbpf) or basic Rust (Aya). Do [mgrep](rust.md#1-mgrep-a-ripgrep-style-search-tool) first when you know neither.
